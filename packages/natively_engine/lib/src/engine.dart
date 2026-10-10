// Production framework execution, flush loop, and coordination engine.
//
// Conforms to docs/RUNTIME_LIFECYCLE.md, docs/PERFORMANCE_ARCHITECTURE.md,
// docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'diff.dart';
import 'dirty_queue.dart';
import 'materializer.dart';
import 'metrics.dart';

/// Execution lifecycle state for [NativelyEngine].
enum EngineState {
  /// Engine is idle, waiting for framework work or platform events.
  idle,

  /// Framework rebuilds, reconciliation, and layout are actively flushing.
  flushingFramework,

  /// Canonical mutations are being committed to the native host/transport.
  committingNative,

  /// A platform event is currently being dispatched to a Dart callback.
  dispatchingEvent,

  /// Engine is resetting during hot restart or teardown.
  resetting,
}

/// Production framework execution coordinator for Natively.
///
/// Coordinates the execution pipeline:
/// 1. Flushes dirty Elements via [ProductionDirtyQueue].
/// 2. Flushes layout invalidations via [LayoutOwner].
/// 3. Materialises desired platform-neutral [NativeTreeSnapshot].
/// 4. Diffs previous committed snapshot vs next desired snapshot.
/// 5. Commits canonical [MutationBatch] to [MutationConsumer].
/// 6. Advances committed snapshot only after successful commit.
class NativelyEngine {
  NativelyEngine({
    ProductionDirtyQueue? dirtyQueue,
    NativeDiffer? differ,
    this.layoutOwner,
    this.materializer,
    this.consumer,
  }) : dirtyQueue = dirtyQueue ?? ProductionDirtyQueue(),
       differ = differ ?? const NativeDiffer();

  /// Production scheduler for dirty framework elements.
  final ProductionDirtyQueue dirtyQueue;

  /// Native-state diffing engine.
  final NativeDiffer differ;

  /// The active [LayoutOwner] managing structural layout.
  LayoutOwner? layoutOwner;

  /// The active materializer turning elements into [NativeTreeSnapshot].
  NativeTreeMaterializer? materializer;

  /// The active consumer receiving committed [MutationBatch]es.
  MutationConsumer? consumer;

  Element? _rootElement;

  /// The root framework [Element] managed by this engine.
  Element? get rootElement => _rootElement;
  set rootElement(Element? value) {
    if (_rootElement == value) return;
    _rootElement = value;
    _hasEstablishedNativeState = false;
    if (_rootElement != null) {
      _rootElement!.assignScheduler(dirtyQueue);
    }
  }

  EngineState _state = EngineState.idle;

  /// Current reentrancy/lifecycle state of the engine.
  EngineState get state => _state;

  NativeTreeSnapshot _committedSnapshot = const NativeTreeSnapshot.empty();

  /// Last successfully committed native logical snapshot.
  NativeTreeSnapshot get committedSnapshot => _committedSnapshot;

  /// Accepts a publication baseline only after the matching native event has
  /// passed through the engine's commit-event guard.
  bool promotePublishedSnapshot(
    NativeTreeSnapshot expected,
    NativeTreeSnapshot published,
  ) {
    if ((_state != EngineState.idle &&
            _state != EngineState.dispatchingEvent) ||
        !identical(_committedSnapshot, expected)) {
      return false;
    }
    _committedSnapshot = published;
    return true;
  }

  final Map<NativeEventDescriptor, void Function(Object? payload)>
  _eventCallbacks = {};

  final List<(NativeEventDescriptor, Object?)> _deferredCommitEvents = [];

  bool _hasPendingFailedCommit = false;
  bool _hasEstablishedNativeState = false;

  /// Whether the last commit attempt failed and needs to be retried.
  bool get hasPendingFailedCommit => _hasPendingFailedCommit;

  /// Registers a Dart callback for a native event.
  ///
  /// Callback replacement does NOT modify the platform-neutral event descriptor
  /// and does not cause native control recreation.
  void registerEventCallback(
    NativeEventDescriptor descriptor,
    void Function(Object? payload) callback,
  ) {
    _eventCallbacks[descriptor] = callback;
  }

  /// Unregisters a Dart callback for a native event.
  void unregisterEventCallback(NativeEventDescriptor descriptor) {
    _eventCallbacks.remove(descriptor);
  }

