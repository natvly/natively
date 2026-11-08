import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';

import 'text_overflow.dart';

/// An immutable description of the style to use when painting or measuring text.
///
/// Under Natively's performance and reconciliation architecture:
/// - Properties are explicitly categorized into **measurement-affecting** and **render-only**.
/// - Measurement-affecting properties invalidate the measurement cache and trigger relayout.
/// - Render-only properties (such as [color]) do NOT invalidate measurement or trigger
///   structural relayout; they emit only the necessary native property mutation to the host view.
class TextStyle {
  /// Creates a text style.
  const TextStyle({
    this.inherit = true,
    this.overflow,
    this.color,
    this.fontSize,
    this.fontWeight,
    this.fontStyle,
    this.fontFamily,
  });

  /// Whether a root Text style merges its inherited DefaultTextStyle.
  /// False also prevents merge from adding fields from a preceding style.
  final bool inherit;

  /// Paragraph overflow preference, below Text.overflow and above the scope.
  /// Only clip is currently admitted; clearing restores inherited/default clip.
  final TextOverflow? overflow;

  // --- Render-only properties ---

  /// The color to use when painting the text.
  ///
  /// This is a **render-only** property. Changing this property alone does not
  /// alter text geometry, invalidate the measurement cache, or cause structural relayout.
  final Color? color;

  // --- Measurement-affecting properties ---

  /// The size of glyphs (in logical points) to use when painting the text.
  ///
  /// This is a **measurement-affecting** property.
  final double? fontSize;

  /// The typeface thickness to use when painting the text.
  ///
  /// This is a **measurement-affecting** property.
  final FontWeight? fontWeight;

  /// The typeface variant (normal or italic) to use when painting the text.
  ///
  /// This is a **measurement-affecting** property.
  final FontStyle? fontStyle;

  /// The name of the font family to use when painting the text.
  ///
  /// This is a **measurement-affecting** property.
  final String? fontFamily;

  /// Canonical effective measurement identity, including Natively defaults.
  TextMetricsIdentity get metricsIdentity => TextMetricsIdentity(
    fontFamily: fontFamily,
    fontSize: fontSize ?? 14.0,
    fontWeight: fontWeight ?? FontWeight.normal,
    fontStyle: fontStyle ?? FontStyle.normal,
  );

  /// Whether this style shares identical measurement metrics with [other].
  ///
  /// Compares only measurement-affecting properties ([fontSize], [fontWeight],
  /// [fontStyle], [fontFamily]), ignoring render-only properties like [color].
  bool hasSameMetrics(TextStyle? other) {
    if (identical(this, other)) return true;
    return metricsIdentity ==
        (other?.metricsIdentity ?? const TextMetricsIdentity());
  }

  /// Returns a new text style that is a combination of this style and the given [other] style.
  ///
  /// If [other] is null, returns this style. Any non-null property in [other]
  /// overrides the corresponding property in this style; otherwise this style's
  /// property is preserved.
  TextStyle merge(TextStyle? other) {
    if (other == null) return this;
    if (!other.inherit) return other;
    return TextStyle(
      inherit: inherit,
      overflow: other.overflow ?? overflow,
      color: other.color ?? color,
      fontSize: other.fontSize ?? fontSize,
      fontWeight: other.fontWeight ?? fontWeight,
      fontStyle: other.fontStyle ?? fontStyle,
      fontFamily: other.fontFamily ?? fontFamily,
    );
  }

  /// Creates a copy of this text style with the given fields replaced.
  TextStyle copyWith({
    bool? inherit,
    TextOverflow? overflow,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    String? fontFamily,
  }) {
    return TextStyle(
      inherit: inherit ?? this.inherit,
      overflow: overflow ?? this.overflow,
      color: color ?? this.color,
      fontSize: fontSize ?? this.fontSize,
      fontWeight: fontWeight ?? this.fontWeight,
      fontStyle: fontStyle ?? this.fontStyle,
      fontFamily: fontFamily ?? this.fontFamily,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TextStyle &&
        other.inherit == inherit &&
        other.overflow == overflow &&
        other.color == color &&
        other.fontSize == fontSize &&
        other.fontWeight == fontWeight &&
        other.fontStyle == fontStyle &&
        other.fontFamily == fontFamily;
  }

  @override
  int get hashCode => Object.hash(
    inherit,
    overflow,
    color,
    fontSize,
    fontWeight,
    fontStyle,
    fontFamily,
  );

  @override
  String toString() =>
      'TextStyle(color: $color, fontSize: $fontSize, fontWeight: $fontWeight, fontStyle: $fontStyle, fontFamily: $fontFamily)';
}
