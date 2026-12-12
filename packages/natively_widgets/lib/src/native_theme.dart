import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';

import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'app_bar_theme.dart';
import 'color_scheme.dart';
import 'divider_theme.dart';
import 'icon_button_theme.dart';
import 'label_button_themes.dart';
import 'navigation/navigation_bar_theme_data.dart';
import 'text_button_theme.dart';
import 'text_style.dart';

/// Chooses an application palette; does not override native system appearance.
enum ThemeMode {
  /// Selects the palette using ambient platform brightness.
  system,

  /// Selects the light application palette without changing system appearance.
  light,

  /// Selects darkTheme, falling back to theme in NativeApp.
  dark,
}

enum _ThemeAspect {
  brightness,
  backgroundColor,
  accentColor,
  textStyle,
  textButtonTheme,
  filledButtonTheme,
  outlinedButtonTheme,
  elevatedButtonTheme,
  iconButtonTheme,
  navigationBarTheme,
  appBarTheme,
  dividerTheme,
  groupedListTheme,
  colorScheme,
}

/// Canvas styling for a list with native grouped presentation.
final class GroupedListThemeData {
  const GroupedListThemeData({this.backgroundColor});

  /// Paint behind sections and rows. Null uses the page or platform surface.
  final Color? backgroundColor;

