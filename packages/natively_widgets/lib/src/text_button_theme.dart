import 'package:natively_framework/natively_framework.dart';

import 'button_style.dart';
import 'native_theme.dart';

/// Optional shared [ButtonStyle] values for descendant text buttons.
///
/// A null [style] supplies no component override. Only the button's admitted
/// native style subset is usable; wrapping a style in a theme does not admit
/// additional Flutter painting or interaction behavior.
class TextButtonThemeData {
  const TextButtonThemeData({this.style});

  /// Component fallback for style fields the text button leaves unspecified.
  /// Null leaves the component style unset.
  final ButtonStyle? style;

  @override
  bool operator ==(Object other) =>
      other is TextButtonThemeData && style == other.style;

  @override
  int get hashCode => style.hashCode;
}

/// Supplies the nearest component theme to descendant text buttons.
///
/// [of] subscribes to this scope when present. Otherwise it uses the enclosing
/// application [Theme]'s text-button theme, or empty data without a Theme.
/// Replacing [data] with an unequal value notifies dependent widgets.
class TextButtonTheme extends InheritedWidget {
  const TextButtonTheme({super.key, required this.data, required super.child});

  /// The component data supplied to descendants. A nearer scope replaces it.
  final TextButtonThemeData data;

  /// Reads and subscribes to the nearest component scope, if present. With no
  /// component scope, uses the application theme's text-button aspect or
  /// returns empty data when there is no application theme.
  static TextButtonThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TextButtonTheme>()?.data ??
      (context.getInheritedWidgetOfExactType<Theme>() == null
          ? const TextButtonThemeData()
          : Theme.textButtonThemeOf(context));

  @override
  bool updateShouldNotify(TextButtonTheme oldWidget) => data != oldWidget.data;
}
