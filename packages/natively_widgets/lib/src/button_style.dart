import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';

import 'borders.dart';
import 'text_style.dart';
import 'widget_state.dart';

/// Shared native-button style. Null resolutions fall through to theme/defaults.
class ButtonStyle {
  const ButtonStyle({
    this.textStyle,
    this.backgroundColor,
    this.foregroundColor,
    this.overlayColor,
    this.padding,
    this.minimumSize,
    this.fixedSize,
    this.maximumSize,
    this.alignment,
    this.iconColor,
    this.iconSize,
    this.iconAlignment,
    this.side,
    this.shape,
    this.visualDensity,
    this.tapTargetSize,
    this.enableFeedback,
  });

  /// State-resolved label typography within the native button text subset; null falls through.
  final WidgetStateProperty<TextStyle?>? textStyle;

  /// State-resolved native background color; null preserves lower-priority styling.
  final WidgetStateProperty<Color?>? backgroundColor;

  /// State-resolved foreground for admitted button content; explicit content/iOS rules still apply.
  final WidgetStateProperty<Color?>? foregroundColor;

  /// Native contact/focus/hover feedback color input, not a Flutter ink-overlay renderer.
  final WidgetStateProperty<Color?>? overlayColor;

  /// State-resolved content insets; directional values use the local text direction.
  final WidgetStateProperty<EdgeInsetsGeometry?>? padding;

  /// Minimum outer size request after native fitting, subject to incoming constraints.
  final WidgetStateProperty<Size?>? minimumSize;

  /// Preferred fixed outer size, constrained by minimum/maximum and parent bounds.
  final WidgetStateProperty<Size?>? fixedSize;

  /// Maximum outer size request; null preserves the lower-priority/native sizing policy.
  final WidgetStateProperty<Size?>? maximumSize;

  /// Placement of native content within the allocated control; null keeps native defaults.
  final AlignmentGeometry? alignment;

  /// State-resolved icon tint, separate from label typography and subject to content overrides.
  final WidgetStateProperty<Color?>? iconColor;

  /// State-resolved icon size; null leaves the content/native default in effect.
  final WidgetStateProperty<double?>? iconSize;

  /// Native image/title ordering; null retains content or platform ordering.
  final IconAlignment? iconAlignment;

  /// State-resolved native border; only the admitted solid uniform border subset is usable.
  final WidgetStateProperty<BorderSide?>? side;

  /// Supported by the admitted iOS mapping only. Android rejects any explicit
  /// shape property so Material 3 Expressive retains its native stateful shape.
  /// Choose a native variant for shape intent, or [side] for a border.
  final WidgetStateProperty<OutlinedBorder?>? shape;

  /// Adjusts Dart-owned minimum constraints; null retains the native variant profile.
  final VisualDensity? visualDensity;

  /// Allocated native-control minimum size policy, not a separate invisible hit-test overlay.
  final MaterialTapTargetSize? tapTargetSize;

  /// Native feedback intent; null preserves the applicable native default.
  final bool? enableFeedback;

  /// Copies supplied non-null fields. Null retains a field; construct fresh data to clear overrides.
  ButtonStyle copyWith({
    WidgetStateProperty<TextStyle?>? textStyle,
    WidgetStateProperty<Color?>? backgroundColor,
    WidgetStateProperty<Color?>? foregroundColor,
    WidgetStateProperty<Color?>? overlayColor,
    WidgetStateProperty<EdgeInsetsGeometry?>? padding,
    WidgetStateProperty<Size?>? minimumSize,
    WidgetStateProperty<Size?>? fixedSize,
    WidgetStateProperty<Size?>? maximumSize,
    AlignmentGeometry? alignment,
    WidgetStateProperty<Color?>? iconColor,
    WidgetStateProperty<double?>? iconSize,
    IconAlignment? iconAlignment,
    WidgetStateProperty<BorderSide?>? side,
    WidgetStateProperty<OutlinedBorder?>? shape,
    VisualDensity? visualDensity,
    MaterialTapTargetSize? tapTargetSize,
    bool? enableFeedback,
  }) => ButtonStyle(
    textStyle: textStyle ?? this.textStyle,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    foregroundColor: foregroundColor ?? this.foregroundColor,
    overlayColor: overlayColor ?? this.overlayColor,
    padding: padding ?? this.padding,
    minimumSize: minimumSize ?? this.minimumSize,
    fixedSize: fixedSize ?? this.fixedSize,
    maximumSize: maximumSize ?? this.maximumSize,
    alignment: alignment ?? this.alignment,
    iconColor: iconColor ?? this.iconColor,
    iconSize: iconSize ?? this.iconSize,
    iconAlignment: iconAlignment ?? this.iconAlignment,
    side: side ?? this.side,
    shape: shape ?? this.shape,
    visualDensity: visualDensity ?? this.visualDensity,
    tapTargetSize: tapTargetSize ?? this.tapTargetSize,
    enableFeedback: enableFeedback ?? this.enableFeedback,
  );

