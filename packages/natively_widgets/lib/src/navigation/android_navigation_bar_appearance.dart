import 'package:natively_foundation/natively_foundation.dart';

import '../borders.dart';
import '../widget_state.dart';

/// Material label resources applied by Android's native navigation bar.
enum AndroidNavigationBarLabelStyle { small, medium, large }

/// Optional appearance for the retained Android Material navigation bar.
///
/// Use it in `NavigationBarThemeData.android`. Null fields use the corresponding
/// component or app theme defaults.
final class AndroidNavigationBarAppearance {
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
  });

  /// A fill-only [StadiumBorder] or [RoundedRectangleBorder] with circular corners.
  final OutlinedBorder? indicatorShape;

  /// Mirrors asymmetric indicator corners with the ambient text direction.
  final bool mirrorIndicatorShapeInRtl;

  /// Native ripple paint. Resolves press, focus, hover and idle for selected
  /// and ordinary items. Null results inherit the corresponding native color.
  final WidgetStateProperty<Color?>? rippleColor;

  final AndroidNavigationBarLabelStyle? activeLabelStyle;
  final AndroidNavigationBarLabelStyle? inactiveLabelStyle;

  /// Tint resolved separately for disabled, selected and ordinary items.
  final WidgetStateProperty<Color?>? labelColor;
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
      other.labelMaxLines == labelMaxLines;

  @override
  int get hashCode => Object.hash(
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
  );
}
