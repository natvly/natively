import 'radius.dart';

/// An immutable set of radii for each corner of a rectangle.
class BorderRadius {
  /// Creates a border radius where all radii are set to [radius].
  const BorderRadius.all(Radius radius)
    : this.only(
        topLeft: radius,
        topRight: radius,
        bottomLeft: radius,
        bottomRight: radius,
      );

  /// Creates a border radius where all radii have [Radius.circular] with [radius].
  BorderRadius.circular(double radius) : this.all(Radius.circular(radius));

  /// Creates a vertically symmetric border radius where [top] and [bottom]
  /// radii may be specified independently.
  const BorderRadius.vertical({
    Radius top = Radius.zero,
    Radius bottom = Radius.zero,
  }) : this.only(
         topLeft: top,
         topRight: top,
         bottomLeft: bottom,
         bottomRight: bottom,
       );

  /// Creates a horizontally symmetric border radius where [left] and [right]
  /// radii may be specified independently.
  const BorderRadius.horizontal({
    Radius left = Radius.zero,
    Radius right = Radius.zero,
  }) : this.only(
         topLeft: left,
         topRight: right,
         bottomLeft: left,
         bottomRight: right,
       );

  /// Creates a border radius with only the given non-zero corners.
  const BorderRadius.only({
    this.topLeft = Radius.zero,
    this.topRight = Radius.zero,
    this.bottomLeft = Radius.zero,
    this.bottomRight = Radius.zero,
  });

  /// A border radius with all zero radii.
  static const BorderRadius zero = BorderRadius.all(Radius.zero);

  /// The top-left [Radius].
  final Radius topLeft;

  /// The top-right [Radius].
  final Radius topRight;

  /// The bottom-left [Radius].
  final Radius bottomLeft;

  /// The bottom-right [Radius].
  final Radius bottomRight;

  /// Returns true if all corner radii are equal to [Radius.zero].
  bool get isZero =>
      topLeft == Radius.zero &&
      topRight == Radius.zero &&
      bottomLeft == Radius.zero &&
      bottomRight == Radius.zero;

  /// Returns true if all 4 corners have identical horizontal and vertical radii.
  bool get isUniform =>
      topLeft == topRight && topLeft == bottomLeft && topLeft == bottomRight;

  /// Returns true if all 4 corners have identical circular (equal X and Y) radii.
  bool get isCircular => isUniform && topLeft.x == topLeft.y;

  /// Unary negation operator.
  BorderRadius operator -() => BorderRadius.only(
    topLeft: -topLeft,
    topRight: -topRight,
    bottomLeft: -bottomLeft,
    bottomRight: -bottomRight,
  );

  /// Subtraction operator.
  BorderRadius operator -(BorderRadius other) => BorderRadius.only(
    topLeft: topLeft - other.topLeft,
    topRight: topRight - other.topRight,
    bottomLeft: bottomLeft - other.bottomLeft,
    bottomRight: bottomRight - other.bottomRight,
  );

  /// Addition operator.
  BorderRadius operator +(BorderRadius other) => BorderRadius.only(
    topLeft: topLeft + other.topLeft,
    topRight: topRight + other.topRight,
    bottomLeft: bottomLeft + other.bottomLeft,
    bottomRight: bottomRight + other.bottomRight,
  );

  /// Multiplication operator.
  BorderRadius operator *(double operand) => BorderRadius.only(
    topLeft: topLeft * operand,
    topRight: topRight * operand,
    bottomLeft: bottomLeft * operand,
    bottomRight: bottomRight * operand,
  );

  /// Division operator.
  BorderRadius operator /(double operand) => BorderRadius.only(
    topLeft: topLeft / operand,
    topRight: topRight / operand,
    bottomLeft: bottomLeft / operand,
    bottomRight: bottomRight / operand,
  );

  /// Integer division operator.
  BorderRadius operator ~/(double operand) => BorderRadius.only(
    topLeft: topLeft ~/ operand,
    topRight: topRight ~/ operand,
    bottomLeft: bottomLeft ~/ operand,
    bottomRight: bottomRight ~/ operand,
  );

  /// Modulo operator.
  BorderRadius operator %(double operand) => BorderRadius.only(
    topLeft: topLeft % operand,
    topRight: topRight % operand,
    bottomLeft: bottomLeft % operand,
    bottomRight: bottomRight % operand,
  );

  /// Linearly interpolate between two border radii.
  static BorderRadius? lerp(BorderRadius? a, BorderRadius? b, double t) {
    if (identical(a, b)) {
      return a;
    }
    if (a == null) {
      return b == null ? null : b * t;
    }
    if (b == null) {
      return a * (1.0 - t);
    }
    return BorderRadius.only(
      topLeft: Radius.lerp(a.topLeft, b.topLeft, t) ?? Radius.zero,
      topRight: Radius.lerp(a.topRight, b.topRight, t) ?? Radius.zero,
      bottomLeft: Radius.lerp(a.bottomLeft, b.bottomLeft, t) ?? Radius.zero,
      bottomRight: Radius.lerp(a.bottomRight, b.bottomRight, t) ?? Radius.zero,
    );
  }

  /// Resolves this [BorderRadius] (returns `this` as directionality is already resolved).
  BorderRadius resolve(Object? direction) => this;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is BorderRadius &&
        other.topLeft == topLeft &&
        other.topRight == topRight &&
        other.bottomLeft == bottomLeft &&
        other.bottomRight == bottomRight;
  }

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomLeft, bottomRight);

  @override
  String toString() {
    if (topLeft == topRight &&
        topLeft == bottomLeft &&
        topLeft == bottomRight) {
      return 'BorderRadius.circular(${topLeft.x.toStringAsFixed(1)})';
    }
    return 'BorderRadius.only(topLeft: $topLeft, topRight: $topRight, bottomLeft: $bottomLeft, bottomRight: $bottomRight)';
  }
}
