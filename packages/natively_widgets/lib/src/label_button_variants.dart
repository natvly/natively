part of 'text_button.dart';

/// A native filled or tonal action with a projected title and optional icon.
/// See [TextButton] for supported title and image content and shared styling.
class FilledButton extends _LabelButton {
  /// Creates a native filled button.
  const FilledButton({
    super.key,
    required super.onPressed,
    super.onLongPress,
    super.onHover,
    super.onFocusChange,
    super.style,
    super.android,
    super.ios,
    super.focusNode,
    super.autofocus,
    super.statesController,
    super.clipBehavior,
    required super.child,
  }) : _labelProfile = _LabelButton.filled;

  /// Creates a native filled tonal button.
  const FilledButton.tonal({
    super.key,
    required super.onPressed,
    super.onLongPress,
    super.onHover,
    super.onFocusChange,
    super.style,
    super.android,
    super.ios,
    super.focusNode,
    super.autofocus,
    super.statesController,
    super.clipBehavior,
    required super.child,
  }) : _labelProfile = _LabelButton.tonal;

  /// Creates a filled button with [label] and an optional [icon].
  factory FilledButton.icon({
    Key? key,
    required VoidCallback? onPressed,
    VoidCallback? onLongPress,
    ValueChanged<bool>? onHover,
    ValueChanged<bool>? onFocusChange,
    ButtonStyle? style,
    ButtonStyle? android,
    IOSButtonConfiguration? ios,
    FocusNode? focusNode,
    bool autofocus = false,
    WidgetStatesController? statesController,
    Widget? icon,
    IconAlignment? iconAlignment,
    Clip? clipBehavior = Clip.none,
    required Widget label,
  }) {
    return FilledButton(
      key: key,
      onPressed: onPressed,
      onLongPress: onLongPress,
      onHover: onHover,
      onFocusChange: onFocusChange,
      style: style,
      android: android,
      ios: ios,
      focusNode: focusNode,
      autofocus: autofocus,
      statesController: statesController,
      clipBehavior: clipBehavior,
      child: icon == null
          ? label
          : _NativeIconTitle(
              icon: icon,
              label: label,
              alignment: iconAlignment,
            ),
    );
  }

  /// Creates a tonal button with [label] and an optional [icon].
  factory FilledButton.tonalIcon({
    Key? key,
    required VoidCallback? onPressed,
    VoidCallback? onLongPress,
    ValueChanged<bool>? onHover,
    ValueChanged<bool>? onFocusChange,
    ButtonStyle? style,
    ButtonStyle? android,
    IOSButtonConfiguration? ios,
    FocusNode? focusNode,
    bool autofocus = false,
    WidgetStatesController? statesController,
    Widget? icon,
    IconAlignment? iconAlignment,
    Clip? clipBehavior = Clip.none,
    required Widget label,
  }) {
    return FilledButton.tonal(
      key: key,
      onPressed: onPressed,
      onLongPress: onLongPress,
      onHover: onHover,
      onFocusChange: onFocusChange,
      style: style,
      android: android,
      ios: ios,
      focusNode: focusNode,
      autofocus: autofocus,
      statesController: statesController,
      clipBehavior: clipBehavior,
      child: icon == null
          ? label
          : _NativeIconTitle(
              icon: icon,
              label: label,
              alignment: iconAlignment,
            ),
    );
  }

  /// Builds a style from literal colors and other admitted native button values.
  static ButtonStyle styleFrom({
    Color? foregroundColor,
    Color? backgroundColor,
    Color? disabledForegroundColor,
    Color? disabledBackgroundColor,
    Color? overlayColor,
    TextStyle? textStyle,
    EdgeInsetsGeometry? padding,
    Size? minimumSize,
    Size? fixedSize,
    Size? maximumSize,
    AlignmentGeometry? alignment,
    Color? iconColor,
    Color? disabledIconColor,
    double? iconSize,
    IconAlignment? iconAlignment,
    BorderSide? side,
    OutlinedBorder? shape,
    VisualDensity? visualDensity,
    MaterialTapTargetSize? tapTargetSize,
    bool? enableFeedback,
  }) => TextButton.styleFrom(
    foregroundColor: foregroundColor,
    backgroundColor: backgroundColor,
    disabledForegroundColor: disabledForegroundColor,
    disabledBackgroundColor: disabledBackgroundColor,
    overlayColor: overlayColor,
    textStyle: textStyle,
    padding: padding,
    minimumSize: minimumSize,
    fixedSize: fixedSize,
    maximumSize: maximumSize,
    alignment: alignment,
    iconColor: iconColor,
    disabledIconColor: disabledIconColor,
    iconSize: iconSize,
    iconAlignment: iconAlignment,
    side: side,
    shape: shape,
    visualDensity: visualDensity,
    tapTargetSize: tapTargetSize,
    enableFeedback: enableFeedback,
  );

  @override
  final int _labelProfile;
}

/// A native outlined action with a projected title and optional icon.
/// See [TextButton] for supported title and image content and shared styling.
class OutlinedButton extends _LabelButton {
  /// Creates a native outlined button.
  const OutlinedButton({
    super.key,
    required super.onPressed,
    super.onLongPress,
    super.onHover,
    super.onFocusChange,
    super.style,
    super.android,
    super.ios,
    super.focusNode,
    super.autofocus,
    super.statesController,
    super.clipBehavior = null,
    required super.child,
  });

