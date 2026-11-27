// EdgeInsetsGeometry base class for Natively geometry.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';

import 'edge_insets.dart';

/// Base class for [EdgeInsets] and [EdgeInsetsDirectional].
abstract class EdgeInsetsGeometry {
  /// Abstract const constructor.
  const EdgeInsetsGeometry();

  /// Creates insets with only the given values.
  const factory EdgeInsetsGeometry.only({
    double left,
    double top,
    double right,
    double bottom,
  }) = EdgeInsets.only;

  /// Creates insets where all offsets are value.
  const factory EdgeInsetsGeometry.all(double value) = EdgeInsets.all;

  /// Creates insets with symmetrical vertical and horizontal offsets.
  const factory EdgeInsetsGeometry.symmetric({
    double vertical,
    double horizontal,
  }) = EdgeInsets.symmetric;

  /// The total horizontal insets.
  double get horizontal;

  /// The total vertical insets.
  double get vertical;

  /// Whether every component is greater than or equal to 0.0.
  bool get isNonNegative;

  /// Resolves physical left and right insets. Physical insets ignore direction.
  /// Directional insets and mixtures containing them require a non-null
  /// direction. They throw [AssertionError] when it is missing.
  EdgeInsets resolve(TextDirection? direction);

  /// Returns the sum of two [EdgeInsetsGeometry] objects.
  EdgeInsetsGeometry operator +(EdgeInsetsGeometry other);

  /// Returns the difference of two [EdgeInsetsGeometry] objects.
  EdgeInsetsGeometry operator -(EdgeInsetsGeometry other);

  /// Returns the negation of the [EdgeInsetsGeometry] object.
  EdgeInsetsGeometry operator -();

  /// Scales the [EdgeInsetsGeometry] object by the given factor.
  EdgeInsetsGeometry operator *(double other);

  /// Divides the [EdgeInsetsGeometry] object by the given factor.
  EdgeInsetsGeometry operator /(double other);

  /// Integer divides the [EdgeInsetsGeometry] object by the given factor.
  EdgeInsetsGeometry operator ~/(double other);

  /// Computes the remainder of dividing the [EdgeInsetsGeometry] object by the given factor.
  EdgeInsetsGeometry operator %(double other);

  /// An [EdgeInsets] with zero offsets in each direction.
  static const EdgeInsetsGeometry zero = EdgeInsets.zero;
}

/// An [EdgeInsetsGeometry] created by combining an [EdgeInsets] and an [EdgeInsetsDirectional].
class MixedEdgeInsets extends EdgeInsetsGeometry {
  /// Creates a combined [EdgeInsetsGeometry].
  const MixedEdgeInsets(this._a, this._b);

  final EdgeInsetsGeometry _a;
  final EdgeInsetsGeometry _b;

  @override
  double get horizontal => _a.horizontal + _b.horizontal;

  @override
  double get vertical => _a.vertical + _b.vertical;

  @override
  bool get isNonNegative => _a.isNonNegative && _b.isNonNegative;

  @override
  EdgeInsets resolve(TextDirection? direction) {
    final a = _a.resolve(direction);
    final b = _b.resolve(direction);
    return EdgeInsets.fromLTRB(
      a.left + b.left,
      a.top + b.top,
      a.right + b.right,
      a.bottom + b.bottom,
    );
  }

  @override
  EdgeInsetsGeometry operator -() => MixedEdgeInsets(-_a, -_b);

  @override
  EdgeInsetsGeometry operator +(EdgeInsetsGeometry other) =>
      MixedEdgeInsets(this, other);

  @override
  EdgeInsetsGeometry operator -(EdgeInsetsGeometry other) =>
      MixedEdgeInsets(this, -other);

  @override
  EdgeInsetsGeometry operator *(double other) =>
      MixedEdgeInsets(_a * other, _b * other);

  @override
  EdgeInsetsGeometry operator /(double other) =>
      MixedEdgeInsets(_a / other, _b / other);

  @override
  EdgeInsetsGeometry operator ~/(double other) =>
      MixedEdgeInsets(_a ~/ other, _b ~/ other);

  @override
  EdgeInsetsGeometry operator %(double other) =>
      MixedEdgeInsets(_a % other, _b % other);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is MixedEdgeInsets && other._a == _a && other._b == _b;
  }

  @override
  int get hashCode => Object.hash(_a, _b);

  @override
  String toString() => 'MixedEdgeInsets($_a + $_b)';
}
