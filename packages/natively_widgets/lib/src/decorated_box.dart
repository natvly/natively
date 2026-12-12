import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart'
    show ColorDescription;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'box_shadow.dart';
import 'color_resolution.dart';
import 'decoration.dart';
import 'decoration_image.dart';
import 'gradients.dart' show encodeGradientColors;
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

    return _properties(context);
  }

  @override
  Map<String, NativeValue> get properties => _properties(null);

  Map<String, NativeValue> _properties(BuildContext? context) {
    final map = <String, NativeValue>{};
    final d = decoration;
    if (d is BoxDecoration) {
      validateBackgroundBlendMode(d.backgroundBlendMode);
      if (d.color != null) {
        map['backgroundColor'] = NativeValue.fromColor(d.color!);
      }
      if (d.border != null) {
        final b = d.border!;
        if (b.isUniform) {
          map['borderWidth'] = NativeDoubleValue(b.top.width);
          map['borderColor'] = NativeValue.fromColor(b.top.color);
          map['borderStyle'] = NativeIntValue(b.top.style.index);
        } else {
          final sides = [b.top, b.right, b.bottom, b.left];
          final colors = sides
              .map((side) => projectColorForHost(side.color, context))
              .toList();
          map['borders'] = NativeStringValue(
            colors.every((color) => color.isLegacyColor)
                ? [
                    for (var i = 0; i < sides.length; i++)
                      '${sides[i].width},${colors[i].toARGB32()},${sides[i].style.index}',
                  ].join(';')
                : jsonEncode([
                    1,
                    [
                      for (var i = 0; i < sides.length; i++)
                        [
                          sides[i].width,
                          colors[i].toColorRecord(),
                          sides[i].style.index,
                        ],
                    ],
                  ]),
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
        map['gradientColors'] = NativeStringValue(
          encodeGradientColors(
            g.colors
                .map((color) => projectColorForHost(color, context))
                .toList(),
          ),
        );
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
        final shadows = d.boxShadow!;
        final colors = shadows
            .map((shadow) => projectColorForHost(shadow.color, context))
            .toList();
        final rows = [
          for (var i = 0; i < shadows.length; i++)
            [
              colors[i].toColorRecord(),
              shadows[i].offset.dx,
              shadows[i].offset.dy,
              shadows[i].blurRadius,
              shadows[i].spreadRadius,
              shadows[i].blurStyle.index,
            ],
        ];
        map['shadows'] = NativeStringValue(
          colors.every((color) => color.isLegacyColor)
              ? rows.map((row) => row.join(',')).join(';')
              : jsonEncode([1, rows]),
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
