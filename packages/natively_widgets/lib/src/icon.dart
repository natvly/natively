import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'media_query.dart';
import 'native_control.dart';

/// A Unicode glyph in a bundled static font face. Missing resources fail loudly.
class IconData {
  const IconData(
    this.codePoint, {
    this.fontFamily,
    this.fontPackage,
    this.matchTextDirection = false,
  });

  final int codePoint;
  final String? fontFamily;
  final String? fontPackage;
  final bool matchTextDirection;

  String selector(FontWeight? weight) {
    if (fontFamily == null ||
        fontFamily!.isEmpty ||
        codePoint < 0 ||
        codePoint > 0x10ffff ||
        codePoint >= 0xd800 && codePoint <= 0xdfff) {
      throw ArgumentError(
        'IconData requires a bundled font and a Unicode scalar.',
      );
    }
    return jsonEncode([
      fontPackage,
      fontFamily,
      (weight ?? FontWeight.normal).value,
      'normal',
    ]);
  }

  @override
  bool operator ==(Object other) =>
      other is IconData &&
      codePoint == other.codePoint &&
      fontFamily == other.fontFamily &&
      fontPackage == other.fontPackage &&
      matchTextDirection == other.matchTextDirection;

  @override
  int get hashCode =>
      Object.hash(codePoint, fontFamily, fontPackage, matchTextDirection);
}

/// Small admitted catalogue backed by the shipped MaterialIcons font, not substitutes.
abstract final class Icons {
  static const save = IconData(
    0xe550,
    fontFamily: 'MaterialIcons',
    fontPackage: 'natively_widgets',
  );
  static const check = IconData(
    0xe156,
    fontFamily: 'MaterialIcons',
    fontPackage: 'natively_widgets',
  );
  // Pinned Flutter catalogue spelling.
  // ignore: constant_identifier_names
  static const arrow_back = IconData(
    0xe092,
    fontFamily: 'MaterialIcons',
    fontPackage: 'natively_widgets',
    matchTextDirection: true,
  );
}

/// A native glyph leaf, or a logical image role when projected into TextButton.icon.
class Icon extends NativeControl {
  const Icon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
    this.textDirection,
    this.applyTextScaling,
    this.fontWeight,
  });

  final IconData? icon;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  final TextDirection? textDirection;
  final bool? applyTextScaling;
  final FontWeight? fontWeight;

  double resolvedSize(BuildContext? context, [double? buttonSize]) {
    final scale = applyTextScaling == true && context != null
        ? MediaQuery.maybeTextScaleFactorOf(context) ?? 1
        : 1;
    final result = (size ?? buttonSize ?? 24) * scale;
    if (!result.isFinite || result < 0 || result > 4096) {
      throw ArgumentError('Invalid native icon size.');
    }
    return result;
  }

  bool mirrored(BuildContext? context) =>
      icon?.matchTextDirection == true &&
      (textDirection ??
              (context == null ? null : Directionality.maybeOf(context))) ==
          TextDirection.rtl;

  @override
  NativeViewType get viewType => const NativeViewType('UILabel');

  @override
  Map<String, NativeValue> get properties => computeProperties(null);

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final square = resolvedSize(context);

    return {
      if (icon != null && square > 0)
        'fontGlyph': NativeValue.string(
          jsonEncode([icon!.selector(fontWeight), icon!.codePoint, square]),
        ),
      if (mirrored(context)) ...{
        'transform': NativeValue.string(
          Matrix4.diagonal3Values(-1, 1, 1).storage.join(','),
        ),
        'transformAlignment': const NativeValue.string('0.0,0.0'),
      },
      if (color != null) 'textColor': NativeValue.color(color!.value),
      if (semanticLabel != null)
        'semanticsLabel': NativeValue.string(semanticLabel!),
    };
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      SizedBoxLayoutNode(width: size ?? 24, height: size ?? 24);

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    final square = resolvedSize(context);
    (node as SizedBoxLayoutNode).width = square;
    node.height = square;
  }
}
