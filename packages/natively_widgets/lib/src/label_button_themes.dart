import 'package:natively_framework/natively_framework.dart';

import 'button_style.dart';
import 'text_button.dart' show IOSButtonStyle;
import 'native_theme.dart';

/// Optional shared [ButtonStyle] values for descendant filled and tonal buttons.
///
/// A null [style] supplies no component override. Only the button's admitted
/// native style subset is usable; wrapping a style in a theme does not admit
/// additional Flutter painting or interaction behavior.
class FilledButtonThemeData {
  const FilledButtonThemeData({this.style, this.ios, this.android});

  /// Component fallback for style fields the button leaves unspecified.
  /// Null leaves the component style unset.
  @Deprecated('Use ios and android for platform-specific styling.')
  final ButtonStyle? style;

  /// Material configuration for Android.
  final ButtonStyle? android;
  final IOSButtonStyle? ios;

  @override
  bool operator ==(Object other) =>
      other is FilledButtonThemeData &&
      android == other.android &&
      style == other.style &&
      ios == other.ios;

  @override
  int get hashCode => Object.hash(style, ios, android);
}

/// Supplies the nearest component theme to descendant filled and tonal buttons.
///
/// [of] subscribes to this scope when present. Otherwise it uses the enclosing
/// application [Theme]'s filled-button theme, or empty data without a Theme.
/// Replacing [data] with an unequal value notifies dependent widgets.
class FilledButtonTheme extends InheritedWidget {
  const FilledButtonTheme({
    super.key,
    required this.data,
    required super.child,
  });

  /// The component data supplied to descendants. A nearer scope replaces it.
  final FilledButtonThemeData data;

  /// Reads and subscribes to the nearest component scope, if present. With no
  /// component scope, uses the application theme's filled-button aspect or
  /// returns empty data when there is no application theme.
  static FilledButtonThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FilledButtonTheme>()?.data ??
      (context.getInheritedWidgetOfExactType<Theme>() == null
          ? const FilledButtonThemeData()
          : Theme.filledButtonThemeOf(context));

  @override
  bool updateShouldNotify(FilledButtonTheme oldWidget) =>
      data != oldWidget.data;
}

/// Optional shared [ButtonStyle] values for descendant outlined buttons.
///
/// A null [style] supplies no component override. Only the button's admitted
/// native style subset is usable; wrapping a style in a theme does not admit
/// additional Flutter painting or interaction behavior.
class OutlinedButtonThemeData {
  const OutlinedButtonThemeData({this.style, this.ios, this.android});

  /// Component fallback for style fields the button leaves unspecified.
  /// Null leaves the component style unset.
  @Deprecated('Use ios and android for platform-specific styling.')
  final ButtonStyle? style;

  /// Material configuration for Android.
  final ButtonStyle? android;
  final IOSButtonStyle? ios;

  @override
  bool operator ==(Object other) =>
      other is OutlinedButtonThemeData &&
      android == other.android &&
      style == other.style &&
      ios == other.ios;

  @override
  int get hashCode => Object.hash(style, ios, android);
}

/// Supplies the nearest component theme to descendant outlined buttons.
///
/// [of] subscribes to this scope when present. Otherwise it uses the enclosing
/// application [Theme]'s outlined-button theme, or empty data without a Theme.
/// Replacing [data] with an unequal value notifies dependent widgets.
class OutlinedButtonTheme extends InheritedWidget {
  const OutlinedButtonTheme({
    super.key,
    required this.data,
    required super.child,
  });

  /// The component data supplied to descendants. A nearer scope replaces it.
  final OutlinedButtonThemeData data;

  /// Reads and subscribes to the nearest component scope, if present. With no
  /// component scope, uses the application theme's outlined-button aspect or
  /// returns empty data when there is no application theme.
  static OutlinedButtonThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OutlinedButtonTheme>()?.data ??
      (context.getInheritedWidgetOfExactType<Theme>() == null
          ? const OutlinedButtonThemeData()
          : Theme.outlinedButtonThemeOf(context));

  @override
  bool updateShouldNotify(OutlinedButtonTheme oldWidget) =>
      data != oldWidget.data;
}

/// Optional shared [ButtonStyle] values for descendant elevated buttons.
///
/// A null [style] supplies no component override. Only the button's admitted
/// native style subset is usable; wrapping a style in a theme does not admit
/// additional Flutter painting or interaction behavior.
class ElevatedButtonThemeData {
  const ElevatedButtonThemeData({this.style, this.ios, this.android});

  /// Component fallback for style fields the button leaves unspecified.
  /// Null leaves the component style unset.
  @Deprecated('Use ios and android for platform-specific styling.')
  final ButtonStyle? style;

  /// Material configuration for Android.
  final ButtonStyle? android;
  final IOSButtonStyle? ios;

  @override
  bool operator ==(Object other) =>
      other is ElevatedButtonThemeData &&
      android == other.android &&
      style == other.style &&
      ios == other.ios;

  @override
  int get hashCode => Object.hash(style, ios, android);
}

/// Supplies the nearest component theme to descendant elevated buttons.
///
/// [of] subscribes to this scope when present. Otherwise it uses the enclosing
/// application [Theme]'s elevated-button theme, or empty data without a Theme.
/// Replacing [data] with an unequal value notifies dependent widgets.
class ElevatedButtonTheme extends InheritedWidget {
  const ElevatedButtonTheme({
    super.key,
    required this.data,
    required super.child,
  });

  /// The component data supplied to descendants. A nearer scope replaces it.
  final ElevatedButtonThemeData data;

  /// Reads and subscribes to the nearest component scope, if present. With no
  /// component scope, uses the application theme's elevated-button aspect or
  /// returns empty data when there is no application theme.
  static ElevatedButtonThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ElevatedButtonTheme>()?.data ??
      (context.getInheritedWidgetOfExactType<Theme>() == null
          ? const ElevatedButtonThemeData()
          : Theme.elevatedButtonThemeOf(context));

  @override
  bool updateShouldNotify(ElevatedButtonTheme oldWidget) =>
      data != oldWidget.data;
}