  GroupedListThemeData copyWith({Color? backgroundColor}) {
    return GroupedListThemeData(
      backgroundColor: backgroundColor ?? this.backgroundColor,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GroupedListThemeData && other.backgroundColor == backgroundColor;

  @override
  int get hashCode => backgroundColor.hashCode;
}

/// Experimental native theme values with per-control semantic color mapping.
/// Null tokens preserve the existing native defaults and font metric contract.
final class ThemeData {
  /// Creates theme values for the specified [brightness].
  ///
  /// Set [useSystemColors] to opt a NativeApp theme into Android system colors.
  /// The default is false. See [useSystemColors] for platform behavior.
  const ThemeData({
    required this.brightness,
    this.backgroundColor,
    this.accentColor,
    this.textStyle,
    this.textButtonTheme = const TextButtonThemeData(),
    this.filledButtonTheme = const FilledButtonThemeData(),
    this.outlinedButtonTheme = const OutlinedButtonThemeData(),
    this.elevatedButtonTheme = const ElevatedButtonThemeData(),
    this.iconButtonTheme = const IconButtonThemeData(),
    this.navigationBarTheme = const NavigationBarThemeData(),
    this.appBarTheme = const AppBarThemeData(),
    this.dividerTheme = const DividerThemeData(),
    GroupedListThemeData? groupedListTheme,
    this.colorScheme,
    bool? useSystemColors,
    // Keep the named argument independent of the private backing field.
    // ignore: prefer_initializing_formals
  }) : _groupedListTheme = groupedListTheme,
       useSystemColors = useSystemColors ?? false;

  /// Required palette brightness; must match colorScheme.brightness when a scheme is supplied.
  final Brightness brightness;

  /// Optional surface override; null lets each consumer use its semantic or native default.
  final Color? backgroundColor;

  /// Optional native accent override; null preserves the semantic scheme/native accent.
  final Color? accentColor;

  /// Optional inherited text tokens; native controls retain their admitted metric/typography contract.
  final TextStyle? textStyle;

  /// Application fallback for text-button component themes; defaults to empty style data.
  final TextButtonThemeData textButtonTheme;

  /// Application fallback for filled-button component themes, including tonal.
  final FilledButtonThemeData filledButtonTheme;

  /// Application fallback for outlined-button component themes.
  final OutlinedButtonThemeData outlinedButtonTheme;

  /// Application fallback for elevated-button component themes.
  final ElevatedButtonThemeData elevatedButtonTheme;

  /// Application fallback for icon-button component themes; defaults to empty style data.
  final IconButtonThemeData iconButtonTheme;

  /// Application defaults for standalone and paired navigation bars.
  final NavigationBarThemeData navigationBarTheme;

  /// Application defaults for native AppBars. A nearer AppBarTheme can replace them.
  final AppBarThemeData appBarTheme;

  /// Application defaults for horizontal and vertical dividers.
  final DividerThemeData dividerTheme;

  final GroupedListThemeData? _groupedListTheme;

  /// Canvas style supplied by this palette. An omitted component can inherit
  /// from an outer Theme. Supply an empty value to clear that component.
  GroupedListThemeData get groupedListTheme =>
      _groupedListTheme ?? const GroupedListThemeData();

  /// Optional semantic palette. Only documented native consumers use its roles; null removes it.
  final ColorScheme? colorScheme;

  /// Whether the selected NativeApp theme uses Android system colors.
  ///
  /// Defaults to false. Set this on each NativeApp light or dark theme that
  /// should opt in. The app's theme mode still selects brightness independently.
  ///
  /// On Android 12 or later, a supported device and current host can supply
  /// the dynamic system palette. It becomes [colorScheme] in [Theme.of] and
  /// supplies defaults to mapped native controls. Explicit values such as
  /// [backgroundColor], [accentColor], and supported component color overrides
  /// retain precedence.
  ///
  /// On iOS this flag has no effect. iOS, unsupported Android devices, and
  /// older native hosts keep the supplied [colorScheme] or the ordinary
  /// defaults if the scheme is omitted.
  ///
  /// Generated Android activities handle palette overlay updates in place
  /// where Android supports it. For an existing activity, compile with SDK
  /// 36 or newer, add `assetsPaths` to its manifest `android:configChanges`,
  /// keep forwarding configuration changes to the native host, and rebuild.
  /// Android can recreate the activity on older OS versions.
  final bool useSystemColors;

  /// Null arguments retain their tokens. Construct fresh data to remove tokens.
  ThemeData copyWith({
    Brightness? brightness,
    Color? backgroundColor,
    Color? accentColor,
    TextStyle? textStyle,
    TextButtonThemeData? textButtonTheme,
    FilledButtonThemeData? filledButtonTheme,
    OutlinedButtonThemeData? outlinedButtonTheme,
    ElevatedButtonThemeData? elevatedButtonTheme,
    IconButtonThemeData? iconButtonTheme,
    NavigationBarThemeData? navigationBarTheme,
    AppBarThemeData? appBarTheme,
    DividerThemeData? dividerTheme,
    GroupedListThemeData? groupedListTheme,
    ColorScheme? colorScheme,
    bool? useSystemColors,
  }) => ThemeData(
    brightness: brightness ?? this.brightness,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    accentColor: accentColor ?? this.accentColor,
    textStyle: textStyle ?? this.textStyle,
    textButtonTheme: textButtonTheme ?? this.textButtonTheme,
    filledButtonTheme: filledButtonTheme ?? this.filledButtonTheme,
    outlinedButtonTheme: outlinedButtonTheme ?? this.outlinedButtonTheme,
    elevatedButtonTheme: elevatedButtonTheme ?? this.elevatedButtonTheme,
    iconButtonTheme: iconButtonTheme ?? this.iconButtonTheme,
    navigationBarTheme: navigationBarTheme ?? this.navigationBarTheme,
    appBarTheme: appBarTheme ?? this.appBarTheme,
    dividerTheme: dividerTheme ?? this.dividerTheme,
    groupedListTheme: groupedListTheme ?? _groupedListTheme,
    colorScheme: colorScheme ?? this.colorScheme,
    useSystemColors: useSystemColors ?? this.useSystemColors,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThemeData &&
          other.brightness == brightness &&
          other.backgroundColor == backgroundColor &&
          other.accentColor == accentColor &&
          other.textStyle == textStyle &&
          other.textButtonTheme == textButtonTheme &&
          other.filledButtonTheme == filledButtonTheme &&
          other.outlinedButtonTheme == outlinedButtonTheme &&
          other.elevatedButtonTheme == elevatedButtonTheme &&
          other.iconButtonTheme == iconButtonTheme &&
          other.navigationBarTheme == navigationBarTheme &&
          other.appBarTheme == appBarTheme &&
          other.dividerTheme == dividerTheme &&
          other._groupedListTheme == _groupedListTheme &&
          other.colorScheme == colorScheme &&
          other.useSystemColors == useSystemColors;

  @override
  int get hashCode => Object.hash(
    brightness,
    backgroundColor,
    accentColor,
    textStyle,
    textButtonTheme,
    filledButtonTheme,
    outlinedButtonTheme,
    elevatedButtonTheme,
    iconButtonTheme,
    navigationBarTheme,
    appBarTheme,
    dividerTheme,
    _groupedListTheme,
    colorScheme,
    useSystemColors,
  );
}

/// Virtual inherited scope. Local data supplies the palette.
/// Explicit component values take precedence over semantic color defaults.
final class Theme extends InheritedModel<Object> {
  const Theme({super.key, required this.data, required super.child});

  /// Local palette. An omitted grouped-list component can inherit separately.
  final ThemeData data;

  void _validate() {
    if (data.colorScheme != null &&
        data.colorScheme!.brightness != data.brightness) {
      throw ArgumentError('ThemeData brightness must match its ColorScheme.');
    }
  }

  @override
  InheritedModelElement<Object> createElement() {
    _validate();
    return super.createElement();
  }

  /// Subscribes to all tokens in the nearest theme.
  static ThemeData of(BuildContext context) => _lookup(context);

  /// Reads brightness and subscribes only to that theme aspect. Requires a Theme ancestor.
  static Brightness brightnessOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.brightness).brightness;

  /// Reads the optional background token with a granular dependency. Requires a Theme ancestor.
  static Color? backgroundColorOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.backgroundColor).backgroundColor;

  /// Reads the optional accent token with a granular dependency. Requires a Theme ancestor.
  static Color? accentColorOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.accentColor).accentColor;

