import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'decoration.dart';
import 'native_control.dart';

/// A widget that clips its child using a rectangle.
class ClipRect extends NativeControl {
  /// Creates a rectangular clip.
  const ClipRect({super.key, this.clipBehavior = Clip.hardEdge, super.child});

  /// Controls how to clip.
  final Clip clipBehavior;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties {
    validateClipBehavior(clipBehavior);
    return {
      'clipBehavior': NativeIntValue(nativeClipBehaviorValue(clipBehavior)),
    };
  }
}

/// A widget that clips its child using a rounded rectangle.
class ClipRRect extends NativeControl {
  /// Creates a rounded-rectangular clip.
  const ClipRRect({
    super.key,
    this.borderRadius = BorderRadius.zero,
    this.clipBehavior = Clip.antiAlias,
    super.child,
  });

  /// The border-radius of the rounded corners.
  final BorderRadius borderRadius;

  /// Controls how to clip.
  final Clip clipBehavior;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties {
    validateClipBehavior(clipBehavior);
    final map = <String, NativeValue>{
      'clipBehavior': NativeIntValue(nativeClipBehaviorValue(clipBehavior)),
    };
    if (borderRadius.isCircular) {
      map['borderRadius'] = NativeDoubleValue(borderRadius.topLeft.x);
    } else {
      map['borderRadiusCorners'] = NativeStringValue(
        '${borderRadius.topLeft.x},${borderRadius.topLeft.y},'
        '${borderRadius.topRight.x},${borderRadius.topRight.y},'
        '${borderRadius.bottomRight.x},${borderRadius.bottomRight.y},'
        '${borderRadius.bottomLeft.x},${borderRadius.bottomLeft.y}',
      );
    }
    return map;
  }
}

/// A widget that clips its child using an oval.
class ClipOval extends NativeControl {
  /// Creates an oval-shaped clip.
  const ClipOval({super.key, this.clipBehavior = Clip.antiAlias, super.child});

  /// Controls how to clip.
  final Clip clipBehavior;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties {
    validateClipBehavior(clipBehavior);
    return {
      'clipBehavior': NativeIntValue(nativeClipBehaviorValue(clipBehavior)),
      'shape': const NativeIntValue(2), // 2 = oval (fills bounds)
      'clipOval': const NativeBoolValue(true),
    };
  }
}

/// A widget that clips its child using a path or generic boundary.
///
/// In Phase 9, arbitrary [ClipPath] is explicitly deferred until [CustomClipper]
/// infrastructure is admitted. Attempting to construct [ClipPath] fails loudly.
class ClipPath extends NativeControl {
  /// Creates a path clip.
  ClipPath({super.key, this.clipBehavior = Clip.antiAlias, super.child}) {
    throw UnsupportedError(
      'ClipPath is deferred in Phase 9: arbitrary path clipping requires '
      'CustomClipper / Path infrastructure that is not yet admitted.',
    );
  }

  /// Controls how to clip.
  final Clip clipBehavior;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => {
    'clipBehavior': NativeIntValue(nativeClipBehaviorValue(clipBehavior)),
  };
}
