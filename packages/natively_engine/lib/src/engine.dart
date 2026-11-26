// Production framework execution, flush loop, and coordination engine.
//
// Conforms to docs/RUNTIME_LIFECYCLE.md, docs/PERFORMANCE_ARCHITECTURE.md,
// docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

import 'package:natively_foundation/natively_foundation.dart'
    show reportFrameworkError;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'diff.dart';
import 'dirty_queue.dart';
import 'materializer.dart';
import 'metrics.dart';

typedef FrameworkFlushFailure = ({
  Object error,
  StackTrace stack,
  String phase,
  List<Widget> ancestry,
  LayoutNode? layoutNode,
});

/// Result codes of ADR-0043's optional synchronous range capability v1.
enum RangePreparationResult {
  complete,
  busy,
  failureBarrier,
  closed,
  constraints,
  scope,
  failed,
}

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

  /// Applies pending application configuration in an ordinary frame.
  void Function()? configureRoot;

  /// Stages failure controls and acknowledgements without retrying failed layout.
  NativeMaterializationResult? Function(NativeTreeSnapshot)?
  stageFailedDestinationControls;

  /// Lets a host adapter defer an unresolved layout retry until native release.
  bool Function(LayoutNode)? blocksFailedLayoutRetry;

  bool get _failedLayoutRetryBlocked {
    final owner = layoutOwner;
    final node = owner?.failedNode;
    return node != null &&
        identical(node.owner, owner) &&
        node.needsLayout &&
        (blocksFailedLayoutRetry?.call(node) ?? false);
  }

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
  bool _preparingAccessory = false;
  bool _deferUntilOrdinaryFrame = false;

  bool get defersAccessoryIngress =>
      _preparingAccessory || _deferUntilOrdinaryFrame;

  void Function(NativeEventDescriptor, Object, StackTrace)? onEventError;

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
    if (_state == EngineState.committingNative || defersAccessoryIngress) {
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

  @pragma('vm:notify-debugger-on-exception')
  void _dispatchEventNow(NativeEventDescriptor descriptor, Object? payload) {
    _state = EngineState.dispatchingEvent;
    try {
      final callback = _eventCallbacks[descriptor];
      callback?.call(payload);
    } catch (error, stack) {
      final report = onEventError;
      if (report == null) rethrow;
      _state = EngineState.idle;
      report(descriptor, error, stack);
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

  /// ADR-0057 reserves the engine while computing and acknowledging a native
  /// allocation. The mounted pipeline and its desired snapshot stay idle.
  int prepareStandaloneAccessoryLayout({
    required Element scope,
    required LayoutNode layoutScope,
    required int Function() prepareAndApply,
  }) {
    if (_state != EngineState.idle || _preparingAccessory) return 1;
    if (_rootElement == null || !scope.isActive) return 2;
    if (_hasPendingFailedCommit ||
        dirtyQueue.hasUnresolvedBuildFailure ||
        layoutOwner?.failedNode != null ||
        dirtyQueue.hasWorkAffecting(scope) ||
        layoutOwner?.hasWorkAffecting(layoutScope) != false) {
      return 1;
    }

    _preparingAccessory = true;
    _state = EngineState.committingNative;
    try {
      return prepareAndApply();
    } finally {
      _state = EngineState.idle;
      _preparingAccessory = false;
      _deferUntilOrdinaryFrame = _deferredCommitEvents.isNotEmpty;
    }
  }

  /// Runs the ordinary pipeline within one already laid-out native viewport.
  /// No event dispatch, navigation publication or unrelated work is admitted.
  RangePreparationResult prepareVisibleRange({
    required Element scope,
    required LayoutNode layoutScope,
    required NativeNodeId nativeScope,
    required void Function() prepare,
    required bool Function() isReady,
    required NativeMaterializationResult Function(NativeTreeSnapshot)
    materialise,
    required void Function(Object, StackTrace) onError,
    void Function(FrameworkFlushFailure)? onFlushFailure,
  }) {
    if (_state != EngineState.idle || defersAccessoryIngress) {
      return RangePreparationResult.busy;
    }
    if (_rootElement == null || !scope.isActive) {
      return RangePreparationResult.closed;
    }
    if (_hasPendingFailedCommit || dirtyQueue.hasUnresolvedBuildFailure) {
      return RangePreparationResult.failureBarrier;
    }
    final owner = layoutOwner;
    if (owner == null ||
        !dirtyQueue.workIsConfinedTo(scope) ||
        !owner.workIsConfinedTo(layoutScope)) {
      return RangePreparationResult.scope;
    }
    if (_failedLayoutRetryBlocked) return RangePreparationResult.failureBarrier;

    var failed = false;
    try {
      _flush(
        scope: scope,
        layoutScope: layoutScope,
        prepare: prepare,
        onFlushFailure: onFlushFailure == null
            ? null
            : (failure) {
                failed = true;
                onFlushFailure(failure);
              },
        scopedMaterialise: (previous) {
          if (!isReady()) throw const _RangeNotReady();
          final result = materialise(previous);
          if (!result.promoteSnapshotOnCommit ||
              result.buildCommitBatch != null ||
              result.preCommitMutations.isNotEmpty ||
              result.additionalMutations.isNotEmpty ||
              (result.observedDiffBase != null &&
                  !_rangeSnapshotIsConfined(
                    previous,
                    result.observedDiffBase!,
                    nativeScope,
                  )) ||
              !_rangeSnapshotIsConfined(
                previous,
                result.snapshot,
                nativeScope,
              )) {
            throw const _RangeNotReady();
          }
          return result;
        },
      );
      return failed || dirtyQueue.hasUnresolvedBuildFailure
          ? RangePreparationResult.failed
          : RangePreparationResult.complete;
    } catch (error, stack) {
      if (error is _RangeNotReady ||
          !dirtyQueue.workIsConfinedTo(scope) ||
          !owner.workIsConfinedTo(layoutScope)) {
        return RangePreparationResult.scope;
      }
      onError(error, stack);
      return RangePreparationResult.failed;
    }
  }

  static bool _rangeSnapshotIsConfined(
    NativeTreeSnapshot previous,
    NativeTreeSnapshot next,
    NativeNodeId scope,
  ) {
    bool inside(NativeTreeSnapshot tree, NativeNodeId id) {
      for (NativeNodeId? current = id; current != null;) {
        if (current == scope) return true;
        current = tree.nodes[current]?.parentId;
      }
      return false;
    }

    if (previous.rootId != next.rootId ||
        previous.presentationRootIds.length !=
            next.presentationRootIds.length ||
        !previous.presentationRootIds.every(
          next.presentationRootIds.contains,
        )) {
      return false;
    }
    for (final id in {...previous.nodes.keys, ...next.nodes.keys}) {
      final old = previous.nodes[id];
      final desired = next.nodes[id];
      if (old == desired) continue;
      // Existing nodes must be inside in both trees. Deleted nodes use the old
      // ancestry; new nodes use the desired ancestry. Reparenting cannot escape.
      if ((old != null && !inside(previous, id)) ||
          (desired != null && !inside(next, id))) {
        return false;
      }
    }
    return true;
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
  MutationBatch flush({
    int maxRebuilds = 1000,
    EngineMetrics? metrics,
    void Function(FrameworkFlushFailure)? onFlushFailure,
    void Function()? onRollbackAcknowledgement,
  }) => _flush(
    maxRebuilds: maxRebuilds,
    metrics: metrics,
    onFlushFailure: onFlushFailure,
    onRollbackAcknowledgement: onRollbackAcknowledgement,
  );

  @pragma('vm:notify-debugger-on-exception')
  MutationBatch _flush({
    int maxRebuilds = 1000,
    EngineMetrics? metrics,
    Element? scope,
    LayoutNode? layoutScope,
    void Function()? prepare,
    void Function(FrameworkFlushFailure)? onFlushFailure,
    void Function()? onRollbackAcknowledgement,
    NativeMaterializationResult Function(NativeTreeSnapshot)? scopedMaterialise,
  }) {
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
    if (scope == null && _deferUntilOrdinaryFrame) {
      _deferUntilOrdinaryFrame = false;
      _drainDeferredCommitEvents();
    }

    void Function()? afterCommit;
    FrameworkFlushFailure? failure;
    FrameworkFlushFailure? commitCleanupFailure;
    var rollbackAcknowledged = false;
    var phase = 'reconciliation';
    final effectRoot = _rootElement;

    void recordCommitCleanupFailure(Object error, StackTrace stack) {
      commitCleanupFailure = (
        error: error,
        stack: stack,
        phase: '$phase cleanup',
        ancestry: const [],
        layoutNode: null,
      );
    }

    dirtyQueue.beginTransaction(maxRebuilds);
    _state = EngineState.flushingFramework;
    try {
      if (scope == null) {
        final recovery = stageFailedDestinationControls?.call(
          _committedSnapshot,
        );
        if (recovery != null) {
          final commands = recovery.additionalMutations;
          phase =
              commands.whereType<NavigationMutation>().any(
                (mutation) =>
                    mutation.command.action ==
                    NativeNavigationAction.failPreparation,
              )
              ? 'native preparation failure recovery'
              : 'native rollback acknowledgement';
          if (commands.isEmpty ||
              !identical(recovery.snapshot, _committedSnapshot) ||
              recovery.promoteSnapshotOnCommit ||
              commands.any(
                (mutation) =>
                    mutation is! NavigationMutation ||
                    (mutation.command.action !=
                            NativeNavigationAction.failPreparation &&
                        (mutation.command.action !=
                                NativeNavigationAction.acknowledgeSettlement ||
                            mutation.command.outcome !=
                                NavigationOutcome.rolledBack)) ||
                    _committedSnapshot[NativeNodeId(
                          mutation.command.identity.navigatorId,
                        )] ==
                        null,
              )) {
            _runCommitFailureHandler(recovery, recordCommitCleanupFailure);
            throw StateError('Invalid failed-destination acknowledgement.');
          }
          onRollbackAcknowledgement?.call();
          final batch = MutationBatch(commands);
          _commitNativeBatch(
            batch,
            recovery,
            recordCommitCleanupFailure,
            acknowledgementOnly: true,
          );
          rollbackAcknowledged = true;
          return batch;
        }
      }

      // Step 1: Process dirty framework elements.
      if (scope == null) {
        final configure = configureRoot;
        final root = _rootElement;
        dirtyQueue.flush(
          maxRebuilds: maxRebuilds,
          rootConfiguration: configure == null || root == null
              ? null
              : (
                  root: root,
                  apply: () {
                    phase = 'root configuration';
                    configure();
                    phase = 'reconciliation';
                  },
                ),
        );
      } else {
        dirtyQueue.permitLayoutConfiguration(true);
        dirtyQueue.runLayoutConfiguration(scope, prepare!);
      }

      // A failed projection is not a successful empty frame. Healthy Dart
      // builds may advance, but the shared native snapshot waits for recovery.
      if (dirtyQueue.hasUnresolvedBuildFailure ||
          (scope == null && _failedLayoutRetryBlocked)) {
        return MutationBatch.empty;
      }

      // Step 2: Flush dirty layout nodes.
      phase = 'layout';
      dirtyQueue.permitLayoutConfiguration(true);
      final int laidOut;
      try {
        laidOut = layoutOwner?.flushLayout(scope: layoutScope) ?? 0;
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
      phase = 'native projection';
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
      if (scopedMaterialise == null && !_hasPendingFailedCommit) {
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
      if (scopedMaterialise != null) {
        matResult = scopedMaterialise(_committedSnapshot);
      } else if (activeRoot == null) {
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
        afterCommit = matResult.afterCommit;
        return MutationBatch.empty;
      }

      // Step 5: Commit to native consumer. A non-empty batch must never be
      // treated as committed when there is no consumer to receive it.
      phase = 'native commit';
      if (!_commitNativeBatch(
        finalBatch,
        matResult,
        recordCommitCleanupFailure,
      )) {
        return MutationBatch.empty;
      }
      if (matResult.promoteSnapshotOnCommit) {
        afterCommit = matResult.afterCommit;
      }
      return finalBatch;
    } catch (error, stack) {
      if (onFlushFailure == null) rethrow;
      final build = dirtyQueue.describeBuildFailure(error, stack);
      final layoutNode = phase == 'layout' ? layoutOwner?.failedNode : null;
      if (scope != null &&
          (error is _RangeNotReady ||
              (build == null &&
                  layoutNode == null &&
                  (!dirtyQueue.workIsConfinedTo(scope) ||
                      !layoutOwner!.workIsConfinedTo(layoutScope!))))) {
        rethrow;
      }
      failure = (
        error: error,
        stack: build?.stack ?? stack,
        phase: build == null ? phase : 'build',
        ancestry: build?.ancestry ?? const [],
        layoutNode: build == null ? layoutNode : null,
      );
      return MutationBatch.empty;
    } finally {
      dirtyQueue.endTransaction();
      _state = EngineState.idle;
      if (failure != null) {
        onFlushFailure!(failure);
      }
      if (commitCleanupFailure case final cleanup?) {
        if (onFlushFailure == null) {
          reportFrameworkError(cleanup.phase, cleanup.error, cleanup.stack);
        } else {
          onFlushFailure(cleanup);
        }
      }
      if (scope == null && (rollbackAcknowledged || !_hasPendingFailedCommit)) {
        _drainDeferredCommitEvents();
        if (identical(_rootElement, effectRoot) &&
            effectRoot?.isActive == true) {
          // Outside the configuration failure/rollback boundary. Native effects
          // can synchronously publish geometry through the idle frame handoff.
          try {
            afterCommit?.call();
          } catch (error, stack) {
            if (onFlushFailure == null) rethrow;
            onFlushFailure((
              error: error,
              stack: stack,
              phase: 'native post-commit effect',
              ancestry: const [],
              layoutNode: null,
            ));
          }
        }
      }
    }
  }

  bool _commitNativeBatch(
    MutationBatch batch,
    NativeMaterializationResult result,
    void Function(Object, StackTrace) recordCleanupFailure, {
    bool acknowledgementOnly = false,
  }) {
    _state = EngineState.committingNative;
    var consumed = false;
    try {
      final activeConsumer = consumer;
      if (activeConsumer == null) {
        throw StateError(
          'NativelyEngine cannot commit a non-empty MutationBatch without '
          'a MutationConsumer.',
        );
      }
      activeConsumer.consume(batch);
      consumed = true;
      if (!acknowledgementOnly) {
        if (result.promoteSnapshotOnCommit) {
          _committedSnapshot = result.snapshot;
        }
        _hasPendingFailedCommit = false;
        _hasEstablishedNativeState = true;
      }
      result.onCommitSuccess?.call();
      return true;
    } catch (error) {
      _deferredCommitEvents.clear();
      if (!acknowledgementOnly) _hasPendingFailedCommit = true;
      _runCommitFailureHandler(result, recordCleanupFailure);
      if (!consumed && !acknowledgementOnly) {
        try {
          if (result.onCommitRejected?.call(error) == true) return false;
        } catch (handlerError, stack) {
          recordCleanupFailure(handlerError, stack);
        }
      }
      rethrow;
    }
  }

  void _runCommitFailureHandler(
    NativeMaterializationResult result,
    void Function(Object, StackTrace) recordCleanupFailure,
  ) {
    try {
      result.onCommitFailure?.call();
    } catch (error, stack) {
      recordCleanupFailure(error, stack);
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
      configureRoot = null;
      stageFailedDestinationControls = null;
      blocksFailedLayoutRetry = null;
      _eventCallbacks.clear();
      _deferredCommitEvents.clear();
      _deferUntilOrdinaryFrame = false;
      _committedSnapshot = const NativeTreeSnapshot.empty();
      _hasPendingFailedCommit = false;
      _hasEstablishedNativeState = false;
    } finally {
      _state = EngineState.idle;
    }
  }
}

class _RangeNotReady implements Exception {
  const _RangeNotReady();
}
