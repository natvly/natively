import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart' show EdgeInsetsGeometry;

import 'native_theme.dart';
import 'text_button.dart' show IOSBarItemStyle;
import 'text_style.dart';

/// Android-native title placement. Omission restores the themed native default.
enum AndroidAppBarTitleAlignment {
  /// Aligns the title to the logical leading edge.
  start,

  /// Centers the title subject to the native toolbar's fitting rules.
  center,
}

/// Default glyph size and color for native AppBar items.
final class IconThemeData {
  const IconThemeData({this.size, this.color});

  /// Logical size of a plain native glyph. Null keeps the usual fitting.
  final double? size;

  /// Tint of a plain native glyph. Null keeps the item or platform default.
  final Color? color;

  /// Copies this value. A null argument retains its existing field.
  IconThemeData copyWith({double? size, Color? color}) =>
      IconThemeData(size: size ?? this.size, color: color ?? this.color);

  @override
  bool operator ==(Object other) =>
      other is IconThemeData && size == other.size && color == other.color;

  @override
  int get hashCode => Object.hash(size, color);
}

/// Defaults for the native AppBar. Explicit settings on a bar take precedence.
final class AppBarThemeData {
  const AppBarThemeData({
    this.centerTitle,
    this.toolbarHeight,
    this.titleSpacing,
    this.actionsPadding,
    this.elevation,
    this.scrolledUnderElevation,
    this.statusBarIconBrightness,
    this.backgroundColor,
    this.foregroundColor,
    this.shadowColor,
    this.titleTextStyle,
    this.subtitleTextStyle,
    this.iconTheme,
    this.actionsIconTheme,
    this.iosBarItemStyle,
    this.toolbarTextStyle,
    this.android,
  });

  /// Compact native title placement. Null uses the platform default.
  final bool? centerTitle;

  /// Height of a standard Android toolbar in logical pixels.
  /// Expanded bars and UIKit retain their native geometry.
  final double? toolbarHeight;

  /// Native title margins of a standard Android toolbar.
  final double? titleSpacing;

  /// Insets around the native trailing menu of a standard Android toolbar.
  final EdgeInsetsGeometry? actionsPadding;

  /// Default finite nonnegative elevation in dp for a standard static Android
  /// toolbar. Null keeps native elevation.
  final double? elevation;

  /// Default lifted elevation in dp for the admitted collapsing Android AppBar.
  /// Null keeps the native lift style.
  final double? scrolledUnderElevation;

  /// Default status icon brightness for admitted ordinary full-window pages.
  final Brightness? statusBarIconBrightness;

  /// Background of the admitted native bar surfaces.
  final Color? backgroundColor;

  /// Default foreground for plain labels and ordinary native bar items.
  final Color? foregroundColor;

  /// Color of a supported native AppBar separator or outline shadow.
  final Color? shadowColor;

  /// Color and typography defaults for the native plain title.
  final TextStyle? titleTextStyle;

  /// Color and typography defaults for the native plain subtitle.
  final TextStyle? subtitleTextStyle;

  /// Default glyph style for the AppBar's projected native items.
  final IconThemeData? iconTheme;

  /// Leading-independent defaults for the AppBar's trailing native icons.
  final IconThemeData? actionsIconTheme;
  final IOSBarItemStyle? iosBarItemStyle;

  /// Typography and color of a plain native toolbar button label.
  final TextStyle? toolbarTextStyle;

  /// Platform defaults for Android title placement and compact row padding.
  final AndroidAppBarThemeData? android;

