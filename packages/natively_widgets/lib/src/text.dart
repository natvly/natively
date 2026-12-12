import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'inline_span.dart';
import 'native_control.dart';
import 'resolved_text.dart';
import 'section_row_scope.dart';
import 'text_overflow.dart';
import 'text_scaler.dart';
import 'text_style.dart';

/// Native nonselectable paragraph with a bounded allocation and retained passive
/// UILabel on iOS or TextView on Android for glyph paint.
///
/// Native paragraph APIs own shaping, explicit newlines and wrapping on every
/// supported runtime (iOS16+, Android24+). Text and Text.rich use the same owner
/// from initial mount and retain it across compatible updates. Native metrics
/// intentionally differ from Flutter glyph metrics. Button/plain-title
/// projections keep their established native single-line owners and restrictions.
class Text extends NativeControl {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.textDirection,
    this.semanticsLabel,
    this.maxLines,
    this.softWrap,
    this.overflow,
    this.textScaleFactor,
    this.textScaler,
  }) : textSpan = null;

  const Text.rich(
    InlineSpan this.textSpan, {
    super.key,
    this.style,
    this.textAlign,
    this.textDirection,
    this.semanticsLabel,
    this.maxLines,
    this.softWrap,
    this.overflow,
    this.textScaleFactor,
    this.textScaler,
  }) : data = null;

  /// Plain paragraph text, or null for Text.rich. Empty text remains a valid paragraph.
  final String? data;

  /// Rich text source for Text.rich, or null for the plain constructor.
  /// Inline styles use the admitted native text subset; arbitrary inline widgets
  /// and Flutter painting/gesture recognizers are not implied.
  final InlineSpan? textSpan;

  /// Merges DefaultTextStyle unless inherit:false; clearing inherits again.
  /// Missing scopes use size14/weight400/system/native foreground on both hosts.
  final TextStyle? style;

  /// Explicit alignment overrides DefaultTextStyle, then native natural alignment.
  /// Start/end resolve against the effective direction for measurement and paint.
  final TextAlign? textAlign;

  /// Explicit direction overrides Directionality, then the Natively LTR default.
  /// Clearing restores that resolution without replacing the native paragraph.
  final TextDirection? textDirection;

  /// Full native accessibility label; clearing exposes the full underlying text,
  /// including content outside the visible line cap. Text remains nonselectable.
  final String? semanticsLabel;

  /// Positive signed-32-bit native line cap; null inherits DefaultTextStyle,
  /// then unlimited. Clearing restores inheritance. The resolved overflow mode
  /// controls paint beyond the line/allocation bounds; full text stays accessible.
  final int? maxLines;

  /// Explicit wrapping overrides DefaultTextStyle, then true. False preserves
  /// explicit newlines while measuring an unwrapped paragraph. Parent constraints
  /// still bound allocation; clearing restores inherited wrapping on both hosts.
  final bool? softWrap;

  /// Explicit value overrides style.overflow, then DefaultTextStyle, then clip.
  /// Native truncation/masking/overflow paint remain bounded by ancestor clips.
  final TextOverflow? overflow;

  /// Explicit linear scale, exclusive with textScaler, overriding ambient scale.
  @Deprecated('Use textScaler for per-font nonlinear text scaling.')
  final double? textScaleFactor;

  /// Explicit per-font strategy; otherwise deprecated scalar, then MediaQuery's
  /// linear scale. Clearing restores ambient scale. Both hosts receive the same
  /// resolved sizes, including rich runs. Negative/nonfinite results reject;
  /// zero has empty glyph paint/metrics, never a fallback font size.
  final TextScaler? textScaler;

  @override
  NativeViewType get viewType => const NativeViewType('NativeParagraph');

  @override
  Map<String, NativeValue> get properties => _properties(null);

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) =>
      _properties(context);

  Map<String, NativeValue> _properties(BuildContext? context) {
    final resolved = ResolvedText(this, context);
    final metrics = resolved.metrics;
    final sectionHeading =
        context is NativeControlElement &&
        context.root.supportsSectionHeading &&
        data != null &&
        SectionRowScope.maybeOf(context)?.heading == true;

    return {
      'textDirection': NativeIntValue(
        resolved.direction == TextDirection.rtl ? 0 : 1,
      ),
      if (resolved.nativeAlignment >= 0)
        'textAlign': NativeIntValue(resolved.nativeAlignment),
      'textSoftWrap': NativeBoolValue(resolved.softWrap),
      if (sectionHeading) 'sectionHeading': const NativeValue.bool(true),
      'textOverflow': NativeIntValue(resolved.overflow.index),
      if (resolved.maxLines != null)
        'maxLines': NativeIntValue(resolved.maxLines!),
      if (semanticsLabel != null)
        'semanticsLabel': NativeStringValue(semanticsLabel!),
      'fontSize': NativeDoubleValue(metrics.fontSize),
      'fontWeight': NativeIntValue(metrics.fontWeight.value),
      'fontStyle': NativeIntValue(metrics.fontStyle.index),
      if (metrics.fontFamily != null)
        'fontFamily': NativeStringValue(metrics.fontFamily!),
      if (resolved.style.color != null)
        'textColor': NativeColorValue(resolved.style.color!.value),
      'text': resolved.rich == null
          ? NativeStringValue(resolved.content)
          : NativeValue.attributedText(resolved.rich!.toNativeAttributedText()),
    };
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) {
    ResolvedText(this, null);
    final service = root.measurementService;
    if (service == null) {
      return NativeLeafLayoutNode(root.markNativeGeometryChanged);
    }
    Size? previous;
    late final NativeParagraphLayoutNode node;
    node = NativeParagraphLayoutNode(
      content: data ?? '',
      measurementService: service,
      context: root.measurementContext,
      alignment: -1,
      direction: TextDirection.ltr,
      paragraphSoftWrap: softWrap ?? true,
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
    // Resolution needs the nearest inherited scope, supplied immediately below
    // by updateLayoutContext for mounting and compatible/inherited updates.
    if (node is NativeParagraphLayoutNode && root.measurementService != null) {
      node.measurementService = root.measurementService!;
    }
  }

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    if (node is! NativeParagraphLayoutNode) return;
    final resolved = ResolvedText(this, context);

    node
      ..content = resolved.content
      ..textMetricsIdentity = resolved.metrics
      ..textScaleFactor = 1
      ..runs = resolved.rich?.toMetricRuns() ?? const []
      ..maxLines = resolved.maxLines;
    node.configure(
      context: root.measurementContext,
      alignment: resolved.nativeAlignment,
      direction: resolved.direction,
      paragraphSoftWrap: resolved.softWrap,
      paragraphOverflow: resolved.overflow.index,
    );
  }
}
