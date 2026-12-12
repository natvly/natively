import 'package:natively_native_model/natively_native_model.dart';

import '../native_control.dart';
import 'transaction.dart';

/// Binds one transaction to the application's existing mutation commit queue.
/// This object never adopts navigation state or releases presentation roots.
class NavigationTransactionCommit {
  NavigationTransactionCommit(this.root, this.navigation, this.transaction);

  final NativeControlRootElement root;
  final NavigationTransactions navigation;
  final NavigationTransaction transaction;
  bool _prepareQueued = false;
  bool _acknowledgeQueued = false;
  bool _beginAccepted = false;
  final _contentQueued = <(int, int)>{};
  Map<int, int>? _beginMetrics;
  int Function(NavigationEntry entry)? _rootNodeId;
  void Function()? _cancelPublicationWait;

  bool get _current =>
      !navigation.isFaulted && identical(navigation.active, transaction);

  /// Registers preparation against the committed, mounted Navigator container.
  /// The caller can cancel this registration when its mounted owner retires.
  void Function() prepareAfterMount(
    int Function(NavigationEntry entry) rootNodeId,
  ) {
    _rootNodeId = rootNodeId;
    return root.whenNativeNodeMounted(
      NativeNodeId(navigation.navigatorId),
      () => prepare(rootNodeId),
    );
  }

  /// Call once the staged empty roots have IDs in the shared materializer.
  void prepare(int Function(NavigationEntry entry) rootNodeId) {
    if (!_current || !transaction.needsPreparation || _prepareQueued) return;
    for (final entry in transaction.desired) {
      if (entry.spec.presentationSelectionError case final error?) {
        navigation.rejected(transaction.identity, error.toString());
        return;
      }
    }
    _rootNodeId = rootNodeId;
    final command = transaction.preparationCommand(
      rootNodeId,
      projectPresentation: navigation.projectPresentation,
    );
    _prepareQueued = true;
    root.queueMutation(
      NavigationMutation(command),
      isCurrent: () => _current && transaction.needsPreparation,
      onSuccess: () {
        navigation.accepted(transaction.identity);
        _beginIfReady();
      },
    );
  }

  /// Queue after scheduling content built/layout under this measured generation.
  /// The root stages this command after ordinary materialization. Only successful
  /// consumption of that entire batch acknowledges the generation's content.
  void contentReady(int presentationId, int generation) {
    bool eligible() =>
        _current &&
        transaction.isPreparing &&
        (root.measurementContext?.platform != 1 || generation > 1) &&
        transaction.measuredGeneration(presentationId) == generation;
    if (!eligible() || !_contentQueued.add((presentationId, generation))) {
      return;
    }
    root.queueMutation(
      NavigationMutation(
        NativeNavigationCommand.contentReady(
          transaction.identity,
          presentationId,
          generation,
        ),
      ),
      isCurrent: eligible,
      onSuccess: () {
        final rootId = _rootNodeId?.call(
          transaction.desired.singleWhere(
            (entry) => entry.presentationId == presentationId,
          ),
        );
        if (rootId != null && rootId > 0) {
          root.didAttachNativePresentationRoot(NativeNodeId(rootId));
        }
        if (navigation.contentCommitted(
          transaction.identity,
          presentationId,
          generation,
        )) {
          _beginIfReady();
        }
      },
    );
    _beginIfReady();
  }

  void _beginIfReady() {
    if (!_current || !transaction.isPreparing || _beginAccepted) {
      return;
    }
    // An unpublished Navigator may prepare its Fragment and route content,
    // but BEGIN would start the ordinary visible page transition.
    final navigatorNode = NativeNodeId(navigation.navigatorId);
    if (root.isStagedNativeNode(navigatorNode)) {
      _cancelPublicationWait ??= root.whenStagedNativeNodePublished(
        navigatorNode,
        () {
          _cancelPublicationWait = null;
          _beginIfReady();
        },
      );
      return;
    }
    _cancelPublicationWait?.call();
    _cancelPublicationWait = null;
    // Hosts validate content-ready and begin together against shadow state, then
    // consume them after ordinary node mutations in the same atomic batch. UIKit
    // needs both within the authoritative viewIsAppearing frame flush.
    for (final id in transaction.incomingMeasuredPresentationIds) {
      final generation = transaction.measuredGeneration(id);
      if (generation == null ||
          (!transaction.isPresentationContentReady(id) &&
              !_contentQueued.contains((id, generation)))) {
        return;
      }
    }
    final metrics = {
      for (final id in transaction.incomingMeasuredPresentationIds)
        id: transaction.measuredGeneration(id)!,
    };
    final previous = _beginMetrics;
    if (previous != null &&
        previous.length == metrics.length &&
        metrics.entries.every((entry) => previous[entry.key] == entry.value)) {
      return;
    }
    _beginMetrics = metrics;
    root.queueMutation(
      NavigationMutation(NativeNavigationCommand.begin(transaction.identity)),
      isCurrent: () =>
          _current &&
          transaction.isPreparing &&
          !_beginAccepted &&
          metrics.entries.every(
            (entry) => transaction.measuredGeneration(entry.key) == entry.value,
          ),
      onSuccess: () => _beginAccepted = true,
    );
    // Transport acceptance is not a began observation or terminal settlement.
  }

  void acknowledge() {
    final outcome = transaction.outcome;
    if (navigation.isFaulted || outcome == null || _acknowledgeQueued) return;
    _acknowledgeQueued = true;
    final revision =
        transaction.identity.baseRevision +
        (outcome == NavigationOutcome.committed ? 1 : 0);
    root.queueMutation(
      NavigationMutation(
        NativeNavigationCommand.acknowledge(
          transaction.identity,
          outcome,
          revision,
        ),
      ),
      acknowledgesFailedDestination: transaction.acknowledgesFailedDestination,
      // Settlement may already have moved this transaction out of the slot
      // (ADR-0023, 2026-11-17); a later settlement may advance the revision.
      isCurrent: () =>
          !navigation.isFaulted &&
          (identical(navigation.active, transaction) ||
              navigation.isReleasing(transaction)) &&
          transaction.outcome == outcome,
    );
    // Only the correlated native released event permits resource disposal.
  }

  void cancelPublicationWait() {
    _cancelPublicationWait?.call();
    _cancelPublicationWait = null;
  }
}
