import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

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
  Map<String, NativeValue> get properties {
    final map = <String, NativeValue>{'text': NativeStringValue(data)};
    final s = style;
    if (s != null) {
      if (s.color != null) {
        map['textColor'] = NativeColorValue(s.color!.value);
      }
      if (s.fontSize != null) {
        map['fontSize'] = NativeDoubleValue(s.fontSize!);
      }
      if (s.fontWeight != null) {
        map['fontWeight'] = NativeIntValue(s.fontWeight!.value);
      }
      if (s.fontStyle != null) {
        map['fontStyle'] = NativeIntValue(s.fontStyle!.index);
      }
      if (s.fontFamily != null) {
        map['fontFamily'] = NativeStringValue(s.fontFamily!);
      }
    }
    return map;
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) {
    final service = root.measurementService;
    if (service == null) {
      return NativeLeafLayoutNode(() => root.markNativeGeometryChanged());
    }
    return IntrinsicLeafLayoutNode(
      content: data,
      measurementService: service,
      fontSize: style?.fontSize ?? 14.0,
      fontWeight: style?.fontWeight,
      fontStyle: style?.fontStyle,
      fontFamily: style?.fontFamily,
      onLayout: () => root.markNativeGeometryChanged(),
    );
  }

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    if (node is IntrinsicLeafLayoutNode) {
      final service = root.measurementService;
      if (service != null && !identical(node.measurementService, service)) {
        node.measurementService = service;
      }
      final metricsChanged =
          node.content != data ||
          node.fontSize != (style?.fontSize ?? 14.0) ||
          node.fontWeight != style?.fontWeight ||
          node.fontStyle != style?.fontStyle ||
          node.fontFamily != style?.fontFamily;

      if (metricsChanged) {
        node.content = data;
        node.fontSize = style?.fontSize ?? 14.0;
        node.fontWeight = style?.fontWeight;
        node.fontStyle = style?.fontStyle;
        node.fontFamily = style?.fontFamily;
        root.markNativeGeometryChanged();
      }
    }
  }
}
