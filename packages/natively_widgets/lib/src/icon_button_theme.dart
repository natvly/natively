import 'package:natively_framework/natively_framework.dart';

import 'button_style.dart';
import 'text_button.dart' show IOSButtonStyle;
import 'native_theme.dart';

/// Optional shared [ButtonStyle] values for descendant icon buttons.
///
/// A null [style] supplies no component override. Native button restrictions
/// still apply to the resolved style; theme inheritance does not broaden the
/// admitted styling surface.
class IconButtonThemeData {
  const IconButtonThemeData({this.style, this.ios, this.android});

  /// Component fallback for style fields the icon button leaves unspecified.
  /// Null leaves the component style unset.
  @Deprecated('Use ios and android for platform-specific styling.')
  final ButtonStyle? style;

  /// Material configuration for Android.
  final ButtonStyle? android;
  final IOSButtonStyle? ios;

  @override
  bool operator ==(Object other) =>
      other is IconButtonThemeData &&
      android == other.android &&
      style == other.style &&
      ios == other.ios;

  @override
  int get hashCode => Object.hash(style, ios, android);
}

/// Supplies the nearest component theme to descendant icon buttons.
///
/// [of] subscribes to this scope when present, otherwise falling back to the
/// application [Theme]'s icon-button theme or empty data without a Theme.
/// Explicit widget styling takes precedence over inherited styling.
class IconButtonTheme extends InheritedWidget {
  const IconButtonTheme({super.key, required this.data, required super.child});

  /// The component data supplied to descendants. A nearer scope replaces it.
  final IconButtonThemeData data;

  /// Reads and subscribes to the nearest component scope, if present. With no
  /// component scope, uses the application theme's icon-button aspect or
  /// returns empty data when there is no application theme.
  static IconButtonThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IconButtonTheme>()?.data ??
      (context.getInheritedWidgetOfExactType<Theme>() == null
          ? const IconButtonThemeData()
          : Theme.iconButtonThemeOf(context));

  /// Creates a new scope with this instance's data around [child]. The
  /// supplied context does not participate in lookup or merge any theme data.
  Widget wrap(BuildContext context, Widget child) =>
      IconButtonTheme(data: data, child: child);

  @override
  bool updateShouldNotify(IconButtonTheme oldWidget) => data != oldWidget.data;
}
