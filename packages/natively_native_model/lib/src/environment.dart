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
        other.textDirection == textDirection;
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
  ]);

  @override
  String toString() =>
      'NativeEnvironmentSnapshot(${logicalWidth}x$logicalHeight @ ${devicePixelRatio}x, '
      'pad: [$paddingLeft, $paddingTop, $paddingRight, $paddingBottom], '
      'gesture: [$systemGestureInsetsLeft, $systemGestureInsetsTop, '
      '$systemGestureInsetsRight, $systemGestureInsetsBottom], '
      'textScale: $textScaleFactor, orient: $orientation, dir: $textDirection)';
}
