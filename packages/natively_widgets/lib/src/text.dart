import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'attributed_text.dart';
import 'inline_span.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'text_style.dart';

/// Displays a string of text with single or multiple lines.
///
/// In Natively, [Text] renders using real native controls ([UILabel] on iOS,
/// [TextView] on Android) with exact native font shaping and intrinsic measurement.
class Text extends NativeControl {
  /// Creates a text widget.
  const Text(this.data, {super.key, this.style}) : textSpan = null;

  /// Creates a text widget with an [InlineSpan].
  const Text.rich(InlineSpan this.textSpan, {super.key, this.style})
    : data = null;

  /// The text to display.
  final String? data;

  /// The span to display if this is a rich text widget.
  final InlineSpan? textSpan;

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
    if (textSpan != null) {
      final flattened = FlattenedText.fromSpan(textSpan!, defaultStyle: style);
      return {
        'text': NativeValue.attributedText(
          flattened.toNativeAttributedText(textScaleFactor),
        ),
      };
    }

    final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
    final map = <String, NativeValue>{
      'text': NativeStringValue(data ?? ''),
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
          // A metric change still measures, but tight constraints can leave the
          // native frame unchanged. Invalidate geometry only after resolving it.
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
