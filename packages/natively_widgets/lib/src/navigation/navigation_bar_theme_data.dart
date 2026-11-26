import 'package:natively_foundation/natively_foundation.dart' show Color;

import 'android_navigation_bar_appearance.dart';

/// Selects which labels Material displays. UIKit uses its native label policy.
enum NavigationDestinationLabelBehavior {
  /// Shows every Android destination label, including unselected destinations.
  alwaysShow,

  /// Hides Android destination labels; native accessibility names remain.
  alwaysHide,

  /// Shows only the selected Android destination's label.
  onlyShowSelected,
}

/// Scoped Material navigation bar overrides. Null uses the native base.
class NavigationBarThemeData {
  const NavigationBarThemeData({
    this.height,
    this.backgroundColor,
    this.elevation,
    this.indicatorColor,
    this.labelBehavior,
    this.android,
  });

  /// Default preferred content height for standalone Android bars.
  final double? height;

  /// Default Android bar background. Null leaves this override unset.
  final Color? backgroundColor;

  /// Default Android native elevation. Null leaves this override unset.
  final double? elevation;

  /// Default Android selected-item indicator color. Null leaves it unset.
  final Color? indicatorColor;

  /// Default Android label policy. Null leaves this override unset.
  final NavigationDestinationLabelBehavior? labelBehavior;

  /// Scoped styling for the native Android navigation bar.
  final AndroidNavigationBarAppearance? android;

  /// Copies the theme, retaining existing values for omitted and null arguments.
  /// Construct a new value to clear an override.
  NavigationBarThemeData copyWith({
    double? height,
    Color? backgroundColor,
    double? elevation,
    Color? indicatorColor,
    NavigationDestinationLabelBehavior? labelBehavior,
    AndroidNavigationBarAppearance? android,
  }) {
    return NavigationBarThemeData(
      height: height ?? this.height,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      elevation: elevation ?? this.elevation,
      indicatorColor: indicatorColor ?? this.indicatorColor,
      labelBehavior: labelBehavior ?? this.labelBehavior,
      android: android ?? this.android,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NavigationBarThemeData &&
      height == other.height &&
      backgroundColor == other.backgroundColor &&
      elevation == other.elevation &&
      indicatorColor == other.indicatorColor &&
      labelBehavior == other.labelBehavior &&
      android == other.android;

  @override
  int get hashCode => Object.hash(
    height,
    backgroundColor,
    elevation,
    indicatorColor,
    labelBehavior,
    android,
  );
}
