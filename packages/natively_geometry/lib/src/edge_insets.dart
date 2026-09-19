// EdgeInsets value type for Natively geometry.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';

import 'edge_insets_geometry.dart';
import 'offset.dart';
import 'rect.dart';
import 'size.dart';

/// An immutable set of insets in each of the four cardinal directions.
class EdgeInsets extends EdgeInsetsGeometry {
  /// Creates insets from offsets from the [left], [top], [right], and [bottom].
  const EdgeInsets.fromLTRB(this.left, this.top, this.right, this.bottom);

  /// Creates insets where all the offsets are [value].
  const EdgeInsets.all(double value)
    : this.fromLTRB(value, value, value, value);

  /// Creates insets with symmetrical vertical and horizontal offsets.
  const EdgeInsets.symmetric({double vertical = 0.0, double horizontal = 0.0})
    : this.fromLTRB(horizontal, vertical, horizontal, vertical);

  /// Creates insets with only the given values.
  const EdgeInsets.only({
    this.left = 0.0,
    this.top = 0.0,
    this.right = 0.0,
    this.bottom = 0.0,
  });

  /// An [EdgeInsets] with zero offsets on all four sides.
  static const EdgeInsets zero = EdgeInsets.only();

  /// The offset from the left.
  final double left;

  /// The offset from the top.
  final double top;

  /// The offset from the right.
  final double right;

  /// The offset from the bottom.
  final double bottom;

  /// The total horizontal insets ([left] + [right]).
  @override
  double get horizontal => left + right;

  /// The total vertical insets ([top] + [bottom]).
  @override
  double get vertical => top + bottom;

  /// Whether every component is greater than or equal to 0.0.
  @override
  bool get isNonNegative =>
      left >= 0.0 && top >= 0.0 && right >= 0.0 && bottom >= 0.0;

  /// An [Offset] describing ([left], [top]).
  Offset get topLeft => Offset(left, top);

  /// An [Offset] describing ([right], [bottom]).
  Offset get bottomRight => Offset(right, bottom);

  /// The size that this inset would compress to if collapsed.
  Size get collapsedSize => Size(horizontal, vertical);

  /// Returns a new [Size] deflated by this inset.
  Size deflateSize(Size size) =>
      Size(size.width - horizontal, size.height - vertical);

  /// Returns a new [Size] inflated by this inset.
  Size inflateSize(Size size) =>
      Size(size.width + horizontal, size.height + vertical);

  /// Returns a new [Rect] deflated by this inset.
  Rect deflateRect(Rect rect) => Rect.fromLTRB(
    rect.left + left,
    rect.top + top,
    rect.right - right,
    rect.bottom - bottom,
  );

  /// Returns a new [Rect] inflated by this inset.
  Rect inflateRect(Rect rect) => Rect.fromLTRB(
    rect.left - left,
    rect.top - top,
    rect.right + right,
    rect.bottom + bottom,
  );

  @override
  EdgeInsets resolve(TextDirection? direction) => this;

  /// Negation operator. Returns an [EdgeInsets] with negated offsets.
  @override
  EdgeInsets operator -() => EdgeInsets.fromLTRB(-left, -top, -right, -bottom);

  /// Binary addition operator.
  @override
  EdgeInsetsGeometry operator +(EdgeInsetsGeometry other) {
    if (other is EdgeInsets) {
      return EdgeInsets.fromLTRB(
        left + other.left,
        top + other.top,
        right + other.right,
        bottom + other.bottom,
      );
    }
    return MixedEdgeInsets(this, other);
  }

  /// Binary subtraction operator.
  @override
  EdgeInsetsGeometry operator -(EdgeInsetsGeometry other) {
    if (other is EdgeInsets) {
      return EdgeInsets.fromLTRB(
        left - other.left,
        top - other.top,
        right - other.right,
        bottom - other.bottom,
      );
    }
    return MixedEdgeInsets(this, -other);
  }

  /// Multiplication operator.
  @override
  EdgeInsets operator *(double operand) => EdgeInsets.fromLTRB(
    left * operand,
    top * operand,
    right * operand,
    bottom * operand,
  );

  /// Division operator.
  @override
  EdgeInsets operator /(double operand) => EdgeInsets.fromLTRB(
    left / operand,
    top / operand,
    right / operand,
    bottom / operand,
  );

  /// Integer division operator.
  @override
  EdgeInsets operator ~/(double operand) => EdgeInsets.fromLTRB(
    (left ~/ operand).toDouble(),
    (top ~/ operand).toDouble(),
    (right ~/ operand).toDouble(),
    (bottom ~/ operand).toDouble(),
  );

  /// Modulo operator.
  @override
  EdgeInsets operator %(double operand) => EdgeInsets.fromLTRB(
    left % operand,
    top % operand,
    right % operand,
    bottom % operand,
  );

  /// Creates a copy of this [EdgeInsets] but with the given fields replaced.
  EdgeInsets copyWith({
    double? left,
    double? top,
    double? right,
    double? bottom,
  }) {
    return EdgeInsets.fromLTRB(
      left ?? this.left,
      top ?? this.top,
      right ?? this.right,
      bottom ?? this.bottom,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is EdgeInsets &&
            other.left == left &&
            other.top == top &&
            other.right == right &&
            other.bottom == bottom);
  }

  @override
  int get hashCode => Object.hash(left, top, right, bottom);

  @override
  String toString() {
    if (left == 0.0 && top == 0.0 && right == 0.0 && bottom == 0.0) {
      return 'EdgeInsets.zero';
    }
    if (left == top && top == right && right == bottom) {
      return 'EdgeInsets.all(${left.toStringAsFixed(1)})';
    }
    if (left == right && top == bottom) {
      return 'EdgeInsets.symmetric(horizontal: ${left.toStringAsFixed(1)}, vertical: ${top.toStringAsFixed(1)})';
    }
    return 'EdgeInsets.fromLTRB(${left.toStringAsFixed(1)}, ${top.toStringAsFixed(1)}, ${right.toStringAsFixed(1)}, ${bottom.toStringAsFixed(1)})';
  }
}
