import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'native_control.dart';

/// A widget that applies a transformation before painting its child.
class Transform extends NativeControl {
  /// Creates a widget that transforms its child.
  const Transform({
    super.key,
    required this.transform,
    this.origin,
    this.alignment,
    this.transformHitTests = true,
    super.child,
  });

  /// Creates a widget that rotates its child.
  Transform.rotate({
    super.key,
    required double angle,
    this.origin,
    this.alignment = Alignment.center,
    this.transformHitTests = true,
    super.child,
  }) : transform = Matrix4.rotationZ(angle);

  /// Creates a widget that translates its child.
  Transform.translate({
    super.key,
    required Offset offset,
    this.transformHitTests = true,
    super.child,
  }) : transform = Matrix4.translationValues(offset.dx, offset.dy, 0.0),
       origin = null,
       alignment = null;

  /// Creates a widget that scales its child.
  Transform.scale({
    super.key,
    double? scale,
    double? scaleX,
    double? scaleY,
    this.origin,
    this.alignment = Alignment.center,
    this.transformHitTests = true,
    super.child,
  }) : transform = Matrix4.diagonal3Values(
         scaleX ?? scale ?? 1.0,
         scaleY ?? scale ?? 1.0,
         1.0,
       );

  /// The matrix4 transform to apply.
  final Matrix4 transform;

  /// The origin of the coordinate system (relative to the upper left corner of
  /// the render object) in which to apply the matrix.
  final Offset? origin;

  /// The alignment of the origin, relative to the size of the box.
  final AlignmentGeometry? alignment;

  /// Whether to apply the matrix when performing hit tests.
  final bool transformHitTests;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => computeProperties(null);

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    if (!transformHitTests) {
      throw UnsupportedError(
        'Transform with transformHitTests: false is not supported in Phase 9.',
      );
    }
    if (!_isSupported2dTransform(transform)) {
      throw UnsupportedError(
        'Transform only supports finite 2D translation, rotation, scale, and '
        'reflection matrices in Phase 9; perspective, 3D, and shear are deferred.',
      );
    }
    final map = <String, NativeValue>{
      'transform': NativeStringValue(transform.storage.join(',')),
      'transformHitTests': NativeBoolValue(transformHitTests),
    };
    if (alignment != null) {
      final direction = context != null
          ? Directionality.maybeOf(context)
          : null;
      final resolved = alignment!.resolve(direction);
      map['transformAlignment'] = NativeStringValue(
        '${resolved.x},${resolved.y}',
      );
    }
    if (origin != null) {
      map['transformOrigin'] = NativeStringValue('${origin!.dx},${origin!.dy}');
    }
    return map;
  }

  static bool _isSupported2dTransform(Matrix4 matrix) {
    const epsilon = 1e-9;
    final m = matrix.storage;
    if (m.any((value) => !value.isFinite)) return false;
    // No perspective/3D terms and no z translation.
    if (m[2].abs() > epsilon ||
        m[3].abs() > epsilon ||
        m[6].abs() > epsilon ||
        m[7].abs() > epsilon ||
        m[8].abs() > epsilon ||
        m[9].abs() > epsilon ||
        (m[10] - 1).abs() > epsilon ||
        m[11].abs() > epsilon ||
        m[14].abs() > epsilon ||
        (m[15] - 1).abs() > epsilon) {
      return false;
    }
    // Android View exposes rotate + independent scale, not shear.  The two
    // transformed basis vectors therefore have to remain orthogonal.
    return (m[0] * m[4] + m[1] * m[5]).abs() <= epsilon;
  }
}
