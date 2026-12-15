import 'package:natively_foundation/natively_foundation.dart'
    show ColorDescription;
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'inline_span.dart';
import 'text_scaler.dart';
import 'text_style.dart';

/// An intermediate resolved run of text with an effective [TextStyle].
class TextRun {
  /// Creates a text run.
  const TextRun({required this.start, required this.end, required this.style});

  /// The UTF-16 start offset (inclusive).
  final int start;

  /// The UTF-16 end offset (exclusive).
  final int end;

  /// The effective resolved text style for this run.
  final TextStyle style;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is TextRun &&
          other.start == start &&
          other.end == end &&
          other.style == style);

  @override
  int get hashCode => Object.hash(start, end, style);

  @override
  String toString() => 'TextRun(range: $start..$end, style: $style)';
}

/// A flattened, platform-neutral rich-text representation derived from an [InlineSpan] tree.
///
/// Serves as the single shared source of truth for both:
/// 1. Intrinsic native text measurement (via [toMetricRuns])
/// 2. Live native platform view property mutation (via [toNativeAttributedText])
class FlattenedText {
  /// Creates a flattened text model directly.
  const FlattenedText({required this.plainText, required this.runs});

  /// Flattens an [InlineSpan] tree deterministically into plain text and styled runs.
  factory FlattenedText.fromSpan(
    InlineSpan rootSpan, {
    TextStyle? defaultStyle,
  }) {
    final buffer = StringBuffer();
    final rawRuns = <TextRun>[];

    final baseStyle = defaultStyle ?? const TextStyle();

    void visit(InlineSpan span, TextStyle currentStyle) {
      if (span is TextSpan) {
        final effectiveStyle = currentStyle.merge(span.style);
        final text = span.text;
        if (text != null && text.isNotEmpty) {
          final start = buffer.length;
          buffer.write(text);
          final end = buffer.length;
          if (start < end) {
            rawRuns.add(TextRun(start: start, end: end, style: effectiveStyle));
          }
        }
        final children = span.children;
        if (children != null) {
          for (final child in children) {
            visit(child, effectiveStyle);
          }
        }
      } else {
        throw UnsupportedError(
          'Unsupported InlineSpan type: ${span.runtimeType}. '
          'Only TextSpan is supported in Natively Phase 12.',
        );
      }
    }

    visit(rootSpan, baseStyle);

    // Coalesce adjacent runs with equal styles
    final coalescedRuns = <TextRun>[];
    for (final run in rawRuns) {
      if (coalescedRuns.isNotEmpty &&
          coalescedRuns.last.end == run.start &&
          coalescedRuns.last.style == run.style) {
        final prev = coalescedRuns.removeLast();
        coalescedRuns.add(
          TextRun(start: prev.start, end: run.end, style: prev.style),
        );
      } else {
        coalescedRuns.add(run);
      }
    }

    return FlattenedText(
      plainText: buffer.toString(),
      runs: List.unmodifiable(coalescedRuns),
    );
  }

  /// The concatenated plain text string.
  final String plainText;

  /// The non-overlapping, contiguous styled runs over [plainText].
  final List<TextRun> runs;

  /// Resolves each effective run size once for matching measurement and paint.
  FlattenedText scaled(TextScaler scaler) {
    return FlattenedText(
      plainText: plainText,
      runs: [
        for (final run in runs)
          TextRun(
            start: run.start,
            end: run.end,
            style: run.style.copyWith(
              fontSize: validatedScaledFontSize(
                scaler,
                run.style.metricsIdentity.fontSize,
              ),
            ),
          ),
      ],
    );
  }

  /// Converts this model to measurement-affecting [TextRunMetrics].
  List<TextRunMetrics> toMetricRuns([
    double textScaleFactor = 1.0,
    bool nativeButtonTypography = false,
  ]) {
    final metricRuns = <TextRunMetrics>[];
    for (final run in runs) {
      final metrics = run.style.metricsIdentity;
      final current = TextRunMetrics(
        start: run.start,
        end: run.end,
        fontSize:
            (nativeButtonTypography
                ? run.style.fontSize ?? 0
                : metrics.fontSize) *
            textScaleFactor,
        fontWeight: nativeButtonTypography
            ? run.style.fontWeight
            : metrics.fontWeight,
        fontStyle: nativeButtonTypography
            ? run.style.fontStyle
            : metrics.fontStyle,
        fontFamily: metrics.fontFamily,
      );

      // Render-only differences such as colour may split [runs], but they must
      // never split measurement identity. Coalesce adjacent ranges again using
      // metric properties only so colour-only changes cannot dirty layout.
      if (metricRuns.isNotEmpty &&
          metricRuns.last.end == current.start &&
          _hasSameMetrics(metricRuns.last, current)) {
        final previous = metricRuns.removeLast();
        metricRuns.add(
          TextRunMetrics(
            start: previous.start,
            end: current.end,
            fontSize: previous.fontSize,
            fontWeight: previous.fontWeight,
            fontStyle: previous.fontStyle,
            fontFamily: previous.fontFamily,
          ),
        );
      } else {
        metricRuns.add(current);
      }
    }
    return List.unmodifiable(metricRuns);
  }

  static bool _hasSameMetrics(TextRunMetrics a, TextRunMetrics b) =>
      a.fontSize == b.fontSize &&
      a.fontWeight == b.fontWeight &&
      a.fontStyle == b.fontStyle &&
      a.fontFamily == b.fontFamily;

  /// Converts this model to a [NativeAttributedText] for native view property mutations.
  NativeAttributedText toNativeAttributedText([
    double textScaleFactor = 1.0,
    bool nativeButtonTypography = false,
  ]) {
    final nativeRuns = runs
        .map((run) {
          final metrics = run.style.metricsIdentity;
          return NativeTextRun(
            start: run.start,
            end: run.end,
            fontSize:
                (nativeButtonTypography
                    ? run.style.fontSize ?? 0
                    : metrics.fontSize) *
                textScaleFactor,
            fontWeight: nativeButtonTypography
                ? run.style.fontWeight?.value ?? 0
                : metrics.fontWeight.value,
            fontStyle: nativeButtonTypography
                ? run.style.fontStyle?.index ?? 255
                : metrics.fontStyle.index,
            fontFamily: metrics.fontFamily,
            color: run.style.color?.isLegacyColor == true
                ? run.style.color!.toARGB32()
                : null,
            colorValue: run.style.color?.isLegacyColor == false
                ? run.style.color
                : null,
          );
        })
        .toList(growable: false);

    return NativeAttributedText(text: plainText, runs: nativeRuns);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! FlattenedText ||
        other.plainText != plainText ||
        other.runs.length != runs.length) {
      return false;
    }
    for (var i = 0; i < runs.length; i++) {
      if (runs[i] != other.runs[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(plainText, Object.hashAll(runs));

  @override
  String toString() => 'FlattenedText(plainText: $plainText, runs: $runs)';
}
