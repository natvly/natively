import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';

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
          alignment == other.alignment;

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
  );
}
