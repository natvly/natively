/// Natively Layout library.
///
/// Architecturally owns BoxConstraints, layout tree nodes, layout invalidation,
/// and pure structural layout algorithms.
///
/// See `docs/MODULE_BOUNDARIES.md`, `docs/LAYOUT.md`, and `ARCHITECTURE.md`.
library;

export 'package:natively_geometry/natively_geometry.dart'
    show
        Alignment,
        AlignmentDirectional,
        AlignmentGeometry,
        BorderRadius,
        EdgeInsets,
        EdgeInsetsDirectional,
        EdgeInsetsGeometry,
        Matrix4,
        Offset,
        Radius,
        Rect,
        Size;

export 'src/align_layout_node.dart' show AlignLayoutNode, CenterLayoutNode;
export 'src/animated_size_layout_node.dart'
    show AnimatedSizeLayoutNode, AnimatedSizeRunChange;
export 'src/aspect_ratio_layout_node.dart' show AspectRatioLayoutNode;
export 'src/box_constraints.dart' show BoxConstraints;
export 'src/constrained_box_layout_node.dart' show ConstrainedBoxLayoutNode;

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
export 'src/fractionally_sized_box_layout_node.dart'
    show FractionallySizedBoxLayoutNode;
export 'src/grid_layout_geometry.dart' show GridTileGeometry;
export 'src/image_layout_node.dart' show ImageLayoutNode;
export 'src/intrinsic_measurement.dart'
    show
        FakeIntrinsicMeasurementService,
        IntrinsicLeafLayoutNode,
        IntrinsicMeasurementService,
        MeasurementKey,
        StaticAppBarMeasurementRequest,
        AppBarSubtreeSize,
        SystemSymbolMeasurementRequest,
        ProgressIndicatorMeasurementRequest,
        LinearProgressMeasurementRequest,
        SegmentedButtonMeasurementRequest,
        SliderMeasurementRequest,
        SwitchMeasurementRequest,
        ListTileMeasurementRequest,
        ConfiguredButtonMeasurementContext,
        ConfiguredButtonMeasurementRequest,
        MeasurementRequest,
        MeasurementResult,
        NativeParagraphMetrics,
        ParagraphMeasurementRequest,
        TextMetricsIdentity,
        TextRunMetrics;
export 'src/isolated_box_layout.dart'
    show IsolatedResolvedLeaf, layoutIsolatedBoxChildren;
export 'src/layout_node.dart' show LayoutNode;
export 'src/layout_owner.dart' show LayoutOwner;
export 'src/lazy_scroll_layout_node.dart' show LazyScrollLayoutNode;
export 'src/limited_box_layout_node.dart' show LimitedBoxLayoutNode;
export 'src/measurement_cache.dart'
    show CachedIntrinsicMeasurementService, MeasurementCache;
export 'src/multi_child_layout_node.dart' show MultiChildLayoutNode;
export 'src/native_paragraph_layout_node.dart' show NativeParagraphLayoutNode;
export 'src/padding_layout_node.dart' show PaddingLayoutNode;
export 'src/parent_data.dart'
    show BoxParentData, FlexParentData, ParentData, StackParentData;
export 'src/proxy_layout_node.dart' show ProxyLayoutNode;
export 'src/scroll_layout_node.dart' show SingleChildScrollLayoutNode;
export 'src/single_child_layout_node.dart' show SingleChildLayoutNode;

export 'src/sized_box_layout_node.dart' show SizedBoxLayoutNode;
export 'src/wrap_layout_node.dart'
    show WrapAlignment, WrapCrossAlignment, WrapLayoutNode;
export 'src/stack_enums.dart' show StackFit;
export 'src/stack_layout_node.dart' show StackLayoutNode;
