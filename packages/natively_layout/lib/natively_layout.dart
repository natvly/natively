/// Natively Layout library.
///
/// Architecturally owns BoxConstraints, layout tree nodes, layout invalidation,
/// and pure structural layout algorithms.
///
/// See `docs/MODULE_BOUNDARIES.md`, `docs/LAYOUT.md`, and `ARCHITECTURE.md`.
library;

export 'package:natively_geometry/natively_geometry.dart'
    show Alignment, EdgeInsets, Offset, Rect, Size;

export 'src/align_layout_node.dart' show AlignLayoutNode, CenterLayoutNode;
export 'src/box_constraints.dart' show BoxConstraints;
export 'src/intrinsic_measurement.dart'
    show
        FakeIntrinsicMeasurementService,
        IntrinsicLeafLayoutNode,
        IntrinsicMeasurementService,
        MeasurementRequest,
        MeasurementResult,
        TextMetricsIdentity;
export 'src/layout_node.dart' show LayoutNode;
export 'src/layout_owner.dart' show LayoutOwner;
export 'src/measurement_cache.dart'
    show CachedIntrinsicMeasurementService, MeasurementCache;
export 'src/padding_layout_node.dart' show PaddingLayoutNode;
export 'src/parent_data.dart' show BoxParentData, ParentData;
export 'src/single_child_layout_node.dart' show SingleChildLayoutNode;
export 'src/sized_box_layout_node.dart' show SizedBoxLayoutNode;
