import 'package:natively_foundation/natively_foundation.dart';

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
    this.color,
    this.fontSize,
    this.fontWeight,
    this.fontStyle,
    this.fontFamily,
  });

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

  /// Whether this style shares identical measurement metrics with [other].
  ///
  /// Compares only measurement-affecting properties ([fontSize], [fontWeight],
  /// [fontStyle], [fontFamily]), ignoring render-only properties like [color].
  bool hasSameMetrics(TextStyle? other) {
    if (identical(this, other)) return true;
    if (other == null) {
      return fontSize == null &&
          fontWeight == null &&
          fontStyle == null &&
          fontFamily == null;
    }
    return fontSize == other.fontSize &&
        fontWeight == other.fontWeight &&
        fontStyle == other.fontStyle &&
        fontFamily == other.fontFamily;
  }

  /// Creates a copy of this text style with the given fields replaced.
  TextStyle copyWith({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    FontStyle? fontStyle,
    String? fontFamily,
  }) {
    return TextStyle(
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
        other.color == color &&
        other.fontSize == fontSize &&
        other.fontWeight == fontWeight &&
        other.fontStyle == fontStyle &&
        other.fontFamily == fontFamily;
  }

  @override
  int get hashCode =>
      Object.hash(color, fontSize, fontWeight, fontStyle, fontFamily);

  @override
  String toString() =>
      'TextStyle(color: $color, fontSize: $fontSize, fontWeight: $fontWeight, fontStyle: $fontStyle, fontFamily: $fontFamily)';
}