  /// Reads inherited text tokens with a granular dependency. Requires a Theme ancestor.
  static TextStyle? textStyleOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.textStyle).textStyle;

  /// Reads text-button theme data with a granular dependency. Requires a Theme ancestor.
  static TextButtonThemeData textButtonThemeOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.textButtonTheme).textButtonTheme;

  /// Reads the filled-button theme with a granular dependency.
  static FilledButtonThemeData filledButtonThemeOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.filledButtonTheme).filledButtonTheme;

  /// Reads the outlined-button theme with a granular dependency.
  static OutlinedButtonThemeData outlinedButtonThemeOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.outlinedButtonTheme).outlinedButtonTheme;

  /// Reads the elevated-button theme with a granular dependency.
  static ElevatedButtonThemeData elevatedButtonThemeOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.elevatedButtonTheme).elevatedButtonTheme;

  /// Reads the optional scheme with a granular dependency. Requires a Theme ancestor.
  static ColorScheme? colorSchemeOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.colorScheme).colorScheme;

  /// Reads icon-button theme data with a granular dependency. Requires a Theme ancestor.
  static IconButtonThemeData iconButtonThemeOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.iconButtonTheme).iconButtonTheme;

  static ThemeData _lookup(BuildContext context, [_ThemeAspect? aspect]) {
    final theme = InheritedModel.inheritFrom<Theme>(context, aspect: aspect);
    assert(theme != null, 'No Theme ancestor found for $context.');
    return theme!.data;
  }

  @override
  bool isSupportedAspect(Object aspect) =>
      aspect != _ThemeAspect.groupedListTheme || data._groupedListTheme != null;

  @override
  bool updateShouldNotify(Theme oldWidget) {
    _validate();
    return data != oldWidget.data;
  }

  @override
  bool updateShouldNotifyDependent(Theme oldWidget, Set<Object> dependencies) =>
      dependencies.any(
        (aspect) => switch (aspect) {
          _ThemeAspect.brightness =>
            data.brightness != oldWidget.data.brightness,
          _ThemeAspect.backgroundColor =>
            data.backgroundColor != oldWidget.data.backgroundColor,
          _ThemeAspect.accentColor =>
            data.accentColor != oldWidget.data.accentColor,
          _ThemeAspect.textStyle => data.textStyle != oldWidget.data.textStyle,
          _ThemeAspect.textButtonTheme =>
            data.textButtonTheme != oldWidget.data.textButtonTheme,
          _ThemeAspect.filledButtonTheme =>
            data.filledButtonTheme != oldWidget.data.filledButtonTheme,
          _ThemeAspect.outlinedButtonTheme =>
            data.outlinedButtonTheme != oldWidget.data.outlinedButtonTheme,
          _ThemeAspect.elevatedButtonTheme =>
            data.elevatedButtonTheme != oldWidget.data.elevatedButtonTheme,
          _ThemeAspect.iconButtonTheme =>
            data.iconButtonTheme != oldWidget.data.iconButtonTheme,
          _ThemeAspect.navigationBarTheme =>
            data.navigationBarTheme != oldWidget.data.navigationBarTheme,
          _ThemeAspect.appBarTheme =>
            data.appBarTheme != oldWidget.data.appBarTheme,
          _ThemeAspect.dividerTheme =>
            data.dividerTheme != oldWidget.data.dividerTheme,
          _ThemeAspect.groupedListTheme =>
            data._groupedListTheme != oldWidget.data._groupedListTheme,
          _ThemeAspect.colorScheme =>
            data.colorScheme != oldWidget.data.colorScheme,
          _ => false,
        },
      );
}

