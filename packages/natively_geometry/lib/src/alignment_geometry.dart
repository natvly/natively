// AlignmentGeometry base class for Natively geometry.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';

import 'alignment.dart';

/// Base class for [Alignment] and [AlignmentDirectional].
abstract class AlignmentGeometry {
  /// Abstract const constructor.
  const AlignmentGeometry();

  /// The top left corner.
  static const Alignment topLeft = Alignment.topLeft;

  /// The center point along the top edge.
  static const Alignment topCenter = Alignment.topCenter;

  /// The top right corner.
  static const Alignment topRight = Alignment.topRight;

  /// The center point along the left edge.
  static const Alignment centerLeft = Alignment.centerLeft;

  /// The center point, both horizontally and vertically.
  static const Alignment center = Alignment.center;

  /// The center point along the right edge.
  static const Alignment centerRight = Alignment.centerRight;

  /// The bottom left corner.
  static const Alignment bottomLeft = Alignment.bottomLeft;

  /// The center point along the bottom edge.
  static const Alignment bottomCenter = Alignment.bottomCenter;

  /// The bottom right corner.
  static const Alignment bottomRight = Alignment.bottomRight;

  /// Resolves the physical horizontal and vertical coordinates. Physical
  /// alignment ignores direction. Directional alignment and mixtures
  /// containing it throw [AssertionError] if direction is missing.
  Alignment resolve(TextDirection? direction);

  /// Returns the sum of two [AlignmentGeometry] objects.
  AlignmentGeometry operator +(AlignmentGeometry other);

  /// Returns the difference of two [AlignmentGeometry] objects.
  AlignmentGeometry operator -(AlignmentGeometry other);

  /// Returns the negation of the [AlignmentGeometry] object.
  AlignmentGeometry operator -();

  /// Scales the [AlignmentGeometry] object by the given factor.
  AlignmentGeometry operator *(double other);

  /// Divides the [AlignmentGeometry] object by the given factor.
  AlignmentGeometry operator /(double other);

  /// Integer divides the [AlignmentGeometry] object by the given factor.
  AlignmentGeometry operator ~/(double other);

  /// Computes the remainder of dividing the [AlignmentGeometry] object by the given factor.
  AlignmentGeometry operator %(double other);
}

/// An [AlignmentGeometry] created by combining an [Alignment] and an [AlignmentDirectional].
class MixedAlignment extends AlignmentGeometry {
  /// Creates a combined [AlignmentGeometry].
  const MixedAlignment(this._a, this._b);

  final AlignmentGeometry _a;
  final AlignmentGeometry _b;

  @override
  Alignment resolve(TextDirection? direction) {
    final a = _a.resolve(direction);
    final b = _b.resolve(direction);
    return Alignment(a.x + b.x, a.y + b.y);
  }

  @override
  AlignmentGeometry operator -() => MixedAlignment(-_a, -_b);

  @override
  AlignmentGeometry operator +(AlignmentGeometry other) =>
      MixedAlignment(this, other);

  @override
  AlignmentGeometry operator -(AlignmentGeometry other) =>
      MixedAlignment(this, -other);

  @override
  AlignmentGeometry operator *(double other) =>
      MixedAlignment(_a * other, _b * other);

  @override
  AlignmentGeometry operator /(double other) =>
      MixedAlignment(_a / other, _b / other);

  @override
  AlignmentGeometry operator ~/(double other) =>
      MixedAlignment(_a ~/ other, _b ~/ other);

  @override
  AlignmentGeometry operator %(double other) =>
      MixedAlignment(_a % other, _b % other);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MixedAlignment && other._a == _a && other._b == _b;
  }

  @override
  int get hashCode => Object.hash(_a, _b);

  @override
  String toString() => 'MixedAlignment($_a + $_b)';
}
