import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';

import 'text_button_theme.dart';
import 'text_style.dart';

/// Chooses an application palette; does not override native system appearance.
enum ThemeMode { system, light, dark }

enum _ThemeAspect {
  brightness,
  backgroundColor,
  accentColor,
  textStyle,
  textButtonTheme,
}

/// Experimental native theme tokens, consumed through explicit widget properties.
/// Null tokens preserve the existing native defaults and font metric contract.
final class ThemeData {
  const ThemeData({
    required this.brightness,
    this.backgroundColor,
    this.accentColor,
    this.textStyle,
    this.textButtonTheme = const TextButtonThemeData(),
  });

  final Brightness brightness;
  final Color? backgroundColor;
  final Color? accentColor;
  final TextStyle? textStyle;
  final TextButtonThemeData textButtonTheme;

  /// Null arguments retain their tokens. Construct fresh data to remove tokens.
  ThemeData copyWith({
    Brightness? brightness,
    Color? backgroundColor,
    Color? accentColor,
    TextStyle? textStyle,
    TextButtonThemeData? textButtonTheme,
  }) => ThemeData(
    brightness: brightness ?? this.brightness,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    accentColor: accentColor ?? this.accentColor,
    textStyle: textStyle ?? this.textStyle,
    textButtonTheme: textButtonTheme ?? this.textButtonTheme,
  );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ThemeData &&
          other.brightness == brightness &&
          other.backgroundColor == backgroundColor &&
          other.accentColor == accentColor &&
          other.textStyle == textStyle &&
          other.textButtonTheme == textButtonTheme;

  @override
  int get hashCode => Object.hash(
    brightness,
    backgroundColor,
    accentColor,
    textStyle,
    textButtonTheme,
  );
}

/// Virtual inherited scope. Local data replaces the nearest palette completely.
/// This scope supplies tokens; it does not automatically style native controls.
final class Theme extends InheritedModel<Object> {
  const Theme({super.key, required this.data, required super.child});

  final ThemeData data;

  /// Subscribes to all tokens in the nearest theme.
  static ThemeData of(BuildContext context) => _lookup(context);

  static Brightness brightnessOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.brightness).brightness;

  static Color? backgroundColorOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.backgroundColor).backgroundColor;

  static Color? accentColorOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.accentColor).accentColor;

  static TextStyle? textStyleOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.textStyle).textStyle;

  static TextButtonThemeData textButtonThemeOf(BuildContext context) =>
      _lookup(context, _ThemeAspect.textButtonTheme).textButtonTheme;

  static ThemeData _lookup(BuildContext context, [_ThemeAspect? aspect]) {
    final theme = InheritedModel.inheritFrom<Theme>(context, aspect: aspect);
    assert(theme != null, 'No Theme ancestor found for $context.');
    return theme!.data;
  }

  @override
  bool updateShouldNotify(Theme oldWidget) => data != oldWidget.data;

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
          _ => false,
        },
      );
}
