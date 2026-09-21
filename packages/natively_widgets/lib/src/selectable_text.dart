import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'attributed_text.dart';
import 'directionality.dart';
import 'inline_span.dart';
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
    this.enableInteractiveSelection = true,
    this.onTap,
    this.semanticsLabel,
  }) : textSpan = null;

  /// Creates a selectable text widget with a [TextSpan].
  const SelectableText.rich(
    TextSpan this.textSpan, {
    super.key,
    this.style,
    this.textAlign,
    this.textDirection,
    this.enableInteractiveSelection = true,
    this.onTap,
    this.semanticsLabel,
  }) : data = null;

  /// The text to display.
  final String? data;

  /// The span to display if this is a rich selectable text widget.
  final TextSpan? textSpan;

  /// The style to use for this text.
  final TextStyle? style;

  /// How the text should be aligned horizontally.
  final TextAlign? textAlign;

  /// The directionality of the text.
  ///
  /// If null, defaults to ambient [Directionality].
  final TextDirection? textDirection;

  /// Whether the platform should expose its native text-selection interaction.
  ///
  /// This maps directly to `UITextView.isSelectable` on iOS and
  /// `TextView.setTextIsSelectable` on Android.
  final bool enableInteractiveSelection;

  /// Called when the native selectable text control is tapped.
  final void Function()? onTap;

  /// Alternative accessibility label announced by the native platform.
  final String? semanticsLabel;

  /// Whether interactive selection is enabled for this widget.
  bool get selectionEnabled => enableInteractiveSelection;

  @override
  NativeViewType get viewType => const NativeViewType('UITextView');

  @override
  Map<String, Function> get callbacks =>
      onTap == null ? const {} : <String, Function>{'onTap': onTap!};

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
    final map = <String, NativeValue>{
      'textDirection': NativeIntValue(
        effectiveDirection == TextDirection.rtl ? 0 : 1,
      ),
      'interactiveSelectionEnabled': NativeBoolValue(
        enableInteractiveSelection,
      ),
    };
    if (semanticsLabel != null) {
      map['semanticsLabel'] = NativeStringValue(semanticsLabel!);
    }

    if (textSpan != null) {
      final flattened = FlattenedText.fromSpan(textSpan!, defaultStyle: style);
      map['text'] = NativeValue.attributedText(
        flattened.toNativeAttributedText(textScaleFactor),
      );
    } else {
      final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
      map['text'] = NativeStringValue(data ?? '');
      map['fontSize'] = NativeDoubleValue(metrics.fontSize * textScaleFactor);
      map['fontWeight'] = NativeIntValue(metrics.fontWeight.value);
      map['fontStyle'] = NativeIntValue(metrics.fontStyle.index);
      if (metrics.fontFamily != null) {
        map['fontFamily'] = NativeStringValue(metrics.fontFamily!);
      }
      final color = style?.color;
      if (color != null) {
        map['textColor'] = NativeColorValue(color.value);
      }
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
    Size? lastSize;
    late final IntrinsicLeafLayoutNode node;

    if (textSpan != null) {
      final flattened = FlattenedText.fromSpan(textSpan!, defaultStyle: style);
      final metricRuns = flattened.toMetricRuns(root.textScaleFactor);
      final rootMetrics = style?.metricsIdentity ?? const TextMetricsIdentity();
      node = IntrinsicLeafLayoutNode(
        content: flattened.plainText,
        measurementService: service,
        fontSize: rootMetrics.fontSize,
        fontWeight: rootMetrics.fontWeight,
        fontStyle: rootMetrics.fontStyle,
        fontFamily: rootMetrics.fontFamily,
        textScaleFactor: root.textScaleFactor,
        runs: metricRuns,
        onLayout: () {
          if (lastSize != node.size) {
            lastSize = node.size;
            root.markNativeGeometryChanged();
          }
        },
      );
    } else {
      final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
      node = IntrinsicLeafLayoutNode(
        content: data ?? '',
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
    }
    return node;
  }

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    if (node is IntrinsicLeafLayoutNode) {
      final service = root.measurementService;
      if (service != null && !identical(node.measurementService, service)) {
        node.measurementService = service;
      }
      if (textSpan != null) {
        final flattened = FlattenedText.fromSpan(
          textSpan!,
          defaultStyle: style,
        );
        final metricRuns = flattened.toMetricRuns(root.textScaleFactor);
        final rootMetrics =
            style?.metricsIdentity ?? const TextMetricsIdentity();

        final runsChanged = !_listEquals(node.runs, metricRuns);
        final contentChanged = node.content != flattened.plainText;
        final metricsChanged = node.textMetricsIdentity != rootMetrics;

        if (contentChanged || metricsChanged || runsChanged) {
          node.content = flattened.plainText;
          node.textMetricsIdentity = rootMetrics;
          node.runs = metricRuns;
        }
      } else {
        final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
        final content = data ?? '';
        final metricsChanged =
            node.content != content ||
            node.textMetricsIdentity != metrics ||
            node.runs.isNotEmpty;

        if (metricsChanged) {
          node.content = content;
          node.textMetricsIdentity = metrics;
          node.runs = const [];
        }
      }
    }
  }

  static bool _listEquals<T>(List<T> a, List<T> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
