import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart'
    show Color, ColorDescription;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart'
    show BorderRadius, ConfiguredButtonMeasurementContext, EdgeInsetsGeometry;
import 'package:natively_native_model/natively_native_model.dart';

import 'center.dart';
import 'color_resolution.dart';
import 'icon.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'padding.dart';
import 'sized_box.dart';

/// The appearance of a [GlassContainer] surface.
enum GlassStyle {
  /// Regular Liquid Glass, standard UIKit blur, or the denser Android tone.
  regular,

  /// Clear Liquid Glass, ultra-thin UIKit blur, or the lighter Android tone.
  clear,
}

/// The presentation of surfaces entering or leaving a [GlassGroup].
enum GlassTransition {
  /// Apply the new layout immediately.
  none,

  /// Animate the UIKit glass surfaces between their old and new allocations.
  morph,
}

/// The foreground treatment during a [GlassTransition.morph].
enum GlassForegroundTransition {
  /// Keep the foreground sharp.
  none,

  /// Blur and refocus passive Text, Image and Icon content as the glass splits.
  blurAndFocus,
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
    this.foregroundTransition = GlassForegroundTransition.none,
    required this.child,
  }) : _symbolDimension = null;

  /// Centers an [Icon] on a glass surface that defaults to a capsule.
  ///
  /// `dimension` is the requested width and height, including padding. It must
  /// be finite and nonnegative. Parent constraints still apply, and `icon`
  /// keeps its own size. The icon is centered even on hosts without glass.
  ///
  /// By default, the icon blurs and refocuses in a [GlassGroup] using
  /// [GlassTransition.morph] on a compatible iOS or iPadOS host. Set
  /// `foregroundTransition: GlassForegroundTransition.none` to keep it sharp.
  const GlassContainer.symbol({
    super.key,
    required double dimension,
    required Icon icon,
    this.style = GlassStyle.regular,
    this.shape = const GlassShape.capsule(),
    this.tintColor,
    this.isInteractive = false,
    this.padding = EdgeInsets.zero,
    this.foregroundTransition = GlassForegroundTransition.blurAndFocus,
  }) : child = icon,
       _symbolDimension = dimension;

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

  /// Foreground treatment while an enclosing group morphs on compatible iOS.
  /// Live controls stay sharp. Other runtimes keep the ordinary foreground.
  final GlassForegroundTransition foregroundTransition;

  /// The ordinary content above the glass.
  final Widget child;

  final double? _symbolDimension;

  @override
  Widget build(BuildContext context) {
    final shapeOptions = shape?._encode();
    final tint = tintColor?.toColorRecord();
    if (!padding.isNonNegative ||
        !padding.horizontal.isFinite ||
        !padding.vertical.isFinite) {
      throw ArgumentError.value(
        padding,
        'padding',
        'Must be finite and nonnegative.',
      );
    }

    final symbolDimension = _symbolDimension;
    if (symbolDimension != null &&
        (!symbolDimension.isFinite || symbolDimension < 0)) {
      throw ArgumentError.value(
        symbolDimension,
        'dimension',
        'Must be finite and nonnegative.',
      );
    }

    final paddedContent = Padding(
      padding: padding,

      child: symbolDimension == null ? child : Center(child: child),
    );
    final content = symbolDimension == null
        ? paddedContent
        : SizedBox.square(dimension: symbolDimension, child: paddedContent);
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
      blurForeground:
          native?.iosGlassMorphVersion == 1 &&
          foregroundTransition == GlassForegroundTransition.blurAndFocus,
      appearance: hasAppearance
          ? jsonEncode([
              style == GlassStyle.clear ? 1 : 0,
              isInteractive,
              tintColor == null
                  ? null
                  : projectColorForHost(tintColor!, context).toColorRecord(),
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
  const GlassGroup({
    super.key,
    this.spacing,
    this.transition = GlassTransition.none,
    required this.child,
  });

  /// The merge distance in logical pixels. Null uses UIKit's default.
  ///
  /// This must be finite and nonnegative. It does not set child spacing.
  final double? spacing;

  /// Motion for surface membership changes on a compatible iOS 26+ host.
  /// Android, older hosts and Reduce Motion apply the new layout immediately.
  final GlassTransition transition;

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

    final native = _glassHost(context);
    if (!_hasLiquidGlass(native)) {
      return Padding(padding: EdgeInsets.zero, child: child);
    }
    return _GlassEffect(
      viewType: const NativeViewType('GlassGroup'),
      spacing: distance,
      morph:
          native?.iosGlassMorphVersion == 1 &&
          transition == GlassTransition.morph &&
          !(MediaQuery.maybeDisableAnimationsOf(context) ?? false),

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
    this.morph = false,
    this.blurForeground = false,
    required super.child,
  });

  @override
  final NativeViewType viewType;
  final double? spacing;
  final String? appearance;
  final bool morph;
  final bool blurForeground;

  @override
  Map<String, NativeValue> get properties => {
    if (spacing case final distance?)
      'glassSpacing': NativeDoubleValue(distance),
    if (appearance case final appearance?)
      'glassAppearance': NativeStringValue(appearance),
    if (morph) 'glassMorph': const NativeBoolValue(true),
    if (blurForeground) 'glassForegroundBlur': const NativeBoolValue(true),
  };
}