  /// Dispatches an event from the host platform to the registered Dart callback.
  ///
  /// Invariant: Does NOT synchronously flush or commit the framework. State changes
  /// made inside the callback schedule work on [dirtyQueue], which is processed
  /// when the framework flush loop is subsequently invoked.
  void dispatchEvent(NativeEventDescriptor descriptor, [Object? payload]) {
    if (_state == EngineState.committingNative) {
      // Native hosts may synchronously report events caused by the mutation
      // currently being applied (for example scroll position/completion).
      // Never re-enter framework callbacks while the native transaction is
      // still on the stack. The successful commit path drains these events
      // after commit acknowledgement and after the engine returns to idle.
      _deferredCommitEvents.add((descriptor, payload));
      return;
    }
    if (_state != EngineState.idle) {
      throw StateError(
        'NativelyEngine.dispatchEvent() called while engine is in state $_state',
      );
    }

    _dispatchEventNow(descriptor, payload);
  }

  void _dispatchEventNow(NativeEventDescriptor descriptor, Object? payload) {
    _state = EngineState.dispatchingEvent;
    try {
      final callback = _eventCallbacks[descriptor];
      callback?.call(payload);
    } finally {
      _state = EngineState.idle;
    }
  }

  void _drainDeferredCommitEvents() {
    if (_deferredCommitEvents.isEmpty) return;
    final pending = List<(NativeEventDescriptor, Object?)>.of(
      _deferredCommitEvents,
    );
    _deferredCommitEvents.clear();
    for (final event in pending) {
      _dispatchEventNow(event.$1, event.$2);
    }
  }

