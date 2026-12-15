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

/// Optional paint for native numeric and dot navigation badges.
final class NavigationBarBadgeAppearance {
  const NavigationBarBadgeAppearance({
    this.backgroundColor,
    this.foregroundColor,
  });

  /// Null uses the platform's default background.
  final Color? backgroundColor;

  /// Null uses the platform's default text color. A dot has no text.
  final Color? foregroundColor;

  @override
  bool operator ==(Object other) =>
      other is NavigationBarBadgeAppearance &&
      backgroundColor == other.backgroundColor &&
      foregroundColor == other.foregroundColor;

  @override
  int get hashCode => Object.hash(backgroundColor, foregroundColor);
}

/// Source-compatible name for UIKit per-bar badge paint.
typedef IOSNavigationBarBadgeAppearance = NavigationBarBadgeAppearance;

/// Optional surface and separator colors for a native UIKit bar appearance.
final class IOSNavigationBarAppearance {
  const IOSNavigationBarAppearance({this.backgroundColor, this.separatorColor});

  final Color? backgroundColor;
  final Color? separatorColor;

  @override
  bool operator ==(Object other) =>
      other is IOSNavigationBarAppearance &&
      backgroundColor == other.backgroundColor &&
      separatorColor == other.separatorColor;

  @override
  int get hashCode => Object.hash(backgroundColor, separatorColor);
}

/// UIKit paint defaults on hosts with visible bottom tab bar appearance support.
final class IOSNavigationBarThemeData {
  const IOSNavigationBarThemeData({
    this.selectedItemColor,
    this.standardAppearance,
    this.scrollEdgeAppearance,
  });

  /// Tint for the selected native tab icon and label.
  final Color? selectedItemColor;

  /// Paint for a visible bottom UIKit tab bar on iOS 18.
  final IOSNavigationBarAppearance? standardAppearance;

  /// Scroll-edge paint for a paired bottom UIKit tab bar on iOS 18.
  final IOSNavigationBarAppearance? scrollEdgeAppearance;

  @override
  bool operator ==(Object other) =>
      other is IOSNavigationBarThemeData &&
      selectedItemColor == other.selectedItemColor &&
      standardAppearance == other.standardAppearance &&
      scrollEdgeAppearance == other.scrollEdgeAppearance;

  @override
  int get hashCode =>
      Object.hash(selectedItemColor, standardAppearance, scrollEdgeAppearance);
}

/// Scoped native navigation bar paint and Material layout defaults.
class NavigationBarThemeData {
  const NavigationBarThemeData({
    this.height,
    this.backgroundColor,
    this.elevation,
    this.indicatorColor,
    this.labelBehavior,
    this.android,
    this.badgeAppearance,
    this.ios,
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

  /// Badge paint shared by the supported native presentations.
  final NavigationBarBadgeAppearance? badgeAppearance;

  /// Surface paint for supported UIKit tab bars.
  final IOSNavigationBarThemeData? ios;

  /// Copies the theme, retaining existing values for omitted and null arguments.
  /// Construct a new value to clear an override.
  NavigationBarThemeData copyWith({
    double? height,
    Color? backgroundColor,
    double? elevation,
    Color? indicatorColor,
    NavigationDestinationLabelBehavior? labelBehavior,
    AndroidNavigationBarAppearance? android,
    NavigationBarBadgeAppearance? badgeAppearance,
    IOSNavigationBarThemeData? ios,
  }) {
    return NavigationBarThemeData(
      height: height ?? this.height,
      backgroundColor: backgroundColor ?? this.backgroundColor,
      elevation: elevation ?? this.elevation,
      indicatorColor: indicatorColor ?? this.indicatorColor,
      labelBehavior: labelBehavior ?? this.labelBehavior,
      android: android ?? this.android,
      badgeAppearance: badgeAppearance ?? this.badgeAppearance,
      ios: ios ?? this.ios,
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
      android == other.android &&
      badgeAppearance == other.badgeAppearance &&
      ios == other.ios;

  @override
  int get hashCode => Object.hash(
    height,
    backgroundColor,
    elevation,
    indicatorColor,
    labelBehavior,
    android,
    badgeAppearance,
    ios,
  );
}
