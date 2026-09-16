/// Canonical Natively application framework.
///
/// Provides the public declarative widget catalogue, core framework primitives,
/// layout and geometry value types, and canonical application bootstrap.
library;

export 'package:natively_foundation/natively_foundation.dart'
    show Color, Colors, FontStyle, FontWeight, Key, LocalKey, ValueKey;
export 'package:natively_framework/natively_framework.dart'
    show BuildContext, Element, State, StatefulWidget, StatelessWidget, Widget;
export 'package:natively_geometry/natively_geometry.dart'
    show Alignment, EdgeInsets, Offset, Rect, Size;
export 'package:natively_layout/natively_layout.dart'
    show
        Axis,
        CachedIntrinsicMeasurementService,
        CrossAxisAlignment,
        FlexFit,
        IntrinsicMeasurementService,
        MainAxisAlignment,
        MainAxisSize,
        MeasurementCache,
        MeasurementRequest,
        MeasurementResult,
        StackFit,
        StackParentData,
        TextDirection,
        VerticalDirection;
export 'package:natively_widgets/natively_widgets.dart'
    show
        Align,
        Button,
        Center,
        Column,
        Expanded,
        Flex,
        Flexible,
        Padding,
        Positioned,
        Row,
        SizedBox,
        Stack,
        Text,
        TextStyle;

export 'src/bootstrap.dart' show runApp;
export 'src/ffi_measurement_service.dart' show FfiMeasurementService;
