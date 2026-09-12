/// Natively Engine library.
///
/// Owns the reconciliation pipeline, layout coordination, production dirty scheduling,
/// native-state diffing, and mutation generation.
///
/// See `docs/MODULE_BOUNDARIES.md` and `ARCHITECTURE.md`.
library;

export 'src/diff.dart' show NativeDiffer;
export 'src/dirty_queue.dart' show ProductionDirtyQueue;
export 'src/engine.dart' show EngineState, MutationConsumer, NativelyEngine;
export 'src/materializer.dart'
    show
        DelegateNativeTreeMaterializer,
        IncrementalNativeTreeMaterializer,
        NativeInvalidationSource,
        NativeMaterializationResult,
        NativeTreeMaterializer;
export 'src/metrics.dart' show EngineMetrics;
