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
export 'src/flex_enums.dart'
    show
        Axis,
        CrossAxisAlignment,
        FlexFit,
        FlexOverflowEdge,
        MainAxisAlignment,
        MainAxisSize,
        TextDirection,
        VerticalDirection;
export 'src/flex_layout_node.dart' show FlexLayoutNode, FlexOverflowDiagnostic;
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
export 'src/multi_child_layout_node.dart' show MultiChildLayoutNode;
export 'src/padding_layout_node.dart' show PaddingLayoutNode;
export 'src/parent_data.dart'
    show BoxParentData, FlexParentData, ParentData, StackParentData;
export 'src/single_child_layout_node.dart' show SingleChildLayoutNode;
export 'src/sized_box_layout_node.dart' show SizedBoxLayoutNode;
export 'src/stack_enums.dart' show StackFit;
export 'src/stack_layout_node.dart' show StackLayoutNode;
