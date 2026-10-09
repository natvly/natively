/// Immutable representation of the native platform environment snapshot.
class NativeEnvironmentSnapshot {
  /// Creates a snapshot with the given metrics and settings.
  const NativeEnvironmentSnapshot({
    required this.logicalWidth,
    required this.logicalHeight,
    required this.devicePixelRatio,
    required this.paddingLeft,
    required this.paddingTop,
    required this.paddingRight,
    required this.paddingBottom,
    required this.viewPaddingLeft,
    required this.viewPaddingTop,
    required this.viewPaddingRight,
    required this.viewPaddingBottom,
    required this.viewInsetsLeft,
    required this.viewInsetsTop,
    required this.viewInsetsRight,
    required this.viewInsetsBottom,
    this.systemGestureInsetsLeft = 0.0,
    this.systemGestureInsetsTop = 0.0,
    this.systemGestureInsetsRight = 0.0,
    this.systemGestureInsetsBottom = 0.0,
    this.textScaleFactor = 1.0,
    required this.orientation,
    required this.textDirection,
    this.platformBrightness = 0,
    this.highContrast = false,
    this.disableAnimations = false,
    this.appearanceAvailability = 0,
    this.hasAppearanceObservations = false,
  });

  /// Viewport logical width in points/dp.
  final double logicalWidth;

  /// Viewport logical height in points/dp.
  final double logicalHeight;

  /// Physical pixels per logical point/dp.
  final double devicePixelRatio;

  /// Operating system safe area insets (status bar, home indicator, notch).
  final double paddingLeft;
  final double paddingTop;
  final double paddingRight;
  final double paddingBottom;

  /// Safe area insets independent of software keyboard visibility.
  final double viewPaddingLeft;
  final double viewPaddingTop;
  final double viewPaddingRight;
  final double viewPaddingBottom;

  /// Obscured view insets (typically software keyboard).
  final double viewInsetsLeft;
  final double viewInsetsTop;
  final double viewInsetsRight;
  final double viewInsetsBottom;

  /// Edge regions reserved for operating-system navigation gestures.
  final double systemGestureInsetsLeft;
  final double systemGestureInsetsTop;
  final double systemGestureInsetsRight;
  final double systemGestureInsetsBottom;

  /// Platform accessibility text scaling factor.
  final double textScaleFactor;

  /// 0 = portrait, 1 = landscape.
  final int orientation;

  /// 0 = rtl, 1 = ltr.
  final int textDirection;

  /// Root v3 observations. Brightness uses 0=dark, 1=light on the wire.
  final int platformBrightness;
  final bool highContrast;
  final bool disableAnimations;

  /// Native capability bits: brightness=1, contrast=2, motion=4.
  final int appearanceAvailability;

  /// False for route v2 geometry, which must not shadow root observations.
  final bool hasAppearanceObservations;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NativeEnvironmentSnapshot &&
        other.logicalWidth == logicalWidth &&
        other.logicalHeight == logicalHeight &&
        other.devicePixelRatio == devicePixelRatio &&
        other.paddingLeft == paddingLeft &&
        other.paddingTop == paddingTop &&
        other.paddingRight == paddingRight &&
        other.paddingBottom == paddingBottom &&
        other.viewPaddingLeft == viewPaddingLeft &&
        other.viewPaddingTop == viewPaddingTop &&
        other.viewPaddingRight == viewPaddingRight &&
        other.viewPaddingBottom == viewPaddingBottom &&
        other.viewInsetsLeft == viewInsetsLeft &&
        other.viewInsetsTop == viewInsetsTop &&
        other.viewInsetsRight == viewInsetsRight &&
        other.viewInsetsBottom == viewInsetsBottom &&
        other.systemGestureInsetsLeft == systemGestureInsetsLeft &&
        other.systemGestureInsetsTop == systemGestureInsetsTop &&
        other.systemGestureInsetsRight == systemGestureInsetsRight &&
        other.systemGestureInsetsBottom == systemGestureInsetsBottom &&
        other.textScaleFactor == textScaleFactor &&
        other.orientation == orientation &&
        other.textDirection == textDirection &&
        other.platformBrightness == platformBrightness &&
        other.highContrast == highContrast &&
        other.disableAnimations == disableAnimations &&
        other.appearanceAvailability == appearanceAvailability &&
        other.hasAppearanceObservations == hasAppearanceObservations;
  }

  @override
  int get hashCode => Object.hashAll([
    logicalWidth,
    logicalHeight,
    devicePixelRatio,
    paddingLeft,
    paddingTop,
    paddingRight,
    paddingBottom,
    viewPaddingLeft,
    viewPaddingTop,
    viewPaddingRight,
    viewPaddingBottom,
    viewInsetsLeft,
    viewInsetsTop,
    viewInsetsRight,
    viewInsetsBottom,
    systemGestureInsetsLeft,
    systemGestureInsetsTop,
    systemGestureInsetsRight,
    systemGestureInsetsBottom,
    textScaleFactor,
    orientation,
    textDirection,
    platformBrightness,
    highContrast,
    disableAnimations,
    appearanceAvailability,
    hasAppearanceObservations,
  ]);

  @override
  String toString() =>
      'NativeEnvironmentSnapshot(${logicalWidth}x$logicalHeight @ ${devicePixelRatio}x, '
      'pad: [$paddingLeft, $paddingTop, $paddingRight, $paddingBottom], '
      'gesture: [$systemGestureInsetsLeft, $systemGestureInsetsTop, '
      '$systemGestureInsetsRight, $systemGestureInsetsBottom], '
      'textScale: $textScaleFactor, orient: $orientation, dir: $textDirection)';
}
