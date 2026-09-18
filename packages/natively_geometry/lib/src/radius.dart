/// A radius for either circular or elliptical shapes.
///
/// In Flutter and Natively, [Radius] defines horizontal and vertical radii
/// used for rounded rectangle corners.
class Radius {
  /// Constructs a circular radius where both horizontal and vertical radii
  /// are equal to [radius].
  const Radius.circular(double radius) : this.elliptical(radius, radius);

  /// Constructs an elliptical radius with separate horizontal radius [x]
  /// and vertical radius [y].
  const Radius.elliptical(this.x, this.y);

  /// The horizontal radius.
  final double x;

  /// The vertical radius.
  final double y;

  /// A radius with [x] and [y] both set to zero.
  static const Radius zero = Radius.circular(0.0);

  /// Unary negation operator.
  Radius operator -() => Radius.elliptical(-x, -y);

  /// Subtraction operator.
  Radius operator -(Radius other) =>
      Radius.elliptical(x - other.x, y - other.y);

  /// Addition operator.
  Radius operator +(Radius other) =>
      Radius.elliptical(x + other.x, y + other.y);

  /// Multiplication operator.
  Radius operator *(double operand) =>
      Radius.elliptical(x * operand, y * operand);

  /// Division operator.
  Radius operator /(double operand) =>
      Radius.elliptical(x / operand, y / operand);

  /// Integer division operator.
  Radius operator ~/(double operand) =>
      Radius.elliptical((x ~/ operand).toDouble(), (y ~/ operand).toDouble());

  /// Modulo operator.
  Radius operator %(double operand) =>
      Radius.elliptical(x % operand, y % operand);

  /// Linearly interpolate between two radii.
  static Radius? lerp(Radius? a, Radius? b, double t) {
    if (identical(a, b)) {
      return a;
    }
    if (a == null) {
      return b == null ? null : b * t;
    }
    if (b == null) {
      return a * (1.0 - t);
    }
    return Radius.elliptical(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is Radius && other.x == x && other.y == y;
  }

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() {
    return x == y
        ? 'Radius.circular(${x.toStringAsFixed(1)})'
        : 'Radius.elliptical(${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)})';
  }
}
