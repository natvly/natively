import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'directionality.dart';
import 'media_query.dart';
import 'multi_child_layout_widget.dart';
import 'native_control.dart';
import 'selectable_text.dart';
import 'text.dart';

/// A Natively extension placing passive metadata beside a native final text line.
///
/// Initially admits plain, untruncated [Text]. The body uses the existing
/// read-only native text-view owner with selection disabled; ordinary Text keeps
/// its existing mapping. Requires native paragraph-metrics capability 1.
/// Rich spans, interactive trailing content and WidgetSpan are not admitted.
class TextWithTrailing extends StatelessWidget {
  const TextWithTrailing({
    super.key,
    required this.text,
    required this.trailing,
    this.gap = 0,
  });

  final Text text;
  final Widget trailing;
  final double gap;

  @override
  Widget build(BuildContext context) {
    if (text.textSpan != null || text.maxLines != null) {
      throw UnsupportedError(
        'TextWithTrailing currently admits plain, untruncated Text only.',
      );
    }
    if (!gap.isFinite || gap < 0) throw ArgumentError.value(gap, 'gap');
    final direction = text.textDirection ?? Directionality.of(context);
    final alignment = switch (text.textAlign) {
      TextAlign.left => 0,
      TextAlign.right => 1,
      TextAlign.center => 2,
      TextAlign.start => direction == TextDirection.rtl ? 1 : 0,
      TextAlign.end => direction == TextDirection.rtl ? 0 : 1,
      null => -1,
    };

    return _TrailingParagraph(
      gap: gap,
      direction: direction,

      children: [
        _ParagraphBody(
          text.data ?? '',
          key: text.key,
          style: text.style,
          textAlign: text.textAlign,
          textDirection: direction,
          semanticsLabel: text.semanticsLabel,
          alignment: alignment,
        ),

        trailing,
      ],
    );
  }
}

class _TrailingParagraph extends MultiChildLayoutWidget {
  const _TrailingParagraph({
    required this.gap,
    required this.direction,
    required super.children,
  });

  final double gap;
  final TextDirection direction;

  @override
  LayoutNode createLayoutNode() =>
      TrailingTextLayoutNode(gap: gap, direction: direction);

  @override
  void updateLayoutNode(
    BuildContext context,
    covariant TrailingTextLayoutNode node,
  ) {
    node
      ..gap = gap
      ..direction = direction;
  }
}

class _ParagraphBody extends SelectableText {
  const _ParagraphBody(
    super.data, {
    super.key,
    super.style,
    super.textAlign,
    required super.textDirection,
    super.semanticsLabel,
    required this.alignment,
  }) : super(enableInteractiveSelection: false);

  final int alignment;

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) {
    final service = root.measurementService;
    final context = root.measurementContext;
    if (service == null || context == null) {
      throw UnsupportedError(
        'TextWithTrailing requires native paragraph measurement.',
      );
    }
    final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
    Size? previous;
    late final NativeParagraphLayoutNode node;
    node = NativeParagraphLayoutNode(
      content: data ?? '',
      measurementService: service,
      context: context,
      alignment: alignment,
      direction: textDirection!,
      fontSize: metrics.fontSize,
      fontWeight: metrics.fontWeight,
      fontStyle: metrics.fontStyle,
      fontFamily: metrics.fontFamily,
      textScaleFactor: root.textScaleFactor,
      onLayout: () {
        if (previous == node.size) return;
        previous = node.size;
        root.markNativeGeometryChanged();
      },
    );
    return node;
  }

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    super.updateLayoutNode(node, root);
    if (node is NativeParagraphLayoutNode) {
      node.configure(
        context: root.measurementContext!,
        alignment: alignment,
        direction: textDirection!,
      );
    }
  }

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    if (node is! NativeParagraphLayoutNode) return;

    // Match the inherited scale used by the retained native text view's paint.
    node.textScaleFactor = MediaQuery.maybeTextScaleFactorOf(context) ?? 1.0;
  }
}
