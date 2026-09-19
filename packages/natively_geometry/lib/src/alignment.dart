// Alignment value type for Natively geometry.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';

import 'alignment_geometry.dart';
import 'offset.dart';
import 'rect.dart';
import 'size.dart';

/// A point within a rectangle represented by fractional coordinates.
///
/// `Alignment(0.0, 0.0)` represents the center of the rectangle.
/// The distance from -1.0 to +1.0 is the distance from one edge to the opposite edge.
class Alignment extends AlignmentGeometry {
  /// Creates an alignment point.
  ///
  /// [x] and [y] are fractional coordinates where:
  /// - `Alignment(-1.0, -1.0)` is the top-left corner.
  /// - `Alignment(1.0, 1.0)` is the bottom-right corner.
  /// - `Alignment(0.0, 0.0)` is the center.
  const Alignment(this.x, this.y);

  /// The top-left corner.
  static const Alignment topLeft = Alignment(-1.0, -1.0);

  /// The center point along the top edge.
  static const Alignment topCenter = Alignment(0.0, -1.0);

  /// The top-right corner.
  static const Alignment topRight = Alignment(1.0, -1.0);

  /// The center point along the left edge.
  static const Alignment centerLeft = Alignment(-1.0, 0.0);

  /// The center point, both horizontally and vertically.
  static const Alignment center = Alignment(0.0, 0.0);

  /// The center point along the right edge.
  static const Alignment centerRight = Alignment(1.0, 0.0);

  /// The bottom-left corner.
  static const Alignment bottomLeft = Alignment(-1.0, 1.0);

  /// The center point along the bottom edge.
  static const Alignment bottomCenter = Alignment(0.0, 1.0);

  /// The bottom-right corner.
  static const Alignment bottomRight = Alignment(1.0, 1.0);

  /// The horizontal coordinate of the point (-1.0 is the left edge, 1.0 is the right edge).
  final double x;

  /// The vertical coordinate of the point (-1.0 is the top edge, 1.0 is the bottom edge).
  final double y;

  /// Returns the offset within [other] corresponding to this alignment.
  Offset alongOffset(Offset other) {
    final centerX = other.dx / 2.0;
    final centerY = other.dy / 2.0;
    return Offset(centerX + x * centerX, centerY + y * centerY);
  }

  /// Returns the offset within a space of the given [size] corresponding to this alignment.
  Offset alongSize(Size size) {
    final centerX = size.width / 2.0;
    final centerY = size.height / 2.0;
    return Offset(centerX + x * centerX, centerY + y * centerY);
  }

  /// Returns a rectangle of the given [size] positioned inside [rect] according to this alignment.
  Rect inscribe(Size size, Rect rect) {
    final halfWidthDelta = (rect.width - size.width) / 2.0;
    final halfHeightDelta = (rect.height - size.height) / 2.0;
    return Rect.fromLTWH(
      rect.left + halfWidthDelta + x * halfWidthDelta,
      rect.top + halfHeightDelta + y * halfHeightDelta,
      size.width,
      size.height,
    );
  }

  @override
  Alignment resolve(TextDirection? direction) => this;

  /// Negation operator.
  @override
  Alignment operator -() => Alignment(-x, -y);

  /// Binary addition operator.
  @override
  AlignmentGeometry operator +(AlignmentGeometry other) {
    if (other is Alignment) {
      return Alignment(x + other.x, y + other.y);
    }
    return MixedAlignment(this, other);
  }

  /// Binary subtraction operator.
  @override
  AlignmentGeometry operator -(AlignmentGeometry other) {
    if (other is Alignment) {
      return Alignment(x - other.x, y - other.y);
    }
    return MixedAlignment(this, -other);
  }

  /// Multiplication operator.
  @override
  Alignment operator *(double operand) => Alignment(x * operand, y * operand);

  /// Division operator.
  @override
  Alignment operator /(double operand) => Alignment(x / operand, y / operand);

  /// Integer division operator.
  @override
  Alignment operator ~/(double operand) =>
      Alignment((x ~/ operand).toDouble(), (y ~/ operand).toDouble());

  /// Modulo operator.
  @override
  Alignment operator %(double operand) => Alignment(x % operand, y % operand);

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is Alignment && other.x == x && other.y == y);
  }

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() {
    if (x == -1.0 && y == -1.0) return 'Alignment.topLeft';
    if (x == 0.0 && y == -1.0) return 'Alignment.topCenter';
    if (x == 1.0 && y == -1.0) return 'Alignment.topRight';
    if (x == -1.0 && y == 0.0) return 'Alignment.centerLeft';
    if (x == 0.0 && y == 0.0) return 'Alignment.center';
    if (x == 1.0 && y == 0.0) return 'Alignment.centerRight';
    if (x == -1.0 && y == 1.0) return 'Alignment.bottomLeft';
    if (x == 0.0 && y == 1.0) return 'Alignment.bottomCenter';
    if (x == 1.0 && y == 1.0) return 'Alignment.bottomRight';
    return 'Alignment(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
  }
}
