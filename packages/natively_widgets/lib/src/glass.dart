import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart' show Color;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart'
    show BorderRadius, ConfiguredButtonMeasurementContext, EdgeInsetsGeometry;
import 'package:natively_native_model/natively_native_model.dart';

import 'native_control.dart';
import 'padding.dart';

/// The appearance of a [GlassContainer] surface.
enum GlassStyle {
  /// Regular Liquid Glass, standard UIKit blur, or the denser Android tone.
  regular,

  /// Clear Liquid Glass, ultra-thin UIKit blur, or the lighter Android tone.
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

/// One adaptive native surface fitted to its child's layout.
///
/// Compatible hosts use Liquid Glass on iOS and iPadOS 26+, a UIKit backdrop
/// material on earlier iOS and iPadOS, and a translucent Material tone on
/// Android. Android's surface shows the background through its fill with
/// sharp edges. Older hosts retain the ordinary padded child.
class GlassContainer extends StatelessWidget {
  /// Draws a platform-adaptive glass surface behind the child and its padding.
  ///
  /// iOS and iPadOS 26+ draw native Liquid Glass. Earlier supported Apple
  /// systems blur the backdrop. Android draws a translucent Material surface
  /// through which background details stay sharp. Hosts without glass support
  /// display the padded child alone.
  ///
  /// Choose `style: GlassStyle.clear` for a lighter treatment or use
  /// `tintColor` to color the surface. The shape rounds the surface only.
  /// Padding sits inside it. The surface hugs its content when constraints
  /// allow and fills the width when its parent requires it.
  ///
  /// Set `isInteractive: true` for native press feedback on Liquid Glass.
  /// Give the child a button action when the surface should respond to taps.
  ///
  /// ```dart
  /// GlassContainer(
  ///   shape: const GlassShape.capsule(),
  ///   padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
  ///
  ///   child: const Text('Grade A'),
  /// )
  /// ```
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

  /// Enables the Liquid Glass visual response to descendant interaction.
  ///
  /// Other backings use passive paint. The child's control owns its action
  /// and accessibility on every host.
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
    final native = _glassHost(context);
    if (!_hasLiquidGlass(native) && native?.glassFallbackVersion != 1) {
      return content;
    }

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
/// children. On other hosts each descendant paints independently and the
/// group has no effect on appearance, layout or child interaction.
class GlassGroup extends StatelessWidget {
  /// Groups nearby glass surfaces so UIKit can merge them visually on iOS
  /// and iPadOS 26+. Wrap each surface in its own GlassContainer, then wrap
  /// their Row or other layout in this group.
  ///
  /// The optional spacing is the merge distance in logical pixels. Omit it
  /// for UIKit's default. Set the actual gap between children in their layout.
  /// On older Apple systems and Android, each surface paints independently.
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

    if (!_hasLiquidGlass(_glassHost(context))) {
      return Padding(padding: EdgeInsets.zero, child: child);
    }
    return _GlassEffect(
      viewType: const NativeViewType('GlassGroup'),
      spacing: distance,

      child: child,
    );
  }
}

ConfiguredButtonMeasurementContext? _glassHost(BuildContext context) {
  Element? ancestor = context is Element ? context : null;
  while (ancestor != null && ancestor is! NativeControlRootElement) {
    ancestor = ancestor.parent;
  }
  return (ancestor as NativeControlRootElement?)?.measurementContext;
}

bool _hasLiquidGlass(ConfiguredButtonMeasurementContext? native) =>
    native != null &&
    native.platform == 1 &&
    native.iosGlassVersion == 2 &&
    (native.osMajorVersion ?? 0) >= 26;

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
