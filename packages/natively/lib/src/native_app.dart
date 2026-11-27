import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_widgets/natively_widgets.dart';

import 'system_color_schemes.dart';

/// Application composition for one native-backed Navigator.
final class NativeApp extends StatelessWidget {
  const NativeApp({
    super.key,
    required Widget home,
    this.theme,
    this.darkTheme,
    this.themeMode = ThemeMode.system,
  })
    // The public constructor requires a non-null home; the shared field is
    // nullable because the router constructor has no home.
    // ignore: prefer_initializing_formals
    : home = home,
       router = null;

  NativeApp.router({
    super.key,
    required RouterDriver router,
    this.theme,
    this.darkTheme,
    this.themeMode = ThemeMode.system,
  }) : home = null,
       // ignore: prefer_initializing_formals
       router = router;

  final Widget? home;
  final RouterDriver? router;

  /// The light application theme and fallback when [darkTheme] is omitted.
  ///
  /// Set [ThemeData.useSystemColors] here to opt this theme into the Android
  /// system palette when available. On iOS it uses the supplied scheme or the
  /// ordinary defaults.
  final ThemeData? theme;

  /// Theme selected in dark mode; null falls back to [theme].
  ///
  /// A supplied dark theme opts in independently with [ThemeData.useSystemColors].
  final ThemeData? darkTheme;
  final ThemeMode themeMode;

  @override
  Widget build(BuildContext context) {
    final brightness = switch (themeMode) {
      ThemeMode.system =>
        MediaQuery.maybePlatformBrightnessOf(context) ?? Brightness.light,
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
    };
    final selected = brightness == Brightness.dark ? darkTheme ?? theme : theme;
    final data = selected ?? ThemeData(brightness: brightness);
    final system = data.useSystemColors
        ? SystemColorScope.schemeOf(context, data.brightness)
        : null;
    return Theme(
      data: system == null ? data : data.copyWith(colorScheme: system),
      child: Navigator(
        router: router,
        onGenerateInitialRoutes: (_, _) => [
          if (home case final content?)
            NativePageRoute<Object?>(builder: (_) => content),
        ],
      ),
    );
  }
}
