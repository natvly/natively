import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'native_theme.dart';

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

  /// Unicode scalar in the bundled font; invalid scalar values fail at resolution.
  final int codePoint;

  /// Bundled static font family. A missing/empty family cannot resolve a glyph.
  final String? fontFamily;

  /// Package owning the font asset, or null for an application font.
  final String? fontPackage;

  /// Whether Android mirrors the glyph for RTL; defaults false. UIKit uses the
  /// explicit SF Symbol mapping supplied to Icon.adaptive instead.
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

  /// RTL half of the curated pair, or null when UIKit owns symbol adaptation.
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

// Native leaves and decorative list projections share the same semantic tint.
Color? plainIconThemeColor(BuildContext? context) =>
    context != null && context.getInheritedWidgetOfExactType<Theme>() != null
    ? Theme.colorSchemeOf(context)?.onSurface
    : null;

typedef IconResource = ({IconData? glyph, String? symbol});

/// A native glyph leaf, or a logical image role when projected into TextButton.icon.
class Icon extends NativeControl {
  /// Creates an Android font-glyph icon. Use [Icon.adaptive] to pair a glyph
  /// with an SF Symbol for iOS. Null supplies an empty icon.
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

  /// Preferred square glyph size; null uses enclosing button defaults or 24.
  /// Must resolve to a finite value between 0 and 4096 logical units.
  final double? size;

  /// Explicit glyph tint; null retains applicable component/theme/native color.
  final Color? color;

  /// Accessibility label for a standalone icon. A containing native button owns
  /// activation and its single accessible control rather than a second icon stop.
  final String? semanticLabel;

  /// Direction override, otherwise ambient Directionality. This selects admitted
  /// mirrored font/curated symbol variants, not universal SF Symbol mirroring.
  final TextDirection? textDirection;

  /// Applies ambient text scaling only when true; null and false keep scale 1.
  final bool? applyTextScaling;

  /// Native symbol/font weight request. MaterialIcons has only its bundled
  /// regular face; a non-normal weight fails rather than synthesizing bold.
  final FontWeight? fontWeight;

  static ComposedIconHost? _composedHost(BuildContext? context) {
    for (
      Element? current = context is Element ? context : null;
      current != null;
      current = current.parent
    ) {
      if (current case final ComposedIconHost owner) return owner;

      // A separate native projection cannot inherit a button's glyph defaults.
      if (current is NativeControlRootElement ||
          current is NativeHostElement && current.isPresentationRoot) {
        return null;
      }
    }
    return null;
  }

  double _textScale(BuildContext? context) =>
      applyTextScaling == true && context != null
      ? MediaQuery.maybeTextScaleFactorOf(context) ?? 1
      : 1;

  double resolvedSize(
    BuildContext? context, {
    double? buttonSize,
    double? overrideSize,
  }) {
    final scale = _textScale(context);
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
    final host = _composedHost(context);
    final defaults = host?.iconDefaults;
    final pointSize = size ?? defaults?.size;
    final nativeSize = defaults != null && pointSize == null;
    final tint =
        color ??
        defaults?.color ??
        (host == null ? plainIconThemeColor(context) : null);
    final nativeTint = defaults != null && tint == null;
    final weight = fontWeight ?? defaults?.weight ?? FontWeight.normal;
    final square = resolvedSize(context, buttonSize: defaults?.size);
    final resource = resolveResource(context, _hostOf(context));
    final symbol = resource?.symbol;
    final glyph = resource?.glyph;

    return {
      if (resource != null && (nativeSize || (nativeTint && square > 0)))
        'hostedButtonGlyph': NativeValue.string(
          jsonEncode([
            symbol,
            glyph?.selector(weight),
            glyph?.codePoint,
            weight.value,
            nativeSize ? null : square,
            nativeSize ? _textScale(context) : 1,
            nativeTint,
          ]),
        ),
      if (symbol != null && square > 0 && !nativeSize && !nativeTint)
        'systemSymbol': NativeValue.string(
          jsonEncode([symbol, square, weight.value]),
        ),
      if (glyph != null && square > 0 && !nativeSize && !nativeTint)
        'fontGlyph': NativeValue.string(
          jsonEncode([glyph.selector(weight), glyph.codePoint, square]),
        ),
      // Curated pairs are selected; other symbols retain UIKit adaptation.
      // Only Material glyphs use Natively mirroring.
      if (glyph != null && mirrored(context)) ...{
        'transform': NativeValue.string(
          Matrix4.diagonal3Values(-1, 1, 1).storage.join(','),
        ),
        'transformAlignment': const NativeValue.string('0.0,0.0'),
      },
      if (tint != null) 'textColor': NativeValue.color(tint.value),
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
    final host = _composedHost(context);
    final defaults = host?.iconDefaults;
    final resource = resolveResource(context, root.measurementContext);
    final weight = fontWeight ?? defaults?.weight ?? FontWeight.normal;
    final layout = node as _IconLayoutNode;
    if (defaults != null &&
        size == null &&
        defaults.size == null &&
        resource != null) {
      layout.configure(
        null,
        0,
        composedFit: (
          host: host!,
          revision: host.fitRevision,
          resource: resource,
          weight: weight,
          scale: _textScale(context),
        ),
      );
      return;
    }

    final pointSize = resolvedSize(context, buttonSize: defaults?.size);
    final symbol = resource?.symbol;
    final request = symbol == null || pointSize == 0
        ? null
        : SystemSymbolMeasurementRequest(
            context: root.measurementContext!,
            name: symbol,
            pointSize: pointSize,
            weight: weight,
          );
    layout.configure(request, pointSize);
  }
}

/// Internal bridge used only by the passive configured-button subtree root.
abstract interface class ComposedIconHost {
  ({double? size, Color? color, FontWeight? weight})? get iconDefaults;

  Object? get fitRevision;

  Size fitGlyph(IconResource resource, FontWeight weight, double scale);
}

typedef _ComposedIconFit = ({
  ComposedIconHost host,
  Object? revision,
  IconResource resource,
  FontWeight weight,
  double scale,
});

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
  _ComposedIconFit? _composedFit;

  @override
  LayoutNode? copyIsolatedLeaf() =>
      _composedFit == null ? IsolatedResolvedLeaf(this) : null;

  void configure(
    SystemSymbolMeasurementRequest? request,
    double square, {
    _ComposedIconFit? composedFit,
  }) {
    request?.validate();
    if (_request == request &&
        _square == square &&
        _composedFit == composedFit) {
      return;
    }
    _composedFit = composedFit;
    _request = request;
    _square = square;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final request = _request;
    final fit = _composedFit;
    var natural = fit == null
        ? Size(_square, _square)
        : fit.host.fitGlyph(fit.resource, fit.weight, fit.scale);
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