/// The nearest explicitly painted Scaffold surface for its content.
class ScaffoldSurfaceScope extends InheritedWidget {
  const ScaffoldSurfaceScope({
    required this.explicitColor,
    required this.paintedColor,
    required super.child,
  });

  final Color? explicitColor;
  final Color? paintedColor;

  static ScaffoldSurfaceScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ScaffoldSurfaceScope>();

  @override
  bool updateShouldNotify(ScaffoldSurfaceScope oldWidget) =>
      explicitColor != oldWidget.explicitColor ||
      paintedColor != oldWidget.paintedColor;
}

Color? themedPageSurfaceOf(BuildContext context) {
  if (context.getInheritedWidgetOfExactType<Theme>() == null) return null;
  return Theme.backgroundColorOf(context) ??
      Theme.colorSchemeOf(context)?.surface;
}

Color? groupedListBackgroundOf(BuildContext context) {
  final theme = InheritedModel.inheritFrom<Theme>(
    context,
    aspect: _ThemeAspect.groupedListTheme,
  );
  final component = theme?.data.groupedListTheme.backgroundColor;
  if (component != null) return component;

  final scaffold = ScaffoldSurfaceScope.maybeOf(context);
  final surface = scaffold?.explicitColor ?? themedPageSurfaceOf(context);
  if (surface != null &&
      surface.alpha < 255 &&
      surface == scaffold?.paintedColor) {
    // The Scaffold already composites this fill with its own backdrop.
    return const Color(0x00000000);
  }
  return surface;
}

AppBarThemeData appBarThemeOf(BuildContext context) {
  final application = InheritedModel.inheritFrom<Theme>(
    context,
    aspect: _ThemeAspect.appBarTheme,
  );
  return application?.data.appBarTheme ?? const AppBarThemeData();
}

DividerThemeData dividerThemeOf(BuildContext context) {
  final theme = InheritedModel.inheritFrom<Theme>(
    context,
    aspect: _ThemeAspect.dividerTheme,
  );
  return theme?.data.dividerTheme ?? const DividerThemeData();
}

Color dividerDefaultColorOf(BuildContext context) {
  final scheme = InheritedModel.inheritFrom<Theme>(
    context,
    aspect: _ThemeAspect.colorScheme,
  )?.data.colorScheme;
  if (scheme != null) return scheme.outlineVariant;

  final brightness = InheritedModel.inheritFrom<Theme>(
    context,
    aspect: _ThemeAspect.brightness,
  )?.data.brightness;
  return switch (brightness) {
    Brightness.dark => const Color(0xff49454f),
    _ => const Color(0xffcac4d0),
  };
}

NavigationBarThemeData navigationBarThemeOf(BuildContext context) {
  final application = InheritedModel.inheritFrom<Theme>(
    context,
    aspect: _ThemeAspect.navigationBarTheme,
  );
  return application?.data.navigationBarTheme ?? const NavigationBarThemeData();
}

