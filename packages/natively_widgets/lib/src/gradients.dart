import 'dart:convert';
import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';

/// Internal canonical color list shared by decoration projection and inspection.
String encodeGradientColors(List<Color> colors) {
  if (colors.every((color) => color.isLegacyColor)) {
    return colors.map((color) => color.toARGB32()).join(',');
  }
  return jsonEncode([1, colors.map((color) => color.toColorRecord()).toList()]);
}

/// Defines how the gradient should be extended outside its bounds.
enum TileMode {
  /// Edge colors are repeated infinitely.
  clamp,

  /// The gradient repeats from start to finish.
  repeated,

  /// The gradient alternates forward and backward.
  mirror,

  /// Renders transparent black outside the gradient bounds.
  decal,
}

/// An interface for transforming a gradient before it is applied.
abstract class GradientTransform {
  /// Abstract const constructor.
  const GradientTransform();

  /// Computes the transformation matrix for a gradient given bounding [bounds].
  Matrix4? transform(Rect bounds, {TextDirection? textDirection});
}

/// A [GradientTransform] that rotates the gradient coordinate system around the center of the box.
class GradientRotation extends GradientTransform {
  /// Creates a gradient rotation transform.
  const GradientRotation(this.radians);

  /// The angle of rotation in radians.
  final double radians;

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    final sinRadians = math.sin(radians);
    final cosRadians = math.cos(radians);

    final center = bounds.center;
    final originX = sinRadians * center.dy - cosRadians * center.dx;
    final originY = -cosRadians * center.dy - sinRadians * center.dx;

    return Matrix4.identity()
      ..translate(originX + center.dx, originY + center.dy)
      ..rotateZ(radians);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GradientRotation && other.radians == radians);

  @override
  int get hashCode => radians.hashCode;

  @override
  String toString() => 'GradientRotation(radians: $radians)';
}

/// A 2D gradient shader description.
abstract class Gradient {
  /// Abstract const constructor for gradients.
  const Gradient({required this.colors, this.stops, this.transform});

  /// The colors the gradient should ramp through.
  final List<Color> colors;

  /// The positions along the gradient at which each corresponding color
  /// in [colors] is located, ranging from 0.0 to 1.0.
  final List<double>? stops;

  /// The transform applied to the gradient coordinate system.
  final GradientTransform? transform;

  /// Comma-separated ARGB color values for wire transport.
  String get colorsWireString => encodeGradientColors(colors);

  /// Comma-separated stop values for wire transport (empty if null).
  String get stopsWireString =>
      stops == null ? '' : stops!.map((s) => s.toString()).join(',');

  /// Type-specific parameter description string for wire transport.
  String get wireDescriptor;

  /// Framework validation used when projecting gradients to the native host.
  /// The decoration mapping accepts [TileMode.clamp]. Other values throw
  /// [UnsupportedError] when the gradient is used.
  void validateSupportedTileMode(TileMode tileMode) {
    if (tileMode != TileMode.clamp) {
      throw UnsupportedError(
        'Gradient tileMode $tileMode is not supported in Phase 9. Only '
        'TileMode.clamp has equivalent iOS and Android rendering.',
      );
    }
  }
}

/// A 2D linear gradient.
class LinearGradient extends Gradient {
  /// Creates a linear gradient.
  const LinearGradient({
    this.begin = Alignment.centerLeft,
    this.end = Alignment.centerRight,
    required super.colors,
    super.stops,
    this.tileMode = TileMode.clamp,
    super.transform,
  });

  /// The alignment of the start of the gradient.
  final Alignment begin;

  /// The alignment of the end of the gradient.
  final Alignment end;

  /// How this gradient should tile its area.
  final TileMode tileMode;

  /// Helper to resolve supported gradient rotations or fail loudly on unsupported transforms.
  static double resolveRotation(GradientTransform? transform) {
    if (transform == null) return 0.0;
    if (transform is GradientRotation) return transform.radians;
    throw UnsupportedError(
      'Unsupported GradientTransform type: ${transform.runtimeType}. '
      'Only GradientRotation is supported in Phase 9.',
    );
  }

  @override
  String get wireDescriptor {
    validateSupportedTileMode(tileMode);
    final base =
        'linear,${begin.x},${begin.y},${end.x},${end.y},${tileMode.index}';
    if (transform != null) {
      final rot = resolveRotation(transform);
      return '$base,$rot';
    }
    return base;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! LinearGradient) {
      return false;
    }
    if (other.begin != begin ||
        other.end != end ||
        other.tileMode != tileMode ||
        other.transform != transform ||
        other.colors.length != colors.length) {
      return false;
    }
    for (var i = 0; i < colors.length; i++) {
      if (colors[i] != other.colors[i]) {
        return false;
      }
    }
    if ((stops == null) != (other.stops == null)) {
      return false;
    }
    if (stops != null) {
      for (var i = 0; i < stops!.length; i++) {
        if (stops![i] != other.stops![i]) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    begin,
    end,
    tileMode,
    transform,
    Object.hashAll(colors),
    stops == null ? null : Object.hashAll(stops!),
  );

  @override
  String toString() =>
      'LinearGradient($begin, $end, $colors, $stops, $tileMode, transform: $transform)';
}

/// A 2D radial gradient.
class RadialGradient extends Gradient {
  /// Creates a radial gradient.
  const RadialGradient({
    this.center = Alignment.center,
    this.radius = 0.5,
    required super.colors,
    super.stops,
    this.tileMode = TileMode.clamp,
    this.focal,
    this.focalRadius = 0.0,
    super.transform,
  }) : assert(radius >= 0.0, 'Radius must be non-negative.');

