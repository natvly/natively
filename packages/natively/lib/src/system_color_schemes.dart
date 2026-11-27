import 'dart:convert';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_widgets/natively_widgets.dart';

typedef SystemColorSchemes = ({ColorScheme light, ColorScheme dark});

/// The application session's platform palette, shared by all route scopes.
final class SystemColorScope extends InheritedWidget {
  const SystemColorScope(this.schemes, {required super.child});

  final SystemColorSchemes? schemes;

  static ColorScheme? schemeOf(BuildContext context, Brightness brightness) {
    final value = context
        .dependOnInheritedWidgetOfExactType<SystemColorScope>()
        ?.schemes;
    return brightness == Brightness.dark ? value?.dark : value?.light;
  }

  @override
  bool updateShouldNotify(SystemColorScope oldWidget) =>
      schemes != oldWidget.schemes;
}

SystemColorSchemes? decodeSystemColorSchemes(String? payload) {
  if (payload == null) return null;
  final value = jsonDecode(payload);
  if (value is! Map<String, dynamic> ||
      value.length != 3 ||
      value['version'] != 1) {
    throw const FormatException('Invalid Android system color schemes header.');
  }

  return (
    light: _decodeScheme(value['light'], Brightness.light),
    dark: _decodeScheme(value['dark'], Brightness.dark),
  );
}

ColorScheme _decodeScheme(Object? value, Brightness brightness) {
  if (value is! Map<String, dynamic> || value.length != 46) {
    throw const FormatException(
      'Android system color scheme must have 46 roles.',
    );
  }
  Color role(String name) {
    final argb = value[name];
    if (argb is! int || argb < 0 || argb > 0xffffffff) {
      throw FormatException('Invalid Android system color role: $name.');
    }
    return Color(argb);
  }

  return ColorScheme(
    brightness: brightness,
    primary: role('primary'),
    onPrimary: role('onPrimary'),
    primaryContainer: role('primaryContainer'),
    onPrimaryContainer: role('onPrimaryContainer'),
    primaryFixed: role('primaryFixed'),
    primaryFixedDim: role('primaryFixedDim'),
    onPrimaryFixed: role('onPrimaryFixed'),
    onPrimaryFixedVariant: role('onPrimaryFixedVariant'),
    secondary: role('secondary'),
    onSecondary: role('onSecondary'),
    secondaryContainer: role('secondaryContainer'),
    onSecondaryContainer: role('onSecondaryContainer'),
    secondaryFixed: role('secondaryFixed'),
    secondaryFixedDim: role('secondaryFixedDim'),
    onSecondaryFixed: role('onSecondaryFixed'),
    onSecondaryFixedVariant: role('onSecondaryFixedVariant'),
    tertiary: role('tertiary'),
    onTertiary: role('onTertiary'),
    tertiaryContainer: role('tertiaryContainer'),
    onTertiaryContainer: role('onTertiaryContainer'),
    tertiaryFixed: role('tertiaryFixed'),
    tertiaryFixedDim: role('tertiaryFixedDim'),
    onTertiaryFixed: role('onTertiaryFixed'),
    onTertiaryFixedVariant: role('onTertiaryFixedVariant'),
    error: role('error'),
    onError: role('onError'),
    errorContainer: role('errorContainer'),
    onErrorContainer: role('onErrorContainer'),
    surface: role('surface'),
    onSurface: role('onSurface'),
    surfaceDim: role('surfaceDim'),
    surfaceBright: role('surfaceBright'),
    surfaceContainerLowest: role('surfaceContainerLowest'),
    surfaceContainerLow: role('surfaceContainerLow'),
    surfaceContainer: role('surfaceContainer'),
    surfaceContainerHigh: role('surfaceContainerHigh'),
    surfaceContainerHighest: role('surfaceContainerHighest'),
    onSurfaceVariant: role('onSurfaceVariant'),
    outline: role('outline'),
    outlineVariant: role('outlineVariant'),
    shadow: role('shadow'),
    scrim: role('scrim'),
    inverseSurface: role('inverseSurface'),
    onInverseSurface: role('onInverseSurface'),
    inversePrimary: role('inversePrimary'),
    surfaceTint: role('surfaceTint'),
  );
}
