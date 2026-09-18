import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';

import 'borders.dart';
import 'box_shadow.dart';
import 'decoration_image.dart';
import 'gradients.dart';

/// The shape of a box.
enum BoxShape {
  /// An axis-aligned rectangle with potentially rounded corners.
  rectangle,

  /// A circle centered in the box.
  circle,
}

/// Where to paint a [Decoration] relative to a child.
enum DecorationPosition {
  /// Paint the decoration behind the children.
  background,

  /// Paint the decoration in front of the children.
  foreground,
}

/// Different ways to clip content.
enum Clip {
  /// No clipping is performed. Fast, but content outside bounds will be visible.
  none,

  /// Request a hard-edge clip.
  ///
  /// Phase 9 currently preserves the geometry but normalises this and
  /// [antiAlias] to the same native clip operation.
  hardEdge,

  /// Request an antialiased clip.
  ///
  /// Phase 9 currently preserves the geometry but normalises this and
  /// [hardEdge] to the same native clip operation. Exact edge-filtering
  /// fidelity is deferred.
  antiAlias,

  /// Clip with anti-aliasing and save an offscreen layer.
  antiAliasWithSaveLayer,
}

/// Algorithms to use when blending pixel colors.
enum BlendMode {
  /// Drop both the source and destination images, leaving nothing.
  clear,

  /// Drop the destination image, only draw the source image.
  src,

  /// Drop the source image, only draw the destination image.
  dst,

  /// Composite the source image over the destination image.
  srcOver,

  /// Composite the source image under the destination image.
  dstOver,

  /// Show the source image, but only where the two images overlap.
  srcIn,

  /// Show the destination image, but only where the two images overlap.
  dstIn,

  /// Show the source image, but only where the two images do not overlap.
  srcOut,

  /// Show the destination image, but only where the two images do not overlap.
  dstOut,

  /// Composite the source image over the destination image, but only where it is covered by the destination image.
  srcATop,

  /// Composite the destination image over the source image, but only where it is covered by the source image.
  dstATop,

  /// Apply a bitwise xor operator to the source and destination images.
  xor,

  /// Sum the components of the source and destination images.
  plus,

  /// Multiply the color components of the source and destination images.
  modulate,

  /// Multiply the inverse of the components of the source and destination images.
  screen,

  /// Multiply or screen the colors, depending on the destination color.
  overlay,

  /// Select the minimum of the source and destination colors.
  darken,

  /// Select the maximum of the source and destination colors.
  lighten,

  /// Brighten the destination color to reflect the source color.
  colorDodge,

  /// Darken the destination color to reflect the source color.
  colorBurn,

  /// Multiply or screen the colors, depending on the source color.
  hardLight,

  /// Lighten or darken the colors, depending on the source color.
  softLight,

  /// Subtract the darker from the lighter of the source and destination colors.
  difference,

  /// Produce an effect similar to [difference], but with lower contrast.
  exclusion,

  /// Multiply the components of the source and destination images, including the alpha channel.
  multiply,

  /// Take the hue of the source image, and the saturation and luminosity of the destination image.
  hue,

  /// Take the saturation of the source image, and the hue and luminosity of the destination image.
  saturation,

  /// Take the hue and saturation of the source image, and the luminosity of the destination image.
  color,

  /// Take the luminosity of the source image, and the hue and saturation of the destination image.
  luminosity,
}

/// Phase 9 deliberately defers [BoxDecoration.backgroundBlendMode].
///
/// The previous implementation attempted to use Core Animation's
/// `compositingFilter` on iOS. That property is not a supported iOS rendering
/// contract for this use, so admitting any mode would make the cross-platform
/// API dishonest. The enum remains available for source compatibility, but any
/// non-null background blend mode fails explicitly at materialisation time.
void validateBackgroundBlendMode(BlendMode? mode) {
  if (mode != null) {
    throw UnsupportedError(
      'BoxDecoration.backgroundBlendMode is deferred in Phase 9 because '
      'Natively does not yet have a cross-platform native compositor with '
      'Flutter-compatible semantics.',
    );
  }
}