  /// The center of the gradient, as an offset into the (-1.0, -1.0) x (1.0, 1.0)
  /// square describing the bounds of the box.
  final Alignment center;

  /// The radius of the gradient, as a fraction of the shortest side of the box.
  final double radius;

  /// How this gradient should tile its area.
  final TileMode tileMode;

  /// The focal point of the gradient.
  final Alignment? focal;

  /// The radius of the focal point of the gradient.
  final double focalRadius;

  @override
  String get wireDescriptor {
    validateSupportedTileMode(tileMode);
    if (focal != null || focalRadius != 0.0) {
      throw UnsupportedError(
        'RadialGradient.focal and focalRadius are not supported in Phase 9; '
        'native focal radial rendering is deferred.',
      );
    }
    final base =
        'radial,${center.x},${center.y},$radius,${focal?.x ?? center.x},${focal?.y ?? center.y},$focalRadius,${tileMode.index}';
    if (transform != null) {
      final rot = LinearGradient.resolveRotation(transform);
      return '$base,$rot';
    }
    return base;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! RadialGradient) {
      return false;
    }
    if (other.center != center ||
        other.radius != radius ||
        other.tileMode != tileMode ||
        other.focal != focal ||
        other.focalRadius != focalRadius ||
        other.transform != transform ||
        other.colors.length != colors.length) {
      return false;
    }
    for (var i = 0; i < colors.length; i++) {
      if (colors[i] != other.colors[i]) {
        return false;
      }
    }
    if ((stops == null) != (other.stops == null)) {
      return false;
    }
    if (stops != null) {
      for (var i = 0; i < stops!.length; i++) {
        if (stops![i] != other.stops![i]) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    center,
    radius,
    tileMode,
    focal,
    focalRadius,
    transform,
    Object.hashAll(colors),
    stops == null ? null : Object.hashAll(stops!),
  );

  @override
  String toString() =>
      'RadialGradient($center, $radius, $colors, $stops, $tileMode, transform: $transform)';
}

/// A 2D sweep (conical) gradient.
class SweepGradient extends Gradient {
  /// Creates a sweep gradient.
  const SweepGradient({
    this.center = Alignment.center,
    this.startAngle = 0.0,
    this.endAngle = math.pi * 2,
    required super.colors,
    super.stops,
    this.tileMode = TileMode.clamp,
    super.transform,
  }) : assert(startAngle <= endAngle, 'startAngle must be <= endAngle.');

  /// The center of the gradient.
  final Alignment center;

  /// The angle in radians at which stop 0.0 begins.
  final double startAngle;

  /// The angle in radians at which stop 1.0 ends.
  final double endAngle;

  /// How this gradient should tile its area.
  final TileMode tileMode;

  @override
  String get wireDescriptor {
    validateSupportedTileMode(tileMode);
    if ((endAngle - startAngle - math.pi * 2).abs() > 1e-9) {
      throw UnsupportedError(
        'Partial SweepGradient ranges are not supported in Phase 9; native '
        'hosts currently admit only a complete 2π sweep.',
      );
    }
    final base =
        'sweep,${center.x},${center.y},$startAngle,$endAngle,${tileMode.index}';
    if (transform != null) {
      final rot = LinearGradient.resolveRotation(transform);
      return '$base,$rot';
    }
    return base;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! SweepGradient) {
      return false;
    }
    if (other.center != center ||
        other.startAngle != startAngle ||
        other.endAngle != endAngle ||
        other.tileMode != tileMode ||
        other.transform != transform ||
        other.colors.length != colors.length) {
      return false;
    }
    for (var i = 0; i < colors.length; i++) {
      if (colors[i] != other.colors[i]) {
        return false;
      }
    }
    if ((stops == null) != (other.stops == null)) {
      return false;
    }
    if (stops != null) {
      for (var i = 0; i < stops!.length; i++) {
        if (stops![i] != other.stops![i]) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    center,
    startAngle,
    endAngle,
    tileMode,
    transform,
    Object.hashAll(colors),
    stops == null ? null : Object.hashAll(stops!),
  );

  @override
  String toString() =>
      'SweepGradient($center, $startAngle, $endAngle, $colors, $stops, $tileMode, transform: $transform)';
}
