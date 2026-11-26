// Native materialisation boundary for Natively engine.
//
// Conforms to docs/NODE_MODEL.md, docs/PERFORMANCE_ARCHITECTURE.md,
// docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

/// Result of an incremental native tree materialisation pass.
class NativeMaterializationResult {
  const NativeMaterializationResult({
    required this.snapshot,
    this.observedDiffBase,
    this.changeSet = NativeChangeSet.full,
    this.materializedNodeCount,
    this.preCommitMutations = const [],
    this.additionalMutations = const [],
    this.buildCommitBatch,
    this.promoteSnapshotOnCommit = true,
    this.onCommitSuccess,
    this.onCommitFailure,
    this.onCommitRejected,
    this.afterCommit,
  });

  /// Resulting platform-neutral desired native tree.
  final NativeTreeSnapshot snapshot;

  /// Committed state overlaid with authoritative host event observations.
  /// This is a diff baseline only; [snapshot] remains the state committed on
  /// success. Observations must survive failure and be acknowledged on success.
  /// See ADR-0022.
  final NativeTreeSnapshot? observedDiffBase;

  /// Precise changes relative to the previous committed snapshot.
  final NativeChangeSet changeSet;

  /// Number of native nodes actually materialised/visited to produce [snapshot].
  ///
  /// Incremental materializers should provide this so optional engine metrics
  /// represent real work rather than the total snapshot size. `null` means the
  /// materializer did not expose a precise count.
  final int? materializedNodeCount;

  /// Mutations that must be applied before the ordinary tree diff in the
  /// same native commit. Publication admission uses this ordering so the host
  /// can close an old projection to new input before processing replacement
  /// mutations. The materializer still owns their production and validation.
  final List<NativeMutation> preCommitMutations;

  /// Imperative or out-of-band mutations produced during materialisation
  /// (e.g., programmatic scroll jumps or imperative commands queued by widgets/elements).
  final List<NativeMutation> additionalMutations;

  /// Optionally encloses the canonical diff and supplemental mutations in a
  /// native publication record. The engine still computes the ordinary diff
  /// against the last published snapshot before invoking this builder.
  final MutationBatch Function(MutationBatch ordinaryBatch)? buildCommitBatch;

  /// Whether a successful host commit makes [snapshot] the published baseline.
  /// OPEN/STAGE commits retain the old baseline; PUBLISH advances it.
  final bool promoteSnapshotOnCommit;

  /// Invoked when the transaction committing these mutations succeeds.
  final void Function()? onCommitSuccess;

  /// Invoked when the transaction committing these mutations fails.
  final void Function()? onCommitFailure;

  /// Recognizes an expected native consumer rejection after failure cleanup.
  /// A handled rejection still leaves the committed snapshot unchanged.
  final bool Function(Object error)? onCommitRejected;

  /// Applies a current, one-shot native effect after configuration is
  /// acknowledged, the engine is idle, and deferred observations are delivered.
  /// Not called for failed or unpublished commits. An effect failure propagates
  /// without rolling back acknowledged configuration or retrying the effect.
  /// The producer owns current-intent validation and one-shot consumption.
  final void Function()? afterCommit;
}

/// Optional capability implemented by materializers that can answer whether
/// native synchronization work is pending without materialising the tree.
///
/// The engine uses this seam to make a completely clean flush O(1). A
/// materializer that does not implement this interface remains correct, but the
/// engine conservatively materialises it because it cannot prove that native
/// state is clean.
abstract interface class NativeInvalidationSource {
  bool get hasPendingNativeChanges;
}

/// Contract for materialising framework/layout state into a platform-neutral
/// [NativeTreeSnapshot].
///
/// This intentionally retains the Phase 3 single-method contract. Existing
/// materializers therefore continue to work and fall back to full
/// materialisation/diffing unless they opt into [IncrementalNativeTreeMaterializer].
abstract interface class NativeTreeMaterializer {
  NativeTreeSnapshot materialise(Element rootElement);
}

/// Optional materializer capability for producing precise native changes.
///
/// Implementations return both the next immutable snapshot and the
/// [NativeChangeSet] describing which logical native state changed. This keeps
/// the engine independent of concrete widgets while allowing the production
/// path to avoid total-tree work for localized updates.
abstract interface class IncrementalNativeTreeMaterializer
    implements NativeTreeMaterializer {
  NativeMaterializationResult materialiseIncremental({
    required Element rootElement,
    required NativeTreeSnapshot previous,
  });
}

/// Callback-backed materializer for tests and custom adapters.
class DelegateNativeTreeMaterializer
    implements IncrementalNativeTreeMaterializer, NativeInvalidationSource {
  const DelegateNativeTreeMaterializer(
    this._materialise, {
    this.materialiseIncrementalCallback,
    bool Function()? hasPendingNativeChanges,
  }) : _pendingChangesProbe = hasPendingNativeChanges;

  final NativeTreeSnapshot Function(Element rootElement) _materialise;

  /// Optional precise incremental materialisation callback.
  final NativeMaterializationResult Function(
    Element rootElement,
    NativeTreeSnapshot previous,
  )?
  materialiseIncrementalCallback;

  final bool Function()? _pendingChangesProbe;

  @override
  bool get hasPendingNativeChanges => _pendingChangesProbe?.call() ?? true;

  @override
  NativeTreeSnapshot materialise(Element rootElement) =>
      _materialise(rootElement);

  @override
  NativeMaterializationResult materialiseIncremental({
    required Element rootElement,
    required NativeTreeSnapshot previous,
  }) {
    final incremental = materialiseIncrementalCallback;
    if (incremental != null) {
      return incremental(rootElement, previous);
    }
    final snapshot = materialise(rootElement);
    return NativeMaterializationResult(
      snapshot: snapshot,
      changeSet: NativeChangeSet.full,
      materializedNodeCount: snapshot.nodeCount,
    );
  }
}