/// Phase 9 admits clipping geometry but not Flutter's clip-quality distinction.
///
/// [Clip.hardEdge] and [Clip.antiAlias] are accepted for source compatibility
/// and both normalise to the same native geometry clip. The exact hard-edge vs
/// antialiased filtering distinction is deferred. [Clip.antiAliasWithSaveLayer]
/// remains unsupported because it additionally requires an isolated offscreen
/// compositing pass.
void validateClipBehavior(Clip clipBehavior) {
  if (clipBehavior == Clip.antiAliasWithSaveLayer) {
    throw UnsupportedError(
      'Clip.antiAliasWithSaveLayer is not supported in Phase 9; it requires '
      'an isolated save-layer compositing pass.',
    );
  }
}

/// Returns the ABI value used by Phase 9 native clipping.
///
/// `0` means no clip and `1` means a geometry clip. Both [Clip.hardEdge] and
/// [Clip.antiAlias] deliberately map to `1` until clip-quality fidelity is
/// admitted as a separate rendering capability.
int nativeClipBehaviorValue(Clip clipBehavior) {
  validateClipBehavior(clipBehavior);
  return clipBehavior == Clip.none ? 0 : 1;
}

/// An immutable description of how to paint a box.
abstract class Decoration {
  /// Abstract const constructor for decorations.
  const Decoration();

  /// Returns the insets to apply to the box's contents to avoid the borders
  /// of the decoration.
  EdgeInsets? get padding => null;
}

/// An immutable description of how to paint a box.
///
/// The [BoxDecoration] class provides a variety of ways to draw a box.
/// The box has a border, a body, may cast a shadow, and can be shaped as a circle
/// or a rectangle.
class BoxDecoration extends Decoration {
  /// Creates a box decoration.
  const BoxDecoration({
    this.color,
    this.image,
    this.border,
    this.borderRadius,
    this.boxShadow,
    this.gradient,
    this.backgroundBlendMode,
    this.shape = BoxShape.rectangle,
  }) : assert(
         borderRadius == null || shape != BoxShape.circle,
         'A borderRadius can only be given for a rectangular box shape.',
       );

  /// The color to fill in the background of the box.
  final Color? color;

  /// An image to paint above the background [color] or [gradient].
  final DecorationImage? image;

  /// A border to draw above the background [color], [gradient], or [image].
  final Border? border;

  /// If non-null, the corners of this box are rounded by this [BorderRadius].
  ///
  /// Applies only to [BoxShape.rectangle].
  final BorderRadius? borderRadius;

  /// A list of shadows cast by this box behind the box.
  final List<BoxShadow>? boxShadow;

  /// A gradient to use when filling the box.
  final Gradient? gradient;

  /// The blend mode applied to the [color] or [gradient] background of the box.
  final BlendMode? backgroundBlendMode;

  /// The shape to fill the background [color], [gradient], and [image] into and
  /// to cast as the [boxShadow].
  final BoxShape shape;

  @override
  EdgeInsets? get padding => border?.dimensions;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    if (other is! BoxDecoration) {
      return false;
    }
    if (other.color != color ||
        other.image != image ||
        other.border != border ||
        other.borderRadius != borderRadius ||
        other.gradient != gradient ||
        other.backgroundBlendMode != backgroundBlendMode ||
        other.shape != shape) {
      return false;
    }
    if ((boxShadow == null) != (other.boxShadow == null)) {
      return false;
    }
    if (boxShadow != null) {
      if (boxShadow!.length != other.boxShadow!.length) {
        return false;
      }
      for (var i = 0; i < boxShadow!.length; i++) {
        if (boxShadow![i] != other.boxShadow![i]) {
          return false;
        }
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    color,
    image,
    border,
    borderRadius,
    boxShadow == null ? null : Object.hashAll(boxShadow!),
    gradient,
    backgroundBlendMode,
    shape,
  );

  @override
  String toString() {
    return 'BoxDecoration('
        '${color != null ? "color: $color, " : ""}'
        '${image != null ? "image: $image, " : ""}'
        '${border != null ? "border: $border, " : ""}'
        '${borderRadius != null ? "borderRadius: $borderRadius, " : ""}'
        '${boxShadow != null ? "boxShadow: $boxShadow, " : ""}'
        '${gradient != null ? "gradient: $gradient, " : ""}'
        '${backgroundBlendMode != null ? "backgroundBlendMode: $backgroundBlendMode, " : ""}'
        'shape: $shape)';
  }
}
