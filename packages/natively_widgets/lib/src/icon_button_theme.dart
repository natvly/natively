import 'package:natively_framework/natively_framework.dart';

import 'button_style.dart';

class IconButtonThemeData {
  const IconButtonThemeData({this.style});

  final ButtonStyle? style;

  @override
  bool operator ==(Object other) =>
      other is IconButtonThemeData && style == other.style;

  @override
  int get hashCode => style.hashCode;
}

class IconButtonTheme extends InheritedWidget {
  const IconButtonTheme({super.key, required this.data, required super.child});

  final IconButtonThemeData data;

  static IconButtonThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<IconButtonTheme>()?.data ??
      const IconButtonThemeData();

  Widget wrap(BuildContext context, Widget child) =>
      IconButtonTheme(data: data, child: child);

  @override
  bool updateShouldNotify(IconButtonTheme oldWidget) => data != oldWidget.data;
}