/// Internal canonical projection; intentionally absent from the public barrel.
/// Colors are paint inputs and never part of an intrinsic measurement request.
Map<String, NativeValue> nativeThemeProperties(
  BuildContext context,
  ConfiguredButtonMeasurementContext? host,
) {
  if (context.getInheritedWidgetOfExactType<Theme>() == null) return const {};
  final scheme = Theme.colorSchemeOf(context);
  final accent = Theme.accentColorOf(context);
  if (scheme == null && accent == null) return const {};
  requireNativeThemeCapability(host);
  final surface = Theme.backgroundColorOf(context) ?? scheme?.surface;
  final roles = scheme == null
      ? null
      : <String, int>{
          'primary': scheme.primary.value,
          'onPrimary': scheme.onPrimary.value,
          'primaryContainer': scheme.primaryContainer.value,
          'onPrimaryContainer': scheme.onPrimaryContainer.value,
          'primaryFixed': scheme.primaryFixed.value,
          'primaryFixedDim': scheme.primaryFixedDim.value,
          'onPrimaryFixed': scheme.onPrimaryFixed.value,
          'onPrimaryFixedVariant': scheme.onPrimaryFixedVariant.value,
          'secondary': scheme.secondary.value,
          'onSecondary': scheme.onSecondary.value,
          'secondaryContainer': scheme.secondaryContainer.value,
          'onSecondaryContainer': scheme.onSecondaryContainer.value,
          'secondaryFixed': scheme.secondaryFixed.value,
          'secondaryFixedDim': scheme.secondaryFixedDim.value,
          'onSecondaryFixed': scheme.onSecondaryFixed.value,
          'onSecondaryFixedVariant': scheme.onSecondaryFixedVariant.value,
          'tertiary': scheme.tertiary.value,
          'onTertiary': scheme.onTertiary.value,
          'tertiaryContainer': scheme.tertiaryContainer.value,
          'onTertiaryContainer': scheme.onTertiaryContainer.value,
          'tertiaryFixed': scheme.tertiaryFixed.value,
          'tertiaryFixedDim': scheme.tertiaryFixedDim.value,
          'onTertiaryFixed': scheme.onTertiaryFixed.value,
          'onTertiaryFixedVariant': scheme.onTertiaryFixedVariant.value,
          'error': scheme.error.value,
          'onError': scheme.onError.value,
          'errorContainer': scheme.errorContainer.value,
          'onErrorContainer': scheme.onErrorContainer.value,
          'surface': scheme.surface.value,
          'onSurface': scheme.onSurface.value,
          'surfaceDim': scheme.surfaceDim.value,
          'surfaceBright': scheme.surfaceBright.value,
          'surfaceContainerLowest': scheme.surfaceContainerLowest.value,
          'surfaceContainerLow': scheme.surfaceContainerLow.value,
          'surfaceContainer': scheme.surfaceContainer.value,
          'surfaceContainerHigh': scheme.surfaceContainerHigh.value,
          'surfaceContainerHighest': scheme.surfaceContainerHighest.value,
          'onSurfaceVariant': scheme.onSurfaceVariant.value,
          'outline': scheme.outline.value,
          'outlineVariant': scheme.outlineVariant.value,
          'shadow': scheme.shadow.value,
          'scrim': scheme.scrim.value,
          'inverseSurface': scheme.inverseSurface.value,
          'onInverseSurface': scheme.onInverseSurface.value,
          'inversePrimary': scheme.inversePrimary.value,
          'surfaceTint': scheme.surfaceTint.value,
        };
  for (final value in [
    if (accent != null) accent.value,
    if (surface != null) surface.value,
    ...?roles?.values,
  ]) {
    if (value < 0 || value > 0xffffffff) {
      throw ArgumentError.value(
        value,
        'color',
        'Expected unsigned 32-bit ARGB.',
      );
    }
  }
  return {
    'nativeTheme': NativeValue.string(
      jsonEncode([
        1,
        Theme.brightnessOf(context) == Brightness.dark ? 0 : 1,
        accent?.value,
        roles,
        if (surface != null) surface.value,
      ]),
    ),
  };
}

void requireNativeThemeCapability(ConfiguredButtonMeasurementContext? host) {
  if (host?.nativeThemeVersion != 1) {
    throw UnsupportedError(
      'Semantic themes and selected destination icons require native theme capability 1. Rebuild the native host.',
    );
  }
}
