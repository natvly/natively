import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'text_style.dart';

/// A run of read-only text that supports native platform selection.
///
/// In Natively, [SelectableText] renders using real native controls
/// ([UITextView] on iOS, [TextView] with `setTextIsSelectable(true)` on Android)
/// with exact native font shaping, selection handles, contextual menus, and
/// intrinsic measurement.
///
/// Ordinary [Text] remains non-selectable.
class SelectableText extends NativeControl {
  /// Creates a selectable text widget.
  const SelectableText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.textDirection,
  });

  /// The text to display.
  final String data;

  /// The style to use for this text.
  final TextStyle? style;

  /// How the text should be aligned horizontally.
  final TextAlign? textAlign;

  /// The directionality of the text.
  ///
  /// If null, defaults to ambient [Directionality].
  final TextDirection? textDirection;

  @override
  NativeViewType get viewType => const NativeViewType('UITextView');

  @override
  Map<String, NativeValue> get properties =>
      _propertiesForScaleAndDirection(1.0, TextDirection.ltr);

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final scale = context == null
        ? 1.0
        : MediaQuery.maybeTextScaleFactorOf(context) ?? 1.0;
    final effectiveDirection =
        textDirection ??
        (context != null ? Directionality.maybeOf(context) : null) ??
        TextDirection.ltr;
    return _propertiesForScaleAndDirection(scale, effectiveDirection);
  }

  Map<String, NativeValue> _propertiesForScaleAndDirection(
    double textScaleFactor,
    TextDirection effectiveDirection,
  ) {
    final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
    final map = <String, NativeValue>{
      'text': NativeStringValue(data),
      'fontSize': NativeDoubleValue(metrics.fontSize * textScaleFactor),
      'fontWeight': NativeIntValue(metrics.fontWeight.value),
      'fontStyle': NativeIntValue(metrics.fontStyle.index),
      'textDirection': NativeIntValue(
        effectiveDirection == TextDirection.rtl ? 0 : 1,
      ),
    };
    if (metrics.fontFamily != null) {
      map['fontFamily'] = NativeStringValue(metrics.fontFamily!);
    }
    final color = style?.color;
    if (color != null) {
      map['textColor'] = NativeColorValue(color.value);
    }
    if (textAlign != null) {
      final resolved = _resolveTextAlign(textAlign!, effectiveDirection);
      map['textAlign'] = NativeIntValue(resolved);
    }
    return map;
  }

  static int _resolveTextAlign(TextAlign align, TextDirection direction) {
    switch (align) {
      case TextAlign.left:
        return 0;
      case TextAlign.right:
        return 1;
      case TextAlign.center:
        return 2;
      case TextAlign.start:
        return direction == TextDirection.rtl ? 1 : 0;
      case TextAlign.end:
        return direction == TextDirection.rtl ? 0 : 1;
    }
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
