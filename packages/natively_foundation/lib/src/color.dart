// Foundational Color representation for Natively.
//
// Conforms to Flutter-compatible Color and Colors models.
// Uses 32-bit ARGB integer representation.

/// An immutable 32-bit color value in ARGB format.
class Color {
  /// Constructs a color from a 32-bit integer [value] in ARGB format.
  const Color(this.value);

  /// A 32-bit integer representing this color in ARGB format (0xAARRGGBB).
  final int value;

  /// The alpha component of this color, from 0 (completely transparent) to 255 (completely opaque).
  int get alpha => (0xff000000 & value) >> 24;

  /// The red component of this color, from 0 to 255.
  int get red => (0x00ff0000 & value) >> 16;

  /// The green component of this color, from 0 to 255.
  int get green => (0x0000ff00 & value) >> 8;

  /// The blue component of this color, from 0 to 255.
  int get blue => (0x000000ff & value) >> 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is Color && other.value == value);

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() =>
      'Color(0x${value.toRadixString(16).padLeft(8, '0').toUpperCase()})';
}

/// Standard color palette constants for Natively.
abstract final class Colors {
  /// Completely transparent color.
  static const Color transparent = Color(0x00000000);

  /// Completely opaque black.
  static const Color black = Color(0xFF000000);

  /// Completely opaque white.
  static const Color white = Color(0xFFFFFFFF);

  /// Standard red.
  static const Color red = Color(0xFFFF0000);

  /// Standard green.
  static const Color green = Color(0xFF00FF00);

  /// Standard blue.
  static const Color blue = Color(0xFF0000FF);
}