  /// Fills this style's null fields from style; existing fields on this object win.
  /// This combines property objects, not each resolved state's values. Null returns this.
  ButtonStyle merge(ButtonStyle? style) => style == null
      ? this
      : copyWith(
          textStyle: textStyle ?? style.textStyle,
          backgroundColor: backgroundColor ?? style.backgroundColor,
          foregroundColor: foregroundColor ?? style.foregroundColor,
          overlayColor: overlayColor ?? style.overlayColor,
          padding: padding ?? style.padding,
          minimumSize: minimumSize ?? style.minimumSize,
          fixedSize: fixedSize ?? style.fixedSize,
          maximumSize: maximumSize ?? style.maximumSize,
          alignment: alignment ?? style.alignment,
          iconColor: iconColor ?? style.iconColor,
          iconSize: iconSize ?? style.iconSize,
          iconAlignment: iconAlignment ?? style.iconAlignment,
          side: side ?? style.side,
          shape: shape ?? style.shape,
          visualDensity: visualDensity ?? style.visualDensity,
          tapTargetSize: tapTargetSize ?? style.tapTargetSize,
          enableFeedback: enableFeedback ?? style.enableFeedback,
        );

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ButtonStyle &&
          textStyle == other.textStyle &&
          backgroundColor == other.backgroundColor &&
          foregroundColor == other.foregroundColor &&
          overlayColor == other.overlayColor &&
          padding == other.padding &&
          minimumSize == other.minimumSize &&
          fixedSize == other.fixedSize &&
          maximumSize == other.maximumSize &&
          alignment == other.alignment &&
          iconColor == other.iconColor &&
          iconSize == other.iconSize &&
          iconAlignment == other.iconAlignment &&
          side == other.side &&
          shape == other.shape &&
          visualDensity == other.visualDensity &&
          tapTargetSize == other.tapTargetSize &&
          enableFeedback == other.enableFeedback;

  @override
  int get hashCode => Object.hash(
    textStyle,
    backgroundColor,
    foregroundColor,
    overlayColor,
    padding,
    minimumSize,
    fixedSize,
    maximumSize,
    alignment,
    iconColor,
    iconSize,
    iconAlignment,
    side,
    shape,
    visualDensity,
    tapTargetSize,
    enableFeedback,
  );
}

/// Native title/image order; semantic leading/trailing follows local direction.
enum IconAlignment {
  /// Places the icon on the leading side of the label.
  start,

  /// Places the icon on the trailing side of the label.
  end,
}

/// Explicit minimum allocated control size; defaults retain the native profile.
enum MaterialTapTargetSize {
  /// Requests a 48 by 48 logical-pixel base minimum where admitted. Button
  /// density can adjust that minimum, and parent constraints still apply.
  padded,

  /// Adds no padded minimum. The control's fitting policy and layout
  /// constraints still determine the actual size.
  shrinkWrap,
}

/// A per-axis adjustment to Dart-owned control constraints.
///
/// Density affects the allocation rules of the consuming control. It does not
/// scale the label, icon, or native artwork.
class VisualDensity {
  /// Starts at zero adjustment on both axes. Each input must be finite and
  /// between [minimumDensity] and [maximumDensity], inclusive.
  const VisualDensity({this.horizontal = 0, this.vertical = 0})
    : assert(horizontal >= -4 && horizontal <= 4),
      assert(vertical >= -4 && vertical <= 4);

  /// Lowest allowed density on either axis.
  static const minimumDensity = -4.0;

  /// Highest allowed density on either axis.
  static const maximumDensity = 4.0;

  /// Zero adjustment on both axes.
  static const standard = VisualDensity();

  /// Reduces the base minimum by 4 logical pixels on each axis.
  static const comfortable = VisualDensity(horizontal: -1, vertical: -1);

  /// Reduces the base minimum by 8 logical pixels on each axis.
  static const compact = VisualDensity(horizontal: -2, vertical: -2);

  /// Density units applied to width. Positive values increase the minimum.
  final double horizontal;

  /// Density units applied to height. Positive values increase the minimum.
  final double vertical;

  /// The unclamped adjustment, at four logical pixels per density unit.
  Offset get baseSizeAdjustment => Offset(horizontal * 4, vertical * 4);

  /// Replaces the specified axes. Null arguments retain their current values.
  VisualDensity copyWith({double? horizontal, double? vertical}) =>
      VisualDensity(
        horizontal: horizontal ?? this.horizontal,
        vertical: vertical ?? this.vertical,
      );

  /// Adjusts each minimum by [baseSizeAdjustment] and clamps it between zero
  /// and that axis's original maximum. Both maxima are preserved.
  BoxConstraints effectiveConstraints(BoxConstraints constraints) {
    final adjustment = baseSizeAdjustment;
    return constraints.copyWith(
      minWidth: (constraints.minWidth + adjustment.dx).clamp(
        0,
        constraints.maxWidth,
      ),
      minHeight: (constraints.minHeight + adjustment.dy).clamp(
        0,
        constraints.maxHeight,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is VisualDensity &&
      horizontal == other.horizontal &&
      vertical == other.vertical;

  @override
  int get hashCode => Object.hash(horizontal, vertical);
}
