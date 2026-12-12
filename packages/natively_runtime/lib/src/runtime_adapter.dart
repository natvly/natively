import 'package:natively_engine/natively_engine.dart';

/// Runtime-specific hooks. Scheduling must defer until the native event unwinds.
abstract interface class RuntimeAdapter {
  bool get runsOnPlatformThread;
  void schedule(void Function() callback);
  void installLifecycleHooks({
    required void Function() reassemble,
    required void Function() restart,
  });
}

/// Minimal bootstrap lifetime, scheduling and reset coordination.
/// Native callback disposal and host reset are supplied by composition code.
class RuntimeSession {
  RuntimeSession({
    required this.adapter,
    required this.engine,
    required this.reassembleTree,
    required this.disposeTree,
    required this.closeEvents,
    required this.resetHost,
    this.attachContentRoot,
    this.afterFlush,
    this.onFlushFailure,
  });
  final RuntimeAdapter adapter;
  final NativelyEngine engine;
  final void Function() reassembleTree;
  final void Function() disposeTree;
  final void Function() closeEvents;
  final void Function() resetHost;

  /// Attaches the committed application root before its first readiness callback.
  final void Function()? attachContentRoot;
  final void Function()? afterFlush;
  final void Function(FrameworkFlushFailure)? onFlushFailure;
  bool _pending = false;
  bool _eventLoopTurnPending = false;
  bool _closed = false;
  bool _closing = false;
  bool _cleanupComplete = false;
  bool _contentRootAttached = false;
  int _scheduleGeneration = 0;

  void start() {
    if (!adapter.runsOnPlatformThread) {
      throw StateError(
        'The native runtime requires platform-thread execution.',
      );
    }
    adapter.installLifecycleHooks(
      reassemble: () => _runLifecycleCallback('hot reload', () {
        if (_closed) return;
        reassembleTree();
        requestFlush();
      }),
      restart: () => _close('hot restart', report: onFlushFailure),
    );
  }

  void requestFlush() {
    if (_closed || _pending) return;
    _pending = true;
    final generation = ++_scheduleGeneration;
    try {
      adapter.schedule(() {
        if (_closed || !_pending || generation != _scheduleGeneration) return;
        _pending = false;
        _runLifecycleCallback('scheduled frame', _flushEngine);
      });
    } catch (_) {
      _pending = false;
      rethrow;
    }
  }

  /// Ensures Dart receives another event-loop turn after synchronous native
  /// callback ingress, even when the callback did not schedule framework work.
  ///
  /// A `NativeCallable.isolateLocal` callback invokes Dart synchronously from
  /// the native platform thread. If a user callback reaches its first `await`
  /// before it calls [requestFlush], its continuation is queued as a Dart
  /// microtask, but there may otherwise be no Dart event waiting to wake the
  /// isolate after the native callback returns. Scheduling a no-op turn gives
  /// those microtasks a chance to resume.
  ///
  /// A pending framework flush already provides that wake-up, so no additional
  /// turn is scheduled in that case. Multiple wake requests coalesce.
  void requestEventLoopTurn() {
    if (_closed || _pending || _eventLoopTurnPending) return;
    _eventLoopTurnPending = true;
    try {
      adapter.schedule(() {
        if (_closed || !_eventLoopTurnPending) return;
        _eventLoopTurnPending = false;
      });
    } catch (_) {
      _eventLoopTurnPending = false;
      rethrow;
    }
  }

  /// Consumes already-scheduled work from a native platform-frame callback.
  ///
  /// Control events still use [RuntimeAdapter.schedule], so framework work never
  /// commits reentrantly while the native event callback is on the stack. The
  /// native scroll hosts emit an internal frame event after the callback unwinds,
  /// allowing latency-sensitive viewport maintenance to complete before the next
  /// frame is presented.
  bool flushPendingNow() {
    if (_closed || !_pending || engine.state != EngineState.idle) return false;
    _pending = false;
    _scheduleGeneration++;
    return _flushEngine();
  }

  /// Lifetime gate for the engine-owned synchronous range request. Existing
  /// pending work and coalesced listener delivery remain scheduled normally.
  RangePreparationResult prepareVisibleRange(
    RangePreparationResult Function() prepare,
  ) => _closed || _closing ? RangePreparationResult.closed : prepare();

  bool _flushEngine() {
    final report = onFlushFailure;
    var failed = false;
    var rollbackAcknowledgementOnly = false;
    engine.flush(
      onRollbackAcknowledgement: () => rollbackAcknowledgementOnly = true,
      onFlushFailure: report == null
          ? null
          : (failure) {
              failed = true;
              report(failure);
            },
    );
    if (failed ||
        rollbackAcknowledgementOnly ||
        engine.dirtyQueue.hasUnresolvedBuildFailure) {
      return false;
    }
    final attach = attachContentRoot;
    if (attach != null && !_contentRootAttached) {
      if (!_runLifecycleCallback('native content root attachment', attach)) {
        return false;
      }
      _contentRootAttached = true;
    }
    return _runLifecycleCallback('completed frame callback', () {
      afterFlush?.call();
    });
  }

  @pragma('vm:notify-debugger-on-exception')
  bool _runLifecycleCallback(String operation, void Function() callback) {
    try {
      callback();
      return true;
    } catch (error, stack) {
      final report = onFlushFailure;
      if (report == null) rethrow;
      report((
        error: error,
        stack: stack,
        phase: operation,
        ancestry: const [],
        layoutNode: null,
      ));
      return false;
    }
  }

  void close({void Function(FrameworkFlushFailure)? onFailure}) =>
      _close('runtime teardown', report: onFailure);

  @pragma('vm:notify-debugger-on-exception')
  void _close(
    String operation, {
    void Function(FrameworkFlushFailure)? report,
  }) {
    if (_closing || _cleanupComplete) return;
    _closing = true;
    final firstClose = !_closed;
    _closed = true;
    _pending = false;
    _eventLoopTurnPending = false;
    _scheduleGeneration++;
    final failures = <FrameworkFlushFailure>[];
    void attempt(String stage, void Function() release) {
      try {
        release();
      } catch (error, stack) {
        failures.add((
          error: error,
          stack: stack,
          phase: '$operation $stage',
          ancestry: const [],
          layoutNode: null,
        ));
      }
    }

    try {
      if (firstClose) attempt('event teardown', closeEvents);
      // Native presentations must release their content before Element disposal.
      // A failed reset leaves the stopped session's Dart resources retained;
      // explicit close may retry reset, but cannot revive scheduled work.
      var nativeReleased = false;
      attempt('native host reset', () {
        resetHost();
        nativeReleased = true;
      });
      if (nativeReleased) {
        attempt('element disposal', disposeTree);
        attempt('engine reset', engine.reset);
        _cleanupComplete = true;
      }
    } finally {
      _closing = false;
    }
    if (report != null) {
      for (final failure in failures) {
        report(failure);
      }
    } else if (failures.isNotEmpty) {
      throw StateError(
        'Runtime teardown failed: ${failures.map((failure) => failure.error).join('; ')}',
      );
    }
  }
}