  /// Creates a outlined button with [label] and an optional [icon].
  factory OutlinedButton.icon({
    Key? key,
    required VoidCallback? onPressed,
    VoidCallback? onLongPress,
    ValueChanged<bool>? onHover,
    ValueChanged<bool>? onFocusChange,
    ButtonStyle? style,
    ButtonStyle? android,
    IOSButtonConfiguration? ios,
    FocusNode? focusNode,
    bool autofocus = false,
    WidgetStatesController? statesController,
    Widget? icon,
    IconAlignment? iconAlignment,
    Clip? clipBehavior,
    required Widget label,
  }) {
    return OutlinedButton(
      key: key,
      onPressed: onPressed,
      onLongPress: onLongPress,
      onHover: onHover,
      onFocusChange: onFocusChange,
      style: style,
      android: android,
      ios: ios,
      focusNode: focusNode,
      autofocus: autofocus,
      statesController: statesController,
      clipBehavior: clipBehavior,
      child: icon == null
          ? label
          : _NativeIconTitle(
              icon: icon,
              label: label,
              alignment: iconAlignment,
            ),
    );
  }

  /// Builds a style from literal colors and other admitted native button values.
  static ButtonStyle styleFrom({
    Color? foregroundColor,
    Color? backgroundColor,
    Color? disabledForegroundColor,
    Color? disabledBackgroundColor,
    Color? overlayColor,
    TextStyle? textStyle,
    EdgeInsetsGeometry? padding,
    Size? minimumSize,
    Size? fixedSize,
    Size? maximumSize,
    AlignmentGeometry? alignment,
    Color? iconColor,
    Color? disabledIconColor,
    double? iconSize,
    IconAlignment? iconAlignment,
    BorderSide? side,
    OutlinedBorder? shape,
    VisualDensity? visualDensity,
    MaterialTapTargetSize? tapTargetSize,
    bool? enableFeedback,
  }) => TextButton.styleFrom(
    foregroundColor: foregroundColor,
    backgroundColor: backgroundColor,
    disabledForegroundColor: disabledForegroundColor,
    disabledBackgroundColor: disabledBackgroundColor,
    overlayColor: overlayColor,
    textStyle: textStyle,
    padding: padding,
    minimumSize: minimumSize,
    fixedSize: fixedSize,
    maximumSize: maximumSize,
    alignment: alignment,
    iconColor: iconColor,
    disabledIconColor: disabledIconColor,
    iconSize: iconSize,
    iconAlignment: iconAlignment,
    side: side,
    shape: shape,
    visualDensity: visualDensity,
    tapTargetSize: tapTargetSize,
    enableFeedback: enableFeedback,
  );

  @override
  int get _labelProfile => _LabelButton.outlined;
}

/// A native raised action with a projected title and optional icon.
/// See [TextButton] for supported title and image content and shared styling.
class ElevatedButton extends _LabelButton {
  /// Creates a native elevated button.
  const ElevatedButton({
    super.key,
    required super.onPressed,
    super.onLongPress,
    super.onHover,
    super.onFocusChange,
    super.style,
    super.android,
    super.ios,
    super.focusNode,
    super.autofocus,
    super.statesController,
    super.clipBehavior,
    required super.child,
  });

  /// Creates a elevated button with [label] and an optional [icon].
  factory ElevatedButton.icon({
    Key? key,
    required VoidCallback? onPressed,
    VoidCallback? onLongPress,
    ValueChanged<bool>? onHover,
    ValueChanged<bool>? onFocusChange,
    ButtonStyle? style,
    ButtonStyle? android,
    IOSButtonConfiguration? ios,
    FocusNode? focusNode,
    bool autofocus = false,
    WidgetStatesController? statesController,
    Widget? icon,
    IconAlignment? iconAlignment,
    Clip? clipBehavior = Clip.none,
    required Widget label,
  }) {
    return ElevatedButton(
      key: key,
      onPressed: onPressed,
      onLongPress: onLongPress,
      onHover: onHover,
      onFocusChange: onFocusChange,
      style: style,
      android: android,
      ios: ios,
      focusNode: focusNode,
      autofocus: autofocus,
      statesController: statesController,
      clipBehavior: clipBehavior,
      child: icon == null
          ? label
          : _NativeIconTitle(
              icon: icon,
              label: label,
              alignment: iconAlignment,
            ),
    );
  }

  /// Builds a style from literal colors and other admitted native button values.
  static ButtonStyle styleFrom({
    Color? foregroundColor,
    Color? backgroundColor,
    Color? disabledForegroundColor,
    Color? disabledBackgroundColor,
    Color? overlayColor,
    TextStyle? textStyle,
    EdgeInsetsGeometry? padding,
    Size? minimumSize,
    Size? fixedSize,
    Size? maximumSize,
    AlignmentGeometry? alignment,
    Color? iconColor,
    Color? disabledIconColor,
    double? iconSize,
    IconAlignment? iconAlignment,
    BorderSide? side,
    OutlinedBorder? shape,
    VisualDensity? visualDensity,
    MaterialTapTargetSize? tapTargetSize,
    bool? enableFeedback,
  }) => TextButton.styleFrom(
    foregroundColor: foregroundColor,
    backgroundColor: backgroundColor,
    disabledForegroundColor: disabledForegroundColor,
    disabledBackgroundColor: disabledBackgroundColor,
    overlayColor: overlayColor,
    textStyle: textStyle,
    padding: padding,
    minimumSize: minimumSize,
    fixedSize: fixedSize,
    maximumSize: maximumSize,
    alignment: alignment,
    iconColor: iconColor,
    disabledIconColor: disabledIconColor,
    iconSize: iconSize,
    iconAlignment: iconAlignment,
    side: side,
    shape: shape,
    visualDensity: visualDensity,
    tapTargetSize: tapTargetSize,
    enableFeedback: enableFeedback,
  );

  @override
  int get _labelProfile => _LabelButton.elevated;
}
