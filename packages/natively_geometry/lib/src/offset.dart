// Offset value type for Natively geometry.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'dart:math' as math;

import 'rect.dart';
import 'size.dart';

/// An immutable 2D floating-point offset.
///
/// An Offset represents a delta in 2D space, typically used to represent the
/// translation between a parent coordinate space and a child coordinate space.
class Offset {
  /// Creates an offset with the given [dx] and [dy] components.
  const Offset(this.dx, this.dy);

  /// An offset with zero magnitude.
  static const Offset zero = Offset(0.0, 0.0);

  /// An offset with infinite x and y components.
  static const Offset infinite = Offset(double.infinity, double.infinity);

  /// The x component of the offset.
  final double dx;

  /// The y component of the offset.
  final double dy;

  /// The magnitude of the offset.
  double get distance => math.sqrt(dx * dx + dy * dy);

  /// The square of the magnitude of the offset.
  double get distanceSquared => dx * dx + dy * dy;

  /// The angle of this offset from the positive x-axis, in radians in the range
  /// `[-pi, pi]`.
  double get direction => math.atan2(dy, dx);

  /// Whether both components are finite numbers.
  bool get isFinite => dx.isFinite && dy.isFinite;

  /// Whether either component is positive infinity.
  bool get isInfinite => dx >= double.infinity || dy >= double.infinity;

  /// Negation operator. Returns an offset with negated components.
  Offset operator -() => Offset(-dx, -dy);

  /// Binary subtraction operator. Returns the difference between two offsets.
  Offset operator -(Offset other) => Offset(dx - other.dx, dy - other.dy);

  /// Binary addition operator. Returns the sum of two offsets.
  Offset operator +(Offset other) => Offset(dx + other.dx, dy + other.dy);

  /// Multiplication operator. Returns the offset scaled by [operand].
  Offset operator *(double operand) => Offset(dx * operand, dy * operand);

  /// Division operator. Returns the offset divided by [operand].
  Offset operator /(double operand) => Offset(dx / operand, dy / operand);

  /// Integer division operator.
  Offset operator ~/(double operand) =>
      Offset((dx ~/ operand).toDouble(), (dy ~/ operand).toDouble());

  /// Modulo operator.
  Offset operator %(double operand) => Offset(dx % operand, dy % operand);

  /// Rectangle constructor operator.
  ///
  /// Combines this offset as the top-left coordinate with [other] size to
  /// produce a [Rect].
  Rect operator &(Size other) =>
      Rect.fromLTWH(dx, dy, other.width, other.height);

  /// Returns a new offset with [dx] scaled by [scaleX] and [dy] scaled by [scaleY].
  Offset scale(double scaleX, double scaleY) =>
      Offset(dx * scaleX, dy * scaleY);

  /// Returns a new offset translated by [translateX] and [translateY].
  Offset translate(double translateX, double translateY) =>
      Offset(dx + translateX, dy + translateY);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Offset && other.dx == dx && other.dy == dy);
  }

  @override
  int get hashCode => Object.hash(dx, dy);

  @override
  String toString() =>
      'Offset(${dx.toStringAsFixed(1)}, ${dy.toStringAsFixed(1)})';
}
