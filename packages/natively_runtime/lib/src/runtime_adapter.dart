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
    this.afterFlush,
  });
  final RuntimeAdapter adapter;
  final NativelyEngine engine;
  final void Function() reassembleTree;
  final void Function() disposeTree;
  final void Function() closeEvents;
  final void Function() resetHost;
  final void Function()? afterFlush;
  bool _pending = false;
  bool _closed = false;

  void start() {
    if (!adapter.runsOnPlatformThread) {
      throw StateError(
        'The native runtime requires platform-thread execution.',
      );
    }
    adapter.installLifecycleHooks(
      reassemble: () {
        if (_closed) return;
        reassembleTree();
        requestFlush();
      },
      restart: close,
    );
  }

  void requestFlush() {
    if (_closed || _pending) return;
    _pending = true;
    try {
      adapter.schedule(() {
        _pending = false;
        if (_closed) return;
        engine.flush();
        afterFlush?.call();
      });
    } catch (_) {
      _pending = false;
      rethrow;
    }
  }

  void close() {
    if (_closed) return;
    _closed = true;
    _pending = false;
    // Teardown must attempt every owned resource even if one destructor fails.
    final failures = <Object>[];
    for (final release in [closeEvents, disposeTree, engine.reset, resetHost]) {
      try {
        release();
      } catch (error) {
        failures.add(error);
      }
    }
    if (failures.isNotEmpty) {
      throw StateError('Runtime teardown failed: ${failures.join('; ')}');
    }
  }
}
