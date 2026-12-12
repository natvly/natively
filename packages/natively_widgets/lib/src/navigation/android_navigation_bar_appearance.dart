import 'package:natively_foundation/natively_foundation.dart';

import '../borders.dart';
import '../widget_state.dart';

/// Material label resources applied by Android's native navigation bar.
enum AndroidNavigationBarLabelStyle { small, medium, large }

/// The width requested from the native icon-start active indicator.
final class AndroidNavigationBarExpandedIndicatorWidth {
  const AndroidNavigationBarExpandedIndicatorWidth.fixed(double logicalWidth)
    // Fixed widths require a value even though other modes store null.
    // ignore: prefer_initializing_formals
    : logicalWidth = logicalWidth,
      matchesAvailableWidth = false;

  const AndroidNavigationBarExpandedIndicatorWidth.matchAvailable()
    : logicalWidth = null,
      matchesAvailableWidth = true;

  const AndroidNavigationBarExpandedIndicatorWidth.wrapContent()
    : logicalWidth = null,
      matchesAvailableWidth = false;

  /// The desired logical width for a fixed-width indicator.
  final double? logicalWidth;

  /// Whether the indicator fills the available width after native margins.
  final bool matchesAvailableWidth;

  @override
  bool operator ==(Object other) =>
      other is AndroidNavigationBarExpandedIndicatorWidth &&
      other.logicalWidth == logicalWidth &&
      other.matchesAvailableWidth == matchesAvailableWidth;

  @override
  int get hashCode => Object.hash(logicalWidth, matchesAvailableWidth);
}

/// Optional appearance for the retained Android Material navigation bar.
///
/// Use it in `NavigationBarThemeData.android`. Null fields use the corresponding
/// component or app theme defaults.
final class AndroidNavigationBarAppearance {
  /// Configures the Material navigation bar. Omit a value to inherit its native style.
  const AndroidNavigationBarAppearance({
    this.indicatorShape,
    this.mirrorIndicatorShapeInRtl = false,
    this.rippleColor,
    this.activeLabelStyle,
    this.inactiveLabelStyle,
    this.labelColor,
    this.iconColor,
    this.iconSize,
    this.shadowColor,
    this.indicatorWidth,
    this.indicatorHeight,
    this.indicatorHorizontalMargin,
    this.itemPaddingTop,
    this.itemPaddingBottom,
    this.labelMaxLines,
    this.expandedIndicatorWidth,
    this.expandedIndicatorHeight,
    this.expandedIndicatorHorizontalMargin,
    this.activeIndicatorEnabled,
    this.labelFontScalingEnabled,
    this.activeIndicatorLabelPadding,
    this.iconLabelHorizontalSpacing,
  });

  /// A fill-only [StadiumBorder] or [RoundedRectangleBorder] with circular corners.
  final OutlinedBorder? indicatorShape;

  /// Mirrors asymmetric indicator corners with the ambient text direction.
  final bool mirrorIndicatorShapeInRtl;

  /// Native ripple paint. Resolves press, focus, hover and idle for selected
  /// and ordinary items. Null results inherit the corresponding native color.
  final WidgetStateProperty<Color?>? rippleColor;

  /// Material text size category used for the selected destination.
  final AndroidNavigationBarLabelStyle? activeLabelStyle;

  /// Material text size category used for unselected destinations.
  final AndroidNavigationBarLabelStyle? inactiveLabelStyle;

  /// Tint resolved separately for disabled, selected and ordinary items.
  final WidgetStateProperty<Color?>? labelColor;

  /// Icon tint for each destination state. A null result keeps its native tint.
  final WidgetStateProperty<Color?>? iconColor;

  /// One logical size for icons in every state.
  final double? iconSize;

  /// Native outline shadow on Android API 28 and later.
  final Color? shadowColor;

  /// Desired width and height of the indicator in the native icon-top layout.
  /// The values are logical lengths. Material constrains the width to fit.
  final double? indicatorWidth;
  final double? indicatorHeight;

  /// Logical minimum separation from the item edges in the icon-top layout.
  final double? indicatorHorizontalMargin;

  /// Logical item spacing above the icon and below the label.
  final double? itemPaddingTop;
  final double? itemPaddingBottom;

  /// A positive limit on the number of lines in a visible native item label.
  final int? labelMaxLines;

  /// Width policy for the native icon-start layout. Null uses MDC's default.
  final AndroidNavigationBarExpandedIndicatorWidth? expandedIndicatorWidth;

  /// Minimum indicator height and horizontal edge margin in logical units.
  final double? expandedIndicatorHeight;

  /// Horizontal inset in logical units when the icon sits beside the label.
  final double? expandedIndicatorHorizontalMargin;

  /// Whether Material draws the selected item’s active indicator.
  final bool? activeIndicatorEnabled;

  /// Whether item labels follow the system font scale.
  final bool? labelFontScalingEnabled;

  /// Logical separation between the active indicator and the vertical label.
  final double? activeIndicatorLabelPadding;

  /// Logical separation between the icon and label in the icon-start layout.
  final double? iconLabelHorizontalSpacing;

  @override
  bool operator ==(Object other) =>
      other is AndroidNavigationBarAppearance &&
      other.indicatorShape == indicatorShape &&
      other.mirrorIndicatorShapeInRtl == mirrorIndicatorShapeInRtl &&
      other.rippleColor == rippleColor &&
      other.activeLabelStyle == activeLabelStyle &&
      other.inactiveLabelStyle == inactiveLabelStyle &&
      other.labelColor == labelColor &&
      other.iconColor == iconColor &&
      other.iconSize == iconSize &&
      other.shadowColor == shadowColor &&
      other.indicatorWidth == indicatorWidth &&
      other.indicatorHeight == indicatorHeight &&
      other.indicatorHorizontalMargin == indicatorHorizontalMargin &&
      other.itemPaddingTop == itemPaddingTop &&
      other.itemPaddingBottom == itemPaddingBottom &&
      other.labelMaxLines == labelMaxLines &&
      other.expandedIndicatorWidth == expandedIndicatorWidth &&
      other.expandedIndicatorHeight == expandedIndicatorHeight &&
      other.expandedIndicatorHorizontalMargin ==
          expandedIndicatorHorizontalMargin &&
      other.activeIndicatorEnabled == activeIndicatorEnabled &&
      other.labelFontScalingEnabled == labelFontScalingEnabled &&
      other.activeIndicatorLabelPadding == activeIndicatorLabelPadding &&
      other.iconLabelHorizontalSpacing == iconLabelHorizontalSpacing;

  @override
  int get hashCode => Object.hashAll([
    indicatorShape,
    mirrorIndicatorShapeInRtl,
    rippleColor,
    activeLabelStyle,
    inactiveLabelStyle,
    labelColor,
    iconColor,
    iconSize,
    shadowColor,
    indicatorWidth,
    indicatorHeight,
    indicatorHorizontalMargin,
    itemPaddingTop,
    itemPaddingBottom,
    labelMaxLines,
    expandedIndicatorWidth,
    expandedIndicatorHeight,
    expandedIndicatorHorizontalMargin,
    activeIndicatorEnabled,
    labelFontScalingEnabled,
    activeIndicatorLabelPadding,
    iconLabelHorizontalSpacing,
  ]);
}
