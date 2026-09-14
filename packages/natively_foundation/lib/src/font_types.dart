// Foundational typography types for Natively.
//
// Conforms to Flutter-compatible FontWeight and FontStyle models.

/// The thickness of the glyphs used to draw the text.
class FontWeight {
  const FontWeight._(this.index, this.value);

  /// The linear index of the weight.
  final int index;

  /// The numerical weight value (e.g. 400 for normal, 700 for bold).
  final int value;

  /// Thin, the most slender glyphs (100).
  static const FontWeight w100 = FontWeight._(0, 100);

  /// Extra-light (200).
  static const FontWeight w200 = FontWeight._(1, 200);

  /// Light (300).
  static const FontWeight w300 = FontWeight._(2, 300);

  /// Normal / regular font weight (400).
  static const FontWeight w400 = FontWeight._(3, 400);

  /// Medium font weight (500).
  static const FontWeight w500 = FontWeight._(4, 500);

  /// Semi-bold font weight (600).
  static const FontWeight w600 = FontWeight._(5, 600);

  /// Bold font weight (700).
  static const FontWeight w700 = FontWeight._(6, 700);

  /// Extra-bold font weight (800).
  static const FontWeight w800 = FontWeight._(7, 800);

  /// Black, the most thick glyphs (900).
  static const FontWeight w900 = FontWeight._(8, 900);

  /// The default font weight: [w400].
  static const FontWeight normal = w400;

  /// A commonly used bold weight: [w700].
  static const FontWeight bold = w700;

  /// A list of all the font weights in order.
  static const List<FontWeight> values = [
    w100,
    w200,
    w300,
    w400,
    w500,
    w600,
    w700,
    w800,
    w900,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is FontWeight && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'FontWeight.w$value';
}

/// Whether to slant the glyphs in the font.
enum FontStyle {
  /// Use the upright glyphs.
  normal,

  /// Use glyphs designed for slanting.
  italic,
}
