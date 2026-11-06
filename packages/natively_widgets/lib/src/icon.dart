import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'media_query.dart';
import 'native_control.dart';

part 'icons.g.dart';
part 'sf_symbols.g.dart';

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
    // The shipped Material catalogue has one static face. A different weight
    // would name a missing resource, not request synthetic native bolding.
    if (fontPackage == 'natively_widgets' &&
        fontFamily == 'MaterialIcons' &&
        weight != null &&
        weight != FontWeight.normal) {
      throw UnsupportedError(
        'MaterialIcons has only the bundled regular face (fontWeight 400); '
        'fontWeight ${weight.value} is unavailable. Omit fontWeight or use '
        'FontWeight.normal on Android. Apply SF Symbol weight only on iOS.',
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

/// An Apple system symbol, identified by its SF Symbols name.
///
/// A Natively extension (ADR-0038). Only [SFSymbols] entries exist; each
/// records its introduction version. Unavailable resources fail on the device.
/// UIKit owns native drawing and automatic adaptation. Dart direction selects
/// only an existing curated pair; it cannot uniformly force other names across
/// native button/bar images and label text attachments. Explicit variants retain
/// their native meaning. Apple usage conditions apply independently of admission.
final class SFSymbol {
  const SFSymbol._(
    this.name, {
    required this.introducedIn,
    this.leftToRight,
    this.rightToLeft,
  });

  /// The symbol's SF Symbols name.
  final String name;

  /// The first iOS release containing this symbol, from Apple availability data.
  /// This is descriptive metadata; the native host checks actual availability.
  final String introducedIn;

  /// An existing curated pair selected by Dart for per-icon direction.
  /// Both null means UIKit owns adaptation; the symbol may still be directional.
  final String? leftToRight;
  final String? rightToLeft;

  /// Whether Dart selects an explicit fixed pair, not whether UIKit can adapt it.
  bool get directional => leftToRight != null;

  /// Selects the curated fixed pair, or preserves the name for native adaptation.
  /// Dart direction cannot force a UIKit-owned symbol's form in every container.
  String resolve(TextDirection direction) => !directional
      ? name
      : direction == TextDirection.rtl
      ? rightToLeft!
      : leftToRight!;

  @override
  bool operator ==(Object other) =>
      other is SFSymbol &&
      name == other.name &&
      leftToRight == other.leftToRight &&
      rightToLeft == other.rightToLeft;

  @override
  int get hashCode => Object.hash(name, leftToRight, rightToLeft);
}

/// The resource an icon renders: a font glyph (Android) or a system symbol (iOS).
typedef IconResource = ({IconData? glyph, String? symbol});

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
  }) : sfSymbol = null;

  /// Explicit platform pairing (a Natively extension, ADR-0038): [material] on
  /// Android and [sfSymbol] on iOS. The two selections are independent.
  const Icon.adaptive({
    super.key,
    required IconData material,
    required SFSymbol this.sfSymbol,
    this.size,
    this.color,
    this.semanticLabel,
    this.textDirection,
    this.applyTextScaling,
    this.fontWeight,
  }) : icon = material;

  /// The Material icon; for [Icon.adaptive], the Android selection.
  final IconData? icon;

  /// The iOS selection of [Icon.adaptive]; null for a plain [Icon].
  final SFSymbol? sfSymbol;
  final double? size;
  final Color? color;
  final String? semanticLabel;
  final TextDirection? textDirection;
  final bool? applyTextScaling;
  final FontWeight? fontWeight;

  double resolvedSize(
    BuildContext? context, {
    double? buttonSize,
    double? overrideSize,
  }) {
    final scale = applyTextScaling == true && context != null
        ? MediaQuery.maybeTextScaleFactorOf(context) ?? 1
        : 1;
    final result = (overrideSize ?? size ?? buttonSize ?? 24) * scale;
    if (!result.isFinite || result < 0 || result > 4096) {
      throw ArgumentError('Invalid native icon size.');
    }
    return result;
  }

  /// The one resource-resolution path shared by the [Icon] leaf, standalone
  /// IconButtons and AppBar actions (ADR-0038).
  ///
  /// [host] is the native host's measurement context (null without a host).
  /// iOS renders SF Symbols only: every font-backed [IconData] fails there,
  /// whatever its font. Existing curated pairs resolve to fixed variants;
  /// all other names retain UIKit-owned direction. An icon with no [IconData]
  /// stays an empty square on both
  /// platforms.
  IconResource? resolveResource(
    BuildContext? context,
    ConfiguredButtonMeasurementContext? host,
  ) {
    final platform = host?.platform;
    final symbol = sfSymbol;
    if (symbol != null) {
      if (platform == null) {
        throw StateError(
          'Icon.adaptive needs the native platform context to choose between '
          'its Material icon and its SF Symbol.',
        );
      }
      if (platform == 1) {
        if (host!.mappingVersion < 4) {
          throw UnsupportedError(
            'This iOS host does not support SF Symbol icons: they need native '
            'measurement v6 (mapping version 4), and the host reports mapping '
            'version ${host.mappingVersion}. Update the Natively iOS host.',
          );
        }
        final direction =
            textDirection ??
            (context == null ? null : Directionality.maybeOf(context)) ??
            TextDirection.ltr;
        return (glyph: null, symbol: symbol.resolve(direction));
      }
    }
    final data = icon;
    if (data == null) return null;
    if (platform == 1) throw UnsupportedError(_fontIconOnIos(data));
    return (glyph: data, symbol: null);
  }

  static String _fontIconOnIos(IconData data) {
    final code = '0x${data.codePoint.toRadixString(16)}';
    final builtIn =
        data.fontPackage == 'natively_widgets' &&
        data.fontFamily == 'MaterialIcons';
    final label = builtIn
        ? 'The Material icon $code'
        : 'The font icon $code (font family '
              '${data.fontFamily == null ? 'null' : "'${data.fontFamily}'"})';
    return '$label is font-backed. On iOS, Natively renders icons only as SF '
        'Symbols and does not draw icon fonts. Use Icon.adaptive(material: '
        '..., sfSymbol: ...) with any entry '
        'of SFSymbols. To show glyphs from your own font on iOS, integrate the '
        'font in your app yourself; Natively icons will not load or render it.';
  }

  /// The native host context for this icon. A projected icon (inside a button)
  /// is not itself a native control; it uses its nearest one's root.
  static ConfiguredButtonMeasurementContext? _hostOf(BuildContext? context) {
    Element? element = context is Element ? context : null;
    while (element != null && element is! NativeControlElement) {
      element = element.parent;
    }
    return element is NativeControlElement
        ? element.root.measurementContext
        : null;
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
    final resource = resolveResource(context, _hostOf(context));
    final symbol = resource?.symbol;
    final glyph = resource?.glyph;

    return {
      if (symbol != null && square > 0)
        'systemSymbol': NativeValue.string(
          jsonEncode([symbol, square, (fontWeight ?? FontWeight.normal).value]),
        ),
      if (glyph != null && square > 0)
        'fontGlyph': NativeValue.string(
          jsonEncode([glyph.selector(fontWeight), glyph.codePoint, square]),
        ),
      // Curated pairs are selected; other symbols retain UIKit adaptation.
      // Only Material glyphs use Natively mirroring.
      if (glyph != null && mirrored(context)) ...{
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
  NativeControlElement createElement() => _IconElement(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _IconLayoutNode(root.measurementService);

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    final pointSize = resolvedSize(context);
    final symbol = resolveResource(context, root.measurementContext)?.symbol;
    final request = symbol == null || pointSize == 0
        ? null
        : SystemSymbolMeasurementRequest(
            context: root.measurementContext!,
            name: symbol,
            pointSize: pointSize,
            weight: fontWeight ?? FontWeight.normal,
          );
    (node as _IconLayoutNode).configure(request, pointSize);
  }
}

class _IconElement extends NativeControlElement {
  _IconElement(Icon super.widget);

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) {
    markNeedsBuild();
  }
}

/// Retains one layout identity across empty, Android glyph and iOS symbol icons.
/// Only a symbol queries native intrinsic bounds; Dart applies all constraints.
class _IconLayoutNode extends LayoutNode {
  _IconLayoutNode(this.service);

  final IntrinsicMeasurementService? service;
  SystemSymbolMeasurementRequest? _request;
  double _square = 24;

  void configure(SystemSymbolMeasurementRequest? request, double square) {
    request?.validate();
    if (_request == request && _square == square) return;
    _request = request;
    _square = square;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final request = _request;
    var natural = Size(_square, _square);
    if (request != null) {
      final measurement = service;
      if (measurement == null) {
        throw StateError('A system symbol needs native intrinsic measurement.');
      }
      natural = measurement.measureSymbol(request).size;
      if (!natural.width.isFinite ||
          natural.width < 0 ||
          !natural.height.isFinite ||
          natural.height < 0) {
        throw StateError('Invalid native system-symbol bounds.');
      }
    }
    // Layout offsets drift by a few ULPs; only a real shortfall is rejected.
    const tolerance = 1e-9;
    if (request != null &&
        (natural.width > constraints!.maxWidth + tolerance ||
            natural.height > constraints!.maxHeight + tolerance)) {
      throw StateError(
        'SF Symbol ${request.name} needs native bounds $natural at its '
        'requested point size, but parent constraints are $constraints. '
        'Allow its natural bounds or explicitly choose a smaller Icon.size.',
      );
    }
    size = constraints!.constrain(natural);
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}
