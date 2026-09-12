// Size value type for Natively geometry.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'dart:math' as math;

import 'offset.dart';

/// An immutable 2D floating-point size.
///
/// A Size represents the two-dimensional extent of a rectangle, composed of
/// [width] and [height].
class Size {
  /// Creates a [Size] with the given [width] and [height].
  const Size(this.width, this.height);

  /// Creates a square [Size] whose width and height are the given [dimension].
  const Size.square(double dimension) : this(dimension, dimension);

  /// Creates a [Size] with the given [width] and infinite height.
  const Size.fromWidth(double width) : this(width, double.infinity);

  /// Creates a [Size] with the given [height] and infinite width.
  const Size.fromHeight(double height) : this(double.infinity, height);

  /// Creates a square [Size] whose width and height are twice the given [radius].
  const Size.fromRadius(double radius) : this(radius * 2.0, radius * 2.0);

  /// An empty size, one with a zero width and a zero height.
  static const Size zero = Size(0.0, 0.0);

  /// A size whose width and height are infinite.
  static const Size infinite = Size(double.infinity, double.infinity);

  /// The horizontal extent of this size.
  final double width;

  /// The vertical extent of this size.
  final double height;

  /// The aspect ratio of this size.
  double get aspectRatio {
    if (height != 0.0) {
      return width / height;
    }
    if (width > 0.0) {
      return double.infinity;
    }
    if (width < 0.0) {
      return double.negativeInfinity;
    }
    return 0.0;
  }

  /// Whether this size encloses a non-positive area.
  bool get isEmpty => width <= 0.0 || height <= 0.0;

  /// Whether both components are finite numbers.
  bool get isFinite => width.isFinite && height.isFinite;

  /// Whether either component is positive infinity.
  bool get isInfinite => width >= double.infinity || height >= double.infinity;

  /// The lesser of the absolute values of [width] and [height].
  double get shortestSide => math.min(width.abs(), height.abs());

  /// The greater of the absolute values of [width] and [height].
  double get longestSide => math.max(width.abs(), height.abs());

  /// The top-left offset of this size relative to [origin].
  Offset topLeft(Offset origin) => origin;

  /// The top-right offset of this size relative to [origin].
  Offset topRight(Offset origin) => Offset(origin.dx + width, origin.dy);

  /// The bottom-left offset of this size relative to [origin].
  Offset bottomLeft(Offset origin) => Offset(origin.dx, origin.dy + height);

  /// The bottom-right offset of this size relative to [origin].
  Offset bottomRight(Offset origin) =>
      Offset(origin.dx + width, origin.dy + height);

  /// The center offset of this size relative to [origin].
  Offset center(Offset origin) =>
      Offset(origin.dx + width / 2.0, origin.dy + height / 2.0);

  /// Binary subtraction operator.
  ///
  /// Subtracting another [Size] yields an [Offset] representing the difference.
  /// Subtracting an [Offset] yields a [Size] translated by the negative offset.
  dynamic operator -(dynamic other) {
    if (other is Size) {
      return Offset(width - other.width, height - other.height);
    }
    if (other is Offset) {
      return Size(width - other.dx, height - other.dy);
    }
    throw ArgumentError('Cannot subtract ${other.runtimeType} from Size');
  }

  /// Binary addition operator. Translates this size by [other] offset.
  Size operator +(Offset other) => Size(width + other.dx, height + other.dy);

  /// Multiplication operator. Returns this size scaled by [operand].
  Size operator *(double operand) => Size(width * operand, height * operand);

  /// Division operator. Returns this size divided by [operand].
  Size operator /(double operand) => Size(width / operand, height / operand);

  /// Integer division operator.
  Size operator ~/(double operand) =>
      Size((width ~/ operand).toDouble(), (height ~/ operand).toDouble());

  /// Modulo operator.
  Size operator %(double operand) => Size(width % operand, height % operand);

  /// Whether [offset] falls within the bounds of this size (`[0, width)` and `[0, height)`).
  bool contains(Offset offset) =>
      offset.dx >= 0.0 &&
      offset.dx < width &&
      offset.dy >= 0.0 &&
      offset.dy < height;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Size && other.width == width && other.height == height);
  }

  @override
  int get hashCode => Object.hash(width, height);

  @override
  String toString() =>
      'Size(${width.toStringAsFixed(1)}, ${height.toStringAsFixed(1)})';
}