  /// Executes a framework flush pass.
  ///
  /// Follows the ordering defined in `docs/RUNTIME_LIFECYCLE.md`:
  /// 1. Rebuild dirty elements.
  /// 2. Relayout dirty layout nodes.
  /// 3. Materialise next desired native state.
  /// 4. Diff against previous committed state.
  /// 5. Commit mutations to host.
  /// 6. Advance committed snapshot on success.
  ///
  /// Reentrancy guard: Throws [StateError] if invoked while already flushing,
  /// committing, or dispatching an event.
  MutationBatch flush({int maxRebuilds = 1000, EngineMetrics? metrics}) {
    if (_state == EngineState.flushingFramework) {
      throw StateError(
        'NativelyEngine.flush() called reentrantly while already flushing framework.',
      );
    }
    if (_state == EngineState.committingNative) {
      throw StateError(
        'NativelyEngine.flush() called reentrantly while committing native mutations.',
      );
    }
    if (_state == EngineState.dispatchingEvent) {
      throw StateError(
        'NativelyEngine.flush() called during event dispatch. '
        'Framework flushes must occur after event dispatch unwinds.',
      );
    }

    var committedNativeBatch = false;
    dirtyQueue.beginTransaction(maxRebuilds);
    _state = EngineState.flushingFramework;
    try {
      // Step 1: Process dirty framework elements.
      dirtyQueue.flush(maxRebuilds: maxRebuilds);

      // Step 2: Flush dirty layout nodes.
      dirtyQueue.permitLayoutConfiguration(true);
      final int laidOut;
      try {
        laidOut = layoutOwner?.flushLayout() ?? 0;
      } finally {
        dirtyQueue.permitLayoutConfiguration(false);
      }
      final rebuilt = dirtyQueue.transactionRebuilds;
      if (metrics != null) {
        metrics.elementsRebuilt += rebuilt;
        metrics.layoutNodesLaidOut += laidOut;
      }
      if (layoutOwner?.hasPendingLayout ?? false) {
        throw StateError(
          'NativelyEngine cannot materialise native state while layout work '
          'remains pending. All structural layout must resolve before native '
          'materialisation begins.',
        );
      }

      if (dirtyQueue.hasLiveScheduledWork) {
        throw StateError(
          'NativelyEngine cannot materialise with pending build work.',
        );
      }

      // Step 3: Materialise next desired native logical state. A mounted
      // framework root requires an explicit materializer; silently treating a
      // configured tree as empty could generate destructive deletions.
      final activeRoot = _rootElement;
      final activeMaterializer = materializer;
      if (activeRoot != null && activeMaterializer == null) {
        throw StateError(
          'NativelyEngine cannot flush a non-null rootElement without a '
          'NativeTreeMaterializer.',
        );
      }

      // If every invalidation domain is clean, skip materialisation and diff
      // entirely. A failed commit must still retry from the last committed
      // snapshot, so it intentionally bypasses this fast path.
      if (!_hasPendingFailedCommit) {
        if (activeRoot == null && _committedSnapshot.isEmpty) {
          return MutationBatch.empty;
        }

        final invalidationSource =
            activeMaterializer is NativeInvalidationSource
            ? activeMaterializer as NativeInvalidationSource
            : null;
        if (_hasEstablishedNativeState &&
            rebuilt == 0 &&
            laidOut == 0 &&
            activeRoot != null &&
            invalidationSource != null &&
            !invalidationSource.hasPendingNativeChanges) {
          return MutationBatch.empty;
        }
      }

      final NativeMaterializationResult matResult;
      if (activeRoot == null) {
        matResult = const NativeMaterializationResult(
          snapshot: NativeTreeSnapshot.empty(),
          changeSet: NativeChangeSet.full,
          materializedNodeCount: 0,
        );
      } else if (activeMaterializer is IncrementalNativeTreeMaterializer) {
        matResult = activeMaterializer.materialiseIncremental(
          rootElement: activeRoot,
          previous: _committedSnapshot,
        );
      } else {
        final snapshot = activeMaterializer!.materialise(activeRoot);
        matResult = NativeMaterializationResult(
          snapshot: snapshot,
          changeSet: NativeChangeSet.full,
          materializedNodeCount: snapshot.nodeCount,
        );
      }
      final nextSnapshot = matResult.snapshot;
      if (metrics != null && matResult.materializedNodeCount != null) {
        metrics.nativeNodesMaterialised += matResult.materializedNodeCount!;
      }

      // Step 4: Include authoritative native observations in the diff baseline.
      final batch = differ.diff(
        previous: matResult.observedDiffBase ?? _committedSnapshot,
        next: nextSnapshot,
        changeSet: matResult.changeSet,
        metrics: metrics,
      );

      final hasSupplementalMutations =
          matResult.preCommitMutations.isNotEmpty ||
          matResult.additionalMutations.isNotEmpty;
      final ordinaryBatch = hasSupplementalMutations
          ? MutationBatch([
              ...matResult.preCommitMutations,
              ...batch.mutations,
              ...matResult.additionalMutations,
            ])
          : batch;
      final finalBatch =
          matResult.buildCommitBatch?.call(ordinaryBatch) ?? ordinaryBatch;

      if (finalBatch.isEmpty) {
        if (!matResult.promoteSnapshotOnCommit) {
          throw StateError(
            'A staged native commit must contain a publication mutation.',
          );
        }
        // No host mutation is required, so advancing the logical committed
        // snapshot is safe and preserves structural sharing for the next pass.
        _committedSnapshot = nextSnapshot;
        _hasPendingFailedCommit = false;
        _hasEstablishedNativeState = true;
        matResult.onCommitSuccess?.call();
        return MutationBatch.empty;
      }

      // Step 5: Commit to native consumer. A non-empty batch must never be
      // treated as committed when there is no consumer to receive it.
      _state = EngineState.committingNative;
      try {
        final activeConsumer = consumer;
        if (activeConsumer == null) {
          throw StateError(
            'NativelyEngine cannot commit a non-empty MutationBatch without '
            'a MutationConsumer.',
          );
        }
        activeConsumer.consume(finalBatch);
        // Step 6: Staging commits do not replace the published baseline.
        if (matResult.promoteSnapshotOnCommit) {
          _committedSnapshot = nextSnapshot;
        }
        _hasPendingFailedCommit = false;
        _hasEstablishedNativeState = true;
        matResult.onCommitSuccess?.call();
        committedNativeBatch = true;
        return finalBatch;
      } catch (commitError) {
        _deferredCommitEvents.clear();
        _hasPendingFailedCommit = true;
        matResult.onCommitFailure?.call();
        rethrow;
      }
    } finally {
      dirtyQueue.endTransaction();
      _state = EngineState.idle;
      if (committedNativeBatch) {
        _drainDeferredCommitEvents();
      }
    }
  }

  /// Resets the engine, clearing all trees, queues, and committed snapshots.
  ///
  /// Used for hot restart and teardown.
  void reset() {
    _state = EngineState.resetting;
    try {
      dirtyQueue.clear();
      layoutOwner = null;
      _rootElement = null;
      materializer = null;
      _eventCallbacks.clear();
      _deferredCommitEvents.clear();
      _committedSnapshot = const NativeTreeSnapshot.empty();
      _hasPendingFailedCommit = false;
      _hasEstablishedNativeState = false;
    } finally {
      _state = EngineState.idle;
    }
  }
}
