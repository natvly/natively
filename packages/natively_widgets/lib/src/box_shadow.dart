import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';

/// The style of blur to apply to a shadow.
enum BlurStyle {
  /// Fuzzy inside and outside. This is the default.
  normal,

  /// Solid inside, fuzzy outside.
  solid,

  /// Nothing inside, fuzzy outside.
  outer,

  /// Fuzzy inside, nothing outside.
  inner,
}

/// A shadow cast by a box.
///
/// [BoxShadow] can be used either as a single shadow or a list of shadows
/// in [BoxDecoration.boxShadow].
class BoxShadow {
  /// Creates a box shadow.
  const BoxShadow({
    this.color = const Color(0xFF000000),
    this.offset = Offset.zero,
    this.blurRadius = 0.0,
    this.spreadRadius = 0.0,
    this.blurStyle = BlurStyle.normal,
  }) : assert(blurRadius >= 0.0, 'Blur radius cannot be negative.'),
       assert(
         spreadRadius >= 0.0 || blurStyle == BlurStyle.normal,
         'Negative spread radius is only valid with normal blur style.',
       );

  /// The color of the shadow.
  final Color color;

  /// The displacement of the shadow relative to the box.
  final Offset offset;

  /// The standard deviation of the Gaussian blur to apply to the shadow.
  final double blurRadius;

  /// The amount the box should be inflated before applying the blur.
  final double spreadRadius;

  /// The style of blur to apply to the shadow.
  final BlurStyle blurStyle;

  /// Returns the [Rect] that the shadow would cover for a given box [rect].
  Rect toPaintRect(Rect rect) {
    var result = rect.shift(offset);
    if (spreadRadius != 0.0) {
      result = result.inflate(spreadRadius);
    }
    return result;
  }

  /// Serializes this shadow into a wire-protocol representation:
  /// `colorValue,dx,dy,blurRadius,spreadRadius,blurStyleIndex`.
  String toWireString() {
    if (color.isLegacyColor) {
      return '${color.toARGB32()},${offset.dx},${offset.dy},$blurRadius,$spreadRadius,${blurStyle.index}';
    }
    return jsonEncode([
      1,
      [
        [
          color.toColorRecord(),
          offset.dx,
          offset.dy,
          blurRadius,
          spreadRadius,
          blurStyle.index,
        ],
      ],
    ]);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is BoxShadow &&
        other.color == color &&
        other.offset == offset &&
        other.blurRadius == blurRadius &&
        other.spreadRadius == spreadRadius &&
        other.blurStyle == blurStyle;
  }

  @override
  int get hashCode =>
      Object.hash(color, offset, blurRadius, spreadRadius, blurStyle);

  @override
  String toString() =>
      'BoxShadow($color, $offset, ${blurRadius.toStringAsFixed(1)}, ${spreadRadius.toStringAsFixed(1)}, $blurStyle)';
}
