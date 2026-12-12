import 'dart:io';

import 'package:natively/natively.dart';

class FreshPalette {
  const FreshPalette({
    required this.brightness,
    required this.paper,
    required this.panel,
    required this.ink,
    required this.muted,
    required this.teal,
    required this.mint,
    required this.frost,
    required this.line,
    required this.introGradient,
    required this.introBadgeRail,
  });

  static const light = FreshPalette(
    brightness: Brightness.light,
    paper: Color(0xfff7f8f7),
    panel: Color(0xffffffff),
    ink: Color(0xff101b18),
    muted: Color(0xff53655d),
    teal: Color(0xff0d574a),
    mint: Color(0xffe8f2db),
    frost: Color(0xffeef5f3),
    line: Color(0xffdce4df),
    introGradient: [Color(0xffe3efea), Color(0xffe8f3e1), Color(0xfff3f8f7)],
    introBadgeRail: Color(0x9cdce4df),
  );

  static const dark = FreshPalette(
    brightness: Brightness.dark,
    paper: Color(0xff111c18),
    panel: Color(0xff1b2b24),
    ink: Color(0xffedf6ec),
    muted: Color(0xffadbeaf),
    teal: Color(0xff9cdbbd),
    mint: Color(0xff294432),
    frost: Color(0xff23372d),
    line: Color(0xff3b5347),
    introGradient: [Color(0xff142820), Color(0xff203c2c), Color(0xff111c18)],
    introBadgeRail: Color(0xd43b5347),
  );

  static const forest = Color(0xff072e27);
  static const onBrand = Color(0xffffffff);
  static const actionGreen = Color(0xff0d574a);
  static const leaf = Color(0xffa9db64);
  static const onForest = Color(0xffacc3bb);
  static const darkLine = Color(0xff30544b);
  static const brandPanel = Color(0xff193f36);
  static const brandControl = Color(0xff254b42);
  static const brandMotifTop = Color(0xff163e30);
  static const brandMotifBottom = Color(0xff0b4036);
  static const rating = Color(0xffcf9f43);
  static const photoTint = [
    Color(0xa6072e27),
    Color(0x9c072e27),
    Color(0xdc072e27),
  ];

  final Brightness brightness;
  final Color paper;
  final Color panel;
  final Color ink;
  final Color muted;
  final Color teal;
  final Color mint;
  final Color frost;
  final Color line;
  final List<Color> introGradient;
  final Color introBadgeRail;

  static FreshPalette of(BuildContext context) =>
      Theme.brightnessOf(context) == Brightness.dark ? dark : light;

  ThemeData get theme {
    final tabTint = WidgetStateMapper<Color?>({
      WidgetState.selected: teal,
      WidgetState.any: muted,
    });

    return ThemeData(
      brightness: brightness,
      backgroundColor: paper,
      accentColor: teal,
      textStyle: TextStyle(color: ink),
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: teal,
        onPrimary: brightness == Brightness.dark ? forest : onBrand,
        secondary: teal,
        onSecondary: brightness == Brightness.dark ? forest : onBrand,
        secondaryContainer: mint,
        onSecondaryContainer: ink,
        error: const Color(0xffad302c),
        onError: onBrand,
        surface: paper,
        onSurface: ink,
        onSurfaceVariant: muted,
        outline: line,
      ),
      appBarTheme: Platform.isAndroid
          ? AppBarThemeData(
              backgroundColor: paper,
              foregroundColor: ink,
              elevation: 0,
            )
          : const AppBarThemeData(),
      navigationBarTheme: NavigationBarThemeData(
        android: AndroidNavigationBarAppearance(
          iconColor: tabTint,
          labelColor: tabTint,
        ),
      ),
    );
  }
}
