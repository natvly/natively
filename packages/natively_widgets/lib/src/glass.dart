import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart' show Color;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart'
    show BorderRadius, EdgeInsetsGeometry;
import 'package:natively_native_model/natively_native_model.dart';

import 'native_control.dart';
import 'padding.dart';

/// The material UIKit uses for a [GlassContainer].
enum GlassStyle {
  /// UIKit's regular adaptive glass material.
  regular,

  /// UIKit's clearer glass material, suited to content over a rich backdrop.
  clear,
}

/// Native corner geometry for a [GlassContainer].
final class GlassShape {
  /// A capsule that follows its surface size up to `maximumRadius`, if set.
  const GlassShape.capsule({this._maximumRadius}) : _radii = null;

  /// Fixed per-corner radii in logical pixels.
  ///
  /// Each radius must be circular, finite and nonnegative. A zero radius
  /// leaves that corner square. The shape does not clip the child.
  const GlassShape.rounded(BorderRadius radii)
    : _radii = radii,
      _maximumRadius = null;

  final BorderRadius? _radii;
  final double? _maximumRadius;

  List<num?> _encode() {
    final radii = _radii;
    if (radii == null) {
      final maximum = _maximumRadius;
      if (maximum != null && (!maximum.isFinite || maximum < 0)) {
        throw ArgumentError.value(
          maximum,
          'maximumRadius',
          'Must be finite and nonnegative.',
        );
      }
      return [1, maximum];
    }

    final corners = [
      radii.topLeft,
      radii.topRight,
      radii.bottomRight,
      radii.bottomLeft,
    ];
    if (corners.any((r) => !r.x.isFinite || r.x < 0 || r.x != r.y)) {
      throw ArgumentError.value(
        radii,
        'radii',
        'Glass corners need finite nonnegative circular radii.',
      );
    }
    return [2, for (final corner in corners) corner.x];
  }
}

/// One native Liquid Glass surface fitted to its child's layout.
///
/// UIKit draws the material on iOS and iPadOS 26 or later with a compatible
/// host. Earlier iOS, Android and older hosts keep the child and its padding
/// without glass.
class GlassContainer extends StatelessWidget {
  /// Creates one glass surface around [child].
  const GlassContainer({
    super.key,
    this.style = GlassStyle.regular,
    this.shape,
    this.tintColor,
    this.isInteractive = false,
    this.padding = EdgeInsets.zero,
    required this.child,
  });

  /// The native material. Defaults to [GlassStyle.regular].
  final GlassStyle style;

  /// Optional surface corners. Null keeps the native default.
  final GlassShape? shape;

  /// An optional tint for the glass material. The child retains its own color.
  final Color? tintColor;

  /// Enables UIKit's visual response to interaction with a native descendant.
  ///
  /// The material does not create a tap action or accessibility element.
  final bool isInteractive;

  /// Space around the child on every platform. Defaults to zero.
  final EdgeInsetsGeometry padding;

  /// The ordinary content above the glass.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shapeOptions = shape?._encode();
    final tint = tintColor?.value;
    if (tint != null && (tint < 0 || tint > 0xffffffff)) {
      throw ArgumentError.value(
        tintColor,
        'tintColor',
        'Must be a 32-bit ARGB color.',
      );
    }
    if (!padding.isNonNegative ||
        !padding.horizontal.isFinite ||
        !padding.vertical.isFinite) {
      throw ArgumentError.value(
        padding,
        'padding',
        'Must be finite and nonnegative.',
      );
    }

    final content = Padding(padding: padding, child: child);
    if (!_hasNativeGlass(context)) return content;

    final hasAppearance =
        style != GlassStyle.regular ||
        shapeOptions != null ||
        tint != null ||
        isInteractive;
    return _GlassEffect(
      viewType: const NativeViewType('GlassContainer'),
      appearance: hasAppearance
          ? jsonEncode([
              style == GlassStyle.clear ? 1 : 0,
              isInteractive,
              tint,
              shapeOptions,
            ])
          : null,

      child: content,
    );
  }
}

/// Lets UIKit visually merge nearby descendant [GlassContainer] surfaces.
///
/// The group adds no surface of its own. Use ordinary layout to place the
/// children. Unsupported hosts preserve the same layout and child interaction.
class GlassGroup extends StatelessWidget {
  /// Creates a native visual grouping scope around [child].
  const GlassGroup({super.key, this.spacing, required this.child});

  /// The merge distance in logical pixels. Null uses UIKit's default.
  ///
  /// This must be finite and nonnegative. It does not set child spacing.
  final double? spacing;

  /// The content containing the surfaces to group.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final distance = spacing;
    if (distance != null && (!distance.isFinite || distance < 0)) {
      throw ArgumentError.value(
        distance,
        'spacing',
        'Must be finite and nonnegative.',
      );
    }

    if (!_hasNativeGlass(context)) {
      return Padding(padding: EdgeInsets.zero, child: child);
    }
    return _GlassEffect(
      viewType: const NativeViewType('GlassGroup'),
      spacing: distance,

      child: child,
    );
  }
}

bool _hasNativeGlass(BuildContext context) {
  Element? ancestor = context is Element ? context : null;
  while (ancestor != null && ancestor is! NativeControlRootElement) {
    ancestor = ancestor.parent;
  }
  final native = (ancestor as NativeControlRootElement?)?.measurementContext;
  return native != null &&
      native.platform == 1 &&
      native.iosGlassVersion == 2 &&
      (native.osMajorVersion ?? 0) >= 26;
}

class _GlassEffect extends NativeControl {
  const _GlassEffect({
    required this.viewType,
    this.spacing,
    this.appearance,
    required super.child,
  });

  @override
  final NativeViewType viewType;
  final double? spacing;
  final String? appearance;

  @override
  Map<String, NativeValue> get properties => {
    if (spacing case final distance?)
      'glassSpacing': NativeDoubleValue(distance),
    if (appearance case final appearance?)
      'glassAppearance': NativeStringValue(appearance),
  };
}