  /// Copies this value. Null arguments retain the corresponding field.
  AppBarThemeData copyWith({
    bool? centerTitle,
    double? toolbarHeight,
    double? titleSpacing,
    EdgeInsetsGeometry? actionsPadding,
    double? elevation,
    double? scrolledUnderElevation,
    Brightness? statusBarIconBrightness,
    Color? backgroundColor,
    Color? foregroundColor,
    Color? shadowColor,
    TextStyle? titleTextStyle,
    TextStyle? subtitleTextStyle,
    IconThemeData? iconTheme,
    IconThemeData? actionsIconTheme,
    IOSBarItemStyle? iosBarItemStyle,
    TextStyle? toolbarTextStyle,
    AndroidAppBarThemeData? android,
  }) => AppBarThemeData(
    centerTitle: centerTitle ?? this.centerTitle,
    toolbarHeight: toolbarHeight ?? this.toolbarHeight,
    titleSpacing: titleSpacing ?? this.titleSpacing,
    actionsPadding: actionsPadding ?? this.actionsPadding,
    elevation: elevation ?? this.elevation,
    scrolledUnderElevation:
        scrolledUnderElevation ?? this.scrolledUnderElevation,
    statusBarIconBrightness:
        statusBarIconBrightness ?? this.statusBarIconBrightness,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    foregroundColor: foregroundColor ?? this.foregroundColor,
    shadowColor: shadowColor ?? this.shadowColor,
    titleTextStyle: titleTextStyle ?? this.titleTextStyle,
    subtitleTextStyle: subtitleTextStyle ?? this.subtitleTextStyle,
    iconTheme: iconTheme ?? this.iconTheme,
    iosBarItemStyle: iosBarItemStyle ?? this.iosBarItemStyle,
    actionsIconTheme: actionsIconTheme ?? this.actionsIconTheme,
    toolbarTextStyle: toolbarTextStyle ?? this.toolbarTextStyle,
    android: android ?? this.android,
  );

  @override
  bool operator ==(Object other) =>
      other is AppBarThemeData &&
      other.iosBarItemStyle == iosBarItemStyle &&
      other.centerTitle == centerTitle &&
      other.toolbarHeight == toolbarHeight &&
      other.titleSpacing == titleSpacing &&
      other.actionsPadding == actionsPadding &&
      other.elevation == elevation &&
      other.scrolledUnderElevation == scrolledUnderElevation &&
      other.statusBarIconBrightness == statusBarIconBrightness &&
      other.backgroundColor == backgroundColor &&
      other.foregroundColor == foregroundColor &&
      other.shadowColor == shadowColor &&
      other.titleTextStyle == titleTextStyle &&
      other.subtitleTextStyle == subtitleTextStyle &&
      other.iconTheme == iconTheme &&
      other.actionsIconTheme == actionsIconTheme &&
      other.toolbarTextStyle == toolbarTextStyle &&
      other.android == android;

  @override
  int get hashCode => Object.hash(
    centerTitle,
    toolbarHeight,
    titleSpacing,
    actionsPadding,
    elevation,
    scrolledUnderElevation,
    statusBarIconBrightness,
    backgroundColor,
    foregroundColor,
    shadowColor,
    titleTextStyle,
    subtitleTextStyle,
    iconTheme,
    actionsIconTheme,
    iosBarItemStyle,
    toolbarTextStyle,
    android,
  );
}

/// Android appearance defaults for descendant AppBars.
///
/// A bar can override each setting separately. iOS ignores this value.
final class AndroidAppBarThemeData {
  /// Overrides Android toolbar alignment and padding. Omitted values inherit the native defaults.
  const AndroidAppBarThemeData({
    this.titleAlignment,
    this.expandedTitleAlignment,
    this.startPadding,
    this.endPadding,
  });

  /// Compact title alignment. Takes precedence over the shared theme placement.
  final AndroidAppBarTitleAlignment? titleAlignment;

  /// Native placement of a medium or large expanded title.
  final AndroidAppBarTitleAlignment? expandedTitleAlignment;

  /// Logical compact-row start padding in dp. Null preserves the native style.
  final double? startPadding;

  /// Logical compact-row end padding in dp. Null preserves the native style.
  final double? endPadding;

  @override
  bool operator ==(Object other) =>
      other is AndroidAppBarThemeData &&
      other.titleAlignment == titleAlignment &&
      other.expandedTitleAlignment == expandedTitleAlignment &&
      other.startPadding == startPadding &&
      other.endPadding == endPadding;

  @override
  int get hashCode => Object.hash(
    titleAlignment,
    expandedTitleAlignment,
    startPadding,
    endPadding,
  );
}

/// Applies AppBar defaults to descendants, replacing the application defaults.
final class AppBarTheme extends InheritedWidget {
  const AppBarTheme({super.key, required this.data, required super.child});

  /// An empty value leaves descendant bars with their native defaults.
  final AppBarThemeData data;

  /// Retrieves the nearest component data or [ThemeData.appBarTheme].
  static AppBarThemeData of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppBarTheme>()?.data ??
      appBarThemeOf(context);

  /// Applies this scope's defaults to another subtree.
  Widget wrap(BuildContext context, Widget child) =>
      AppBarTheme(data: data, child: child);

  @override
  bool updateShouldNotify(AppBarTheme oldWidget) => data != oldWidget.data;
}
