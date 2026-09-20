// Curve and Curves abstractions for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/API_FIDELITY.md,
// and the pinned Flutter baseline (Flutter 3.47.2 / Dart 3.13.2).

/// An abstract class defining a mapping from time progress to animation progress.
///
/// Subclasses define a transformation of [t], where `t == 0.0` represents the
/// start of the animation and `t == 1.0` represents the end of the animation.
abstract class Curve {
  /// Abstract const constructor to allow subclasses to provide const constructors.
  const Curve();

  /// Returns the value of the curve at point [t].
  ///
  /// The given [t] should generally be in the range [0.0, 1.0].
  double transform(double t) {
    if (t == 0.0 || t == 1.0) {
      return t;
    }
    return transformInternal(t);
  }

  /// Returns the value of the curve at point [t].
  ///
  /// The given [t] will not be 0.0 or 1.0.
  double transformInternal(double t) {
    throw UnimplementedError();
  }

  @override
  String toString() => '$runtimeType';
}

/// A linear animation curve.
final class _LinearCurve extends Curve {
  const _LinearCurve();

  @override
  double transformInternal(double t) => t;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is _LinearCurve;

  @override
  int get hashCode => 0;
}

/// A cubic polynomial animation curve evaluated via cubic Bézier interpolation.
class Cubic extends Curve {
  /// Creates a cubic curve.
  ///
  /// The [a] and [c] values are the x coordinates of the two control points.
  /// The [b] and [d] values are the y coordinates of the two control points.
  const Cubic(this.a, this.b, this.c, this.d);

  /// The x coordinate of the first control point.
  final double a;

  /// The y coordinate of the first control point.
  final double b;

  /// The x coordinate of the second control point.
  final double c;

  /// The y coordinate of the second control point.
  final double d;

  @override
  double transformInternal(double t) {
    final clamped = t.clamp(0.0, 1.0);
    return _evaluateCubic(clamped, a, b, c, d);
  }

  static double _evaluateCubic(
    double t,
    double x1,
    double y1,
    double x2,
    double y2,
  ) {
    var u = t;
    for (var i = 0; i < 8; i++) {
      final currentX = _sampleCurve(u, x1, x2) - t;
      if (currentX.abs() < 1e-6) break;
      final derivative = _sampleCurveDerivative(u, x1, x2);
      if (derivative.abs() < 1e-6) break;
      u -= currentX / derivative;
      u = u.clamp(0.0, 1.0);
    }
    return _sampleCurve(u, y1, y2);
  }

  static double _sampleCurve(double u, double p1, double p2) {
    final inv = 1.0 - u;
    return 3.0 * inv * inv * u * p1 + 3.0 * inv * u * u * p2 + u * u * u;
  }

  static double _sampleCurveDerivative(double u, double p1, double p2) {
    final inv = 1.0 - u;
    return 3.0 * inv * inv * p1 +
        6.0 * inv * u * (p2 - p1) +
        3.0 * u * u * (1.0 - p2);
  }

  @override
  String toString() => 'Cubic($a, $b, $c, $d)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Cubic &&
          other.a == a &&
          other.b == b &&
          other.c == c &&
          other.d == d);

  @override
  int get hashCode => Object.hash(a, b, c, d);
}

/// A collection of common animation curves supported by Natively.
abstract final class Curves {
  /// A linear animation curve.
  static const Curve linear = _LinearCurve();

  /// A cubic animation curve that starts quickly and ends slowly.
  static const Cubic ease = Cubic(0.25, 0.1, 0.25, 1.0);

  /// A cubic animation curve that starts slowly and ends quickly.
  static const Cubic easeIn = Cubic(0.42, 0.0, 1.0, 1.0);

  /// A cubic animation curve that starts quickly and ends slowly.
  static const Cubic easeOut = Cubic(0.0, 0.0, 0.58, 1.0);

  /// A cubic animation curve that starts slowly, speeds up, and ends slowly.
  static const Cubic easeInOut = Cubic(0.42, 0.0, 0.58, 1.0);
}

/// Maps a [Curve] instance to its canonical Natively wire curve identifier.
///
/// Throws [ArgumentError] if [curve] is not one of the supported native curves.
int curveToWireId(Curve curve) {
  if (identical(curve, Curves.linear) || curve == Curves.linear) return 0;
  if (identical(curve, Curves.ease) || curve == Curves.ease) return 1;
  if (identical(curve, Curves.easeIn) || curve == Curves.easeIn) return 2;
  if (identical(curve, Curves.easeOut) || curve == Curves.easeOut) return 3;
  if (identical(curve, Curves.easeInOut) || curve == Curves.easeInOut) return 4;
  throw ArgumentError.value(
    curve,
    'curve',
    'Unsupported curve for native animation. '
        'Supported curves are Curves.linear, Curves.ease, Curves.easeIn, '
        'Curves.easeOut, and Curves.easeInOut.',
  );
}

/// Maps a canonical Natively wire curve identifier to a [Curve] instance.
Curve curveFromWireId(int id) {
  switch (id) {
    case 0:
      return Curves.linear;
    case 1:
      return Curves.ease;
    case 2:
      return Curves.easeIn;
    case 3:
      return Curves.easeOut;
    case 4:
      return Curves.easeInOut;
    default:
      throw ArgumentError.value(id, 'id', 'Unknown curve wire ID: $id');
  }
}
