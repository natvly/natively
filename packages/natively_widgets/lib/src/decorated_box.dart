import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'box_shadow.dart';
import 'decoration.dart';
import 'decoration_image.dart';

import 'native_control.dart';

/// A widget that paints a [Decoration] either before or after its child paints.
class DecoratedBox extends NativeControl {
  /// Creates a widget that paints a [Decoration].
  const DecoratedBox({
    super.key,
    required this.decoration,
    this.position = DecorationPosition.background,
    super.child,
  });

  /// What decoration to paint.
  final Decoration decoration;

  /// Whether to paint the box decoration behind or in front of the child.
  final DecorationPosition position;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final image = decoration is BoxDecoration
        ? (decoration as BoxDecoration).image
        : null;
    if (image?.centerSlice != null) {
      image!.validateSupported();
      final root = context is NativeControlElement ? context.root : null;
      if (root?.measurementContext?.decorationImageStretchVersion != 1) {
        throw UnsupportedError(
          'DecorationImage.centerSlice requires native stretch capability 1; '
          'rebuild the native host.',
        );
      }
    }

    return properties;
  }

  @override
  Map<String, NativeValue> get properties {
    final map = <String, NativeValue>{};
    final d = decoration;
    if (d is BoxDecoration) {
      validateBackgroundBlendMode(d.backgroundBlendMode);
      if (d.color != null) {
        map['backgroundColor'] = NativeColorValue(d.color!.value);
      }
      if (d.border != null) {
        final b = d.border!;
        if (b.isUniform) {
          map['borderWidth'] = NativeDoubleValue(b.top.width);
          map['borderColor'] = NativeColorValue(b.top.color.value);
          map['borderStyle'] = NativeIntValue(b.top.style.index);
        } else {
          map['borders'] = NativeStringValue(
            '${b.top.width},${b.top.color.value},${b.top.style.index};'
            '${b.right.width},${b.right.color.value},${b.right.style.index};'
            '${b.bottom.width},${b.bottom.color.value},${b.bottom.style.index};'
            '${b.left.width},${b.left.color.value},${b.left.style.index}',
          );
        }
      }
      if (d.borderRadius != null) {
        final br = d.borderRadius!;
        if (br.isCircular) {
          map['borderRadius'] = NativeDoubleValue(br.topLeft.x);
        } else {
          map['borderRadiusCorners'] = NativeStringValue(
            '${br.topLeft.x},${br.topLeft.y},'
            '${br.topRight.x},${br.topRight.y},'
            '${br.bottomRight.x},${br.bottomRight.y},'
            '${br.bottomLeft.x},${br.bottomLeft.y}',
          );
        }
      }
      if (d.shape == BoxShape.circle) {
        map['shape'] = NativeIntValue(BoxShape.circle.index);
      }
      if (d.gradient != null) {
        final g = d.gradient!;
        map['gradientType'] = NativeStringValue(g.wireDescriptor);
        map['gradientColors'] = NativeStringValue(g.colorsWireString);
        map['gradientStops'] = NativeStringValue(g.stopsWireString);
      }
      if (d.boxShadow != null && d.boxShadow!.isNotEmpty) {
        if (d.boxShadow!.any(
          (shadow) => shadow.blurStyle != BlurStyle.normal,
        )) {
          throw UnsupportedError(
            'BoxShadow blur styles other than BlurStyle.normal are not supported '
            'in Phase 9 because iOS does not provide an equivalent rendering path.',
          );
        }
        map['shadows'] = NativeStringValue(
          d.boxShadow!.map((s) => s.toWireString()).join(';'),
        );
      }
      if (d.image != null) {
        final img = d.image!;
        img.validateSupported();
        map['imageUri'] = NativeStringValue(img.image.wireUri);
        map['imageScale'] = NativeDoubleValue(img.image.scale);
        // Flutter paints a DecorationImage without a centre slice using
        // BoxFit.scaleDown when fit is omitted.
        map['imageFit'] = NativeIntValue(
          (img.fit ??
                  (img.centerSlice == null ? BoxFit.scaleDown : BoxFit.fill))
              .index,
        );
        final slice = img.centerSlice;
        if (slice != null) {
          map['imageCenterSlice'] = NativeStringValue(
            '${slice.left},${slice.top},${slice.right},${slice.bottom}',
          );
        }
        map['imageRepeat'] = NativeIntValue(img.repeat.index);
        map['imageOpacity'] = NativeDoubleValue(img.opacity);
        map['imageAlignment'] = NativeStringValue(
          '${img.alignment.x},${img.alignment.y}',
        );
      }
      if (position == DecorationPosition.foreground) {
        map['isForeground'] = const NativeBoolValue(true);
      }
    }
    return map;
  }
}
