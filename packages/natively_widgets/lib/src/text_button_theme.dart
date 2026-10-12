import 'package:natively_framework/natively_framework.dart';

import 'button_style.dart';
import 'native_theme.dart';

class TextButtonThemeData {
  const TextButtonThemeData({this.style});

  final ButtonStyle? style;

  @override
  bool operator ==(Object other) =>
      other is TextButtonThemeData && style == other.style;

  @override
  int get hashCode => style.hashCode;
}

class TextButtonTheme extends InheritedWidget {
  const TextButtonTheme({super.key, required this.data, required super.child});

  final TextButtonThemeData data;

  static TextButtonThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TextButtonTheme>()?.data ??
      (context.getInheritedWidgetOfExactType<Theme>() == null
          ? const TextButtonThemeData()
          : Theme.textButtonThemeOf(context));

  @override
  bool updateShouldNotify(TextButtonTheme oldWidget) => data != oldWidget.data;
}
