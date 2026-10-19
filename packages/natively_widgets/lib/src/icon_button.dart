part of 'text_button.dart';

/// A native icon control. AppBar hosts the default variant as a system item.
class IconButton extends TextButton {
  const IconButton({
    super.key,
    this.iconSize,
    this.visualDensity,
    this.padding,
    this.alignment,
    this.constraints,
    this.color,
    this.disabledColor,
    this.focusColor,
    this.hoverColor,
    this.highlightColor,
    required super.onPressed,
    super.onHover,
    super.onLongPress,
    super.focusNode,
    super.autofocus = false,
    this.tooltip,
    this.enableFeedback,
    super.style,
    super.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 1,
       super(child: const Text(''));

  const IconButton.filled({
    super.key,
    this.iconSize,
    this.visualDensity,
    this.padding,
    this.alignment,
    this.constraints,
    this.color,
    this.disabledColor,
    this.focusColor,
    this.hoverColor,
    this.highlightColor,
    required super.onPressed,
    super.onHover,
    super.onLongPress,
    super.focusNode,
    super.autofocus = false,
    this.tooltip,
    this.enableFeedback,
    super.style,
    super.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 2,
       super(child: const Text(''));

  const IconButton.filledTonal({
    super.key,
    this.iconSize,
    this.visualDensity,
    this.padding,
    this.alignment,
    this.constraints,
    this.color,
    this.disabledColor,
    this.focusColor,
    this.hoverColor,
    this.highlightColor,
    required super.onPressed,
    super.onHover,
    super.onLongPress,
    super.focusNode,
    super.autofocus = false,
    this.tooltip,
    this.enableFeedback,
    super.style,
    super.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 3,
       super(child: const Text(''));

  const IconButton.outlined({
    super.key,
    this.iconSize,
    this.visualDensity,
    this.padding,
    this.alignment,
    this.constraints,
    this.color,
    this.disabledColor,
    this.focusColor,
    this.hoverColor,
    this.highlightColor,
    required super.onPressed,
    super.onHover,
    super.onLongPress,
    super.focusNode,
    super.autofocus = false,
    this.tooltip,
    this.enableFeedback,
    super.style,
    super.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 4,
       super(child: const Text(''));

  final int _profile;
  final double? iconSize;
  final VisualDensity? visualDensity;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry? alignment;
  final BoxConstraints? constraints;

  final Color? color;
  final Color? disabledColor;
  final Color? focusColor;
  final Color? hoverColor;
  final Color? highlightColor;
  final String? tooltip;
  final bool? enableFeedback;
  final bool? isSelected;
  final Widget? selectedIcon;
  final Widget icon;

  @override
  Widget get child => _NativeIconTitle(
    icon: isSelected == true ? selectedIcon ?? icon : icon,
    label: const Text(''),
  );

  @override
  bool get enabled => onPressed != null;

  @override
  NativeViewType get viewType => const NativeViewType('IconButton');

  ButtonStyle get _localStyle {
    final bounds = constraints;
    final legacy = styleFrom(
      foregroundColor: color,
      disabledForegroundColor: disabledColor,
      focusColor: focusColor,
      hoverColor: hoverColor,
      highlightColor: highlightColor,
      iconSize: iconSize,
      padding: padding,
      alignment: alignment,
      visualDensity: visualDensity,
      enableFeedback: enableFeedback,
      minimumSize: bounds?.smallest,
      maximumSize: bounds?.biggest,
    );
    return style?.merge(legacy) ?? legacy;
  }

  void _validateHosted() {
    if (_profile != 1 ||
        style != null ||
        iconSize != null ||
        padding != null ||
        alignment != null ||
        constraints != null ||
        visualDensity != null ||
        disabledColor != null ||
        focusColor != null ||
        hoverColor != null ||
        highlightColor != null ||
        onLongPress != null ||
        onHover != null ||
        focusNode != null ||
        autofocus ||
        statesController != null ||
        enableFeedback != null) {
      throw UnsupportedError(
        'AppBar actions admit only default IconButton image, tint, selection, '
        'enabled state, tooltip and onPressed.',
      );
    }
  }

  static ButtonStyle styleFrom({
    Color? foregroundColor,
    Color? backgroundColor,
    Color? disabledForegroundColor,
    Color? disabledBackgroundColor,
    Color? focusColor,
    Color? hoverColor,
    Color? highlightColor,
    Color? overlayColor,
    Size? minimumSize,
    Size? fixedSize,
    Size? maximumSize,
    double? iconSize,
    BorderSide? side,
    OutlinedBorder? shape,
    EdgeInsetsGeometry? padding,
    VisualDensity? visualDensity,
    MaterialTapTargetSize? tapTargetSize,
    bool? enableFeedback,
    AlignmentGeometry? alignment,
  }) {
    final base = TextButton.styleFrom(
      foregroundColor: foregroundColor,
      backgroundColor: backgroundColor,
      disabledForegroundColor: disabledForegroundColor,
      disabledBackgroundColor: disabledBackgroundColor,
      overlayColor: overlayColor,
      minimumSize: minimumSize,
      fixedSize: fixedSize,
      maximumSize: maximumSize,
      iconSize: iconSize,
      side: side,
      shape: shape,
      padding: padding,
      visualDensity: visualDensity,
      tapTargetSize: tapTargetSize,
      enableFeedback: enableFeedback,
      alignment: alignment,
    );
    if (focusColor == null && hoverColor == null && highlightColor == null) {
      return base;
    }
    return base.copyWith(
      overlayColor: _TextButtonOverlay.withStateColors(
        fallback: base.overlayColor,
        focusColor: focusColor,
        hoverColor: hoverColor,
        highlightColor: highlightColor,
      ),
    );
  }
}
