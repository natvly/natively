// Rect value type for Natively geometry.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'dart:math' as math;

import 'offset.dart';
import 'size.dart';

/// An immutable 2D floating-point rectangle with axis-aligned edges.
class Rect {
  /// Creates a rectangle from four coordinates: [left], [top], [right], and [bottom].
  const Rect.fromLTRB(this.left, this.top, this.right, this.bottom);

  /// Creates a rectangle with its top-left corner at ([left], [top]) and the
  /// given [width] and [height].
  const Rect.fromLTWH(double left, double top, double width, double height)
    : this.fromLTRB(left, top, left + width, top + height);

  /// Creates a rectangle bounding the circle given by [center] and [radius].
  Rect.fromCircle({required Offset center, required double radius})
    : this.fromLTRB(
        center.dx - radius,
        center.dy - radius,
        center.dx + radius,
        center.dy + radius,
      );

  /// Creates a rectangle with the given [width] and [height] centered at [center].
  Rect.fromCenter({
    required Offset center,
    required double width,
    required double height,
  }) : this.fromLTRB(
         center.dx - width / 2.0,
         center.dy - height / 2.0,
         center.dx + width / 2.0,
         center.dy + height / 2.0,
       );

  /// Creates the smallest rectangle that encloses the given two points [a] and [b].
  Rect.fromPoints(Offset a, Offset b)
    : this.fromLTRB(
        math.min(a.dx, b.dx),
        math.min(a.dy, b.dy),
        math.max(a.dx, b.dx),
        math.max(a.dy, b.dy),
      );

  /// A rectangle with left, top, right, and bottom set to zero.
  static const Rect zero = Rect.fromLTRB(0.0, 0.0, 0.0, 0.0);

  /// A rectangle spanning the largest possible finite floating-point range.
  static const Rect largest = Rect.fromLTRB(
    -double.infinity,
    -double.infinity,
    double.infinity,
    double.infinity,
  );

  /// The offset of the left edge of this rectangle from the x-axis.
  final double left;

  /// The offset of the top edge of this rectangle from the y-axis.
  final double top;

  /// The offset of the right edge of this rectangle from the x-axis.
  final double right;

  /// The offset of the bottom edge of this rectangle from the y-axis.
  final double bottom;

  /// The distance between the left and right edges of this rectangle.
  double get width => right - left;

  /// The distance between the top and bottom edges of this rectangle.
  double get height => bottom - top;

  /// The distance between the upper-left corner and the lower-right corner of this rectangle.
  Size get size => Size(width, height);

  /// Whether this rectangle encloses a non-positive area.
  bool get isEmpty => left >= right || top >= bottom;

  /// Whether all coordinates are finite numbers.
  bool get isFinite =>
      left.isFinite && top.isFinite && right.isFinite && bottom.isFinite;

  /// Whether any coordinate is positive infinity.
  bool get isInfinite =>
      left >= double.infinity ||
      top >= double.infinity ||
      right >= double.infinity ||
      bottom >= double.infinity;

  /// The top-left corner of this rectangle.
  Offset get topLeft => Offset(left, top);

  /// The center point along the top edge of this rectangle.
  Offset get topCenter => Offset(left + width / 2.0, top);

  /// The top-right corner of this rectangle.
  Offset get topRight => Offset(right, top);

  /// The center point along the left edge of this rectangle.
  Offset get centerLeft => Offset(left, top + height / 2.0);

  /// The center point of this rectangle.
  Offset get center => Offset(left + width / 2.0, top + height / 2.0);

  /// The center point along the right edge of this rectangle.
  Offset get centerRight => Offset(right, top + height / 2.0);

  /// The bottom-left corner of this rectangle.
  Offset get bottomLeft => Offset(left, bottom);

  /// The center point along the bottom edge of this rectangle.
  Offset get bottomCenter => Offset(left + width / 2.0, bottom);

  /// The bottom-right corner of this rectangle.
  Offset get bottomRight => Offset(right, bottom);

  /// The lesser of the absolute values of [width] and [height].
  double get shortestSide => math.min(width.abs(), height.abs());

  /// The greater of the absolute values of [width] and [height].
  double get longestSide => math.max(width.abs(), height.abs());

  /// Whether [offset] falls strictly within this rectangle (`[left, right)` and `[top, bottom)`).
  bool contains(Offset offset) =>
      offset.dx >= left &&
      offset.dx < right &&
      offset.dy >= top &&
      offset.dy < bottom;

  /// Returns a new rectangle translated by the given [offset].
  Rect shift(Offset offset) => Rect.fromLTRB(
    left + offset.dx,
    top + offset.dy,
    right + offset.dx,
    bottom + offset.dy,
  );

  /// Returns a new rectangle translated by [translateX] and [translateY].
  Rect translate(double translateX, double translateY) => Rect.fromLTRB(
    left + translateX,
    top + translateY,
    right + translateX,
    bottom + translateY,
  );

  /// Returns a new rectangle with edges moved outwards by [delta].
  Rect inflate(double delta) =>
      Rect.fromLTRB(left - delta, top - delta, right + delta, bottom + delta);

  /// Returns a new rectangle with edges moved inwards by [delta].
  Rect deflate(double delta) => inflate(-delta);

  /// Returns a new rectangle that is the intersection of the given rectangle and this rectangle.
  Rect intersect(Rect other) => Rect.fromLTRB(
    math.max(left, other.left),
    math.max(top, other.top),
    math.min(right, other.right),
    math.min(bottom, other.bottom),
  );

  /// Whether `this` and [other] intersect.
  bool overlaps(Rect other) =>
      right > other.left &&
      other.right > left &&
      bottom > other.top &&
      other.bottom > top;

  /// Returns a new rectangle that covers both this and [other].
  Rect expandToInclude(Rect other) => Rect.fromLTRB(
    math.min(left, other.left),
    math.min(top, other.top),
    math.max(right, other.right),
    math.max(bottom, other.bottom),
  );

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Rect &&
            other.left == left &&
            other.top == top &&
            other.right == right &&
            other.bottom == bottom);
  }

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() =>
      'Rect.fromLTRB(${left.toStringAsFixed(1)}, ${top.toStringAsFixed(1)}, ${right.toStringAsFixed(1)}, ${bottom.toStringAsFixed(1)})';
}
