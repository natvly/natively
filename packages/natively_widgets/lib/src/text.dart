import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'media_query.dart';
import 'native_control.dart';
import 'text_style.dart';

/// Displays a string of text with single or multiple lines.
///
/// In Natively, [Text] renders using real native controls ([UILabel] on iOS,
/// [TextView] on Android) with exact native font shaping and intrinsic measurement.
class Text extends NativeControl {
  /// Creates a text widget.
  const Text(this.data, {super.key, this.style});

  /// The text to display.
  final String data;

  /// The style to use for this text.
  final TextStyle? style;

  @override
  NativeViewType get viewType => const NativeViewType('UILabel');

  @override
  Map<String, NativeValue> get properties => _propertiesForScale(1.0);

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final scale = context == null
        ? 1.0
        : MediaQuery.maybeTextScaleFactorOf(context) ?? 1.0;
    return _propertiesForScale(scale);
  }

  Map<String, NativeValue> _propertiesForScale(double textScaleFactor) {
    final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
    final map = <String, NativeValue>{
      'text': NativeStringValue(data),
      // Keep the live native control's effective font geometry identical to
      // the font size used by intrinsic measurement.
      'fontSize': NativeDoubleValue(metrics.fontSize * textScaleFactor),
      'fontWeight': NativeIntValue(metrics.fontWeight.value),
      'fontStyle': NativeIntValue(metrics.fontStyle.index),
    };
    if (metrics.fontFamily != null) {
      map['fontFamily'] = NativeStringValue(metrics.fontFamily!);
    }
    final color = style?.color;
    if (color != null) {
      map['textColor'] = NativeColorValue(color.value);
    }
    return map;
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) {
    final service = root.measurementService;
    if (service == null) {
      return NativeLeafLayoutNode(() => root.markNativeGeometryChanged());
    }
    final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
    Size? lastSize;
    late final IntrinsicLeafLayoutNode node;
    node = IntrinsicLeafLayoutNode(
      content: data,
      measurementService: service,
      fontSize: metrics.fontSize,
      fontWeight: metrics.fontWeight,
      fontStyle: metrics.fontStyle,
      fontFamily: metrics.fontFamily,
      textScaleFactor: root.textScaleFactor,
      onLayout: () {
        // A metric change still measures, but tight constraints can leave the
        // native frame unchanged. Invalidate geometry only after resolving it.
        if (lastSize != node.size) {
          lastSize = node.size;
          root.markNativeGeometryChanged();
        }
      },
    );
    return node;
  }

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    if (node is IntrinsicLeafLayoutNode) {
      final service = root.measurementService;
      if (service != null && !identical(node.measurementService, service)) {
        node.measurementService = service;
      }
      final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
      final metricsChanged =
          node.content != data || node.textMetricsIdentity != metrics;

      if (metricsChanged) {
        node.content = data;
        node.textMetricsIdentity = metrics;
      }
    }
  }
}
