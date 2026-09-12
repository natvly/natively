// Performance metrics telemetry for Natively engine.
//
// Conforms to docs/PERFORMANCE_ARCHITECTURE.md and ARCHITECTURE.md.

/// Optional performance telemetry collector for tracking framework passes.
///
/// Used by test suites and benchmarks to verify algorithmic performance
/// invariants without imposing runtime overhead when disabled.
class EngineMetrics {
  /// Total number of framework elements rebuilt during the flush.
  int elementsRebuilt = 0;

  /// Total number of layout nodes that performed layout.
  int layoutNodesLaidOut = 0;

  /// Total number of native nodes materialised into desired state.
  int nativeNodesMaterialised = 0;

  /// Total number of native nodes inspected during diffing.
  int nativeNodesInspectedByDiff = 0;

  /// Total number of mutations produced in the resulting batch.
  int mutationsProduced = 0;

  /// Resets all counters to zero.
  void reset() {
    elementsRebuilt = 0;
    layoutNodesLaidOut = 0;
    nativeNodesMaterialised = 0;
    nativeNodesInspectedByDiff = 0;
    mutationsProduced = 0;
  }

  @override
  String toString() =>
      'EngineMetrics(rebuilt: $elementsRebuilt, laidOut: $layoutNodesLaidOut, '
      'materialised: $nativeNodesMaterialised, inspected: $nativeNodesInspectedByDiff, '
      'mutations: $mutationsProduced)';
}
