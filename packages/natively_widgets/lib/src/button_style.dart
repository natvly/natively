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

  final WidgetStateProperty<TextStyle?>? textStyle;
  final WidgetStateProperty<Color?>? backgroundColor;
  final WidgetStateProperty<Color?>? foregroundColor;
  final WidgetStateProperty<Color?>? overlayColor;
  final WidgetStateProperty<EdgeInsetsGeometry?>? padding;
  final WidgetStateProperty<Size?>? minimumSize;
  final WidgetStateProperty<Size?>? fixedSize;
  final WidgetStateProperty<Size?>? maximumSize;
  final AlignmentGeometry? alignment;
  final WidgetStateProperty<Color?>? iconColor;
  final WidgetStateProperty<double?>? iconSize;
  final IconAlignment? iconAlignment;
  final WidgetStateProperty<BorderSide?>? side;

  /// Supported by the admitted iOS mapping only. Android rejects any explicit
  /// shape property so Material 3 Expressive retains its native stateful shape.
  /// Choose a native variant for shape intent, or [side] for a border.
  final WidgetStateProperty<OutlinedBorder?>? shape;
  final VisualDensity? visualDensity;
  final MaterialTapTargetSize? tapTargetSize;
  final bool? enableFeedback;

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
enum IconAlignment { start, end }

/// Explicit minimum allocated control size; defaults retain the native profile.
enum MaterialTapTargetSize { padded, shrinkWrap }

/// Flutter's density value arithmetic, applied to Dart-owned constraints.
class VisualDensity {
  const VisualDensity({this.horizontal = 0, this.vertical = 0})
    : assert(horizontal >= -4 && horizontal <= 4),
      assert(vertical >= -4 && vertical <= 4);

  static const minimumDensity = -4.0;
  static const maximumDensity = 4.0;
  static const standard = VisualDensity();
  static const comfortable = VisualDensity(horizontal: -1, vertical: -1);
  static const compact = VisualDensity(horizontal: -2, vertical: -2);

  final double horizontal;
  final double vertical;

  Offset get baseSizeAdjustment => Offset(horizontal * 4, vertical * 4);

  VisualDensity copyWith({double? horizontal, double? vertical}) =>
      VisualDensity(
        horizontal: horizontal ?? this.horizontal,
        vertical: vertical ?? this.vertical,
      );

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
