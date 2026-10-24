part of 'text_button.dart';

/// UIKit control sizing; Android keeps its Material sizing.
enum IOSControlSize { mini, small, medium, large }

/// UIKit appearance factories. Explicit glass styles require iOS 26 or later.
enum IOSIconButtonAppearance {
  plain,
  gray,
  tinted,
  filled,
  borderless,
  bordered,
  borderedTinted,
  borderedProminent,
  glass,
  prominentGlass,
  clearGlass,
  prominentClearGlass,
}

enum IOSButtonCornerStyle { fixed, dynamic, small, medium, large, capsule }

/// Native state overrides, in disabled/highlighted/selected/focused priority.
/// The first matching supplied color wins; otherwise the base color applies.
/// UIKit resolves these without a Dart round trip during contact.
class IOSButtonStateColors {
  const IOSButtonStateColors({
    this.disabled,
    this.highlighted,
    this.selected,
    this.focused,
  });

  final Color? disabled;
  final Color? highlighted;
  final Color? selected;
  final Color? focused;

  @override
  bool operator ==(Object other) =>
      other is IOSButtonStateColors &&
      disabled == other.disabled &&
      highlighted == other.highlighted &&
      selected == other.selected &&
      focused == other.focused;

  @override
  int get hashCode => Object.hash(disabled, highlighted, selected, focused);
}

/// Context-specific iOS configuration for an IconButton.
/// Standalone controls accept IOSIconButtonStyle; AppBar actions accept
/// IOSBarItemStyle. Android validates context but keeps Material rendering.
sealed class IOSIconButtonConfiguration {
  const IOSIconButtonConfiguration();
}

/// Explicit UIKit styling, independent of Android's ButtonStyle.
/// Explicit iOS fields override shared Icon fields; null retains the shared
/// value where applicable, then the native default.
final class IOSIconButtonStyle extends IOSIconButtonConfiguration {
  const IOSIconButtonStyle({
    this.controlSize,
    this.symbolSize,
    this.symbolWeight,
    this.appearance,
    this.foregroundColor,
    this.backgroundColor,
    this.foregroundStateColors,
    this.backgroundStateColors,
    this.contentInsets,
    this.cornerStyle,
    this.cornerRadius,
    this.borderColor,
    this.borderWidth,
  });

  final IOSControlSize? controlSize;

  /// SF Symbol point size, overriding Icon.size independently of control size.
  final double? symbolSize;

  /// SF Symbol weight, overriding Icon.fontWeight on iOS.
  final FontWeight? symbolWeight;

  /// Null retains the constructor profile. Glass values require iOS 26+.
  final IOSIconButtonAppearance? appearance;

  /// UIKit base colors, including its native state transformations.
  final Color? foregroundColor;
  final Color? backgroundColor;
  final IOSButtonStateColors? foregroundStateColors;
  final IOSButtonStateColors? backgroundStateColors;

  /// Nonnegative finite insets. Null preserves the factory defaults.
  final EdgeInsetsGeometry? contentInsets;
  final IOSButtonCornerStyle? cornerStyle;

  /// Requires fixed or dynamic cornerStyle; measured in logical points.
  final double? cornerRadius;

  /// Requires borderWidth. Null keeps the factory stroke color.
  final Color? borderColor;
  final double? borderWidth;

  bool get _requiresNativeStyle =>
      appearance != null ||
      foregroundColor != null ||
      backgroundColor != null ||
      foregroundStateColors != null ||
      backgroundStateColors != null ||
      contentInsets != null ||
      cornerStyle != null ||
      cornerRadius != null ||
      borderColor != null ||
      borderWidth != null;

  @override
  bool operator ==(Object other) =>
      other is IOSIconButtonStyle &&
      controlSize == other.controlSize &&
      symbolSize == other.symbolSize &&
      symbolWeight == other.symbolWeight &&
      appearance == other.appearance &&
      foregroundColor == other.foregroundColor &&
      backgroundColor == other.backgroundColor &&
      foregroundStateColors == other.foregroundStateColors &&
      backgroundStateColors == other.backgroundStateColors &&
      contentInsets == other.contentInsets &&
      cornerStyle == other.cornerStyle &&
      cornerRadius == other.cornerRadius &&
      borderColor == other.borderColor &&
      borderWidth == other.borderWidth;

  @override
  int get hashCode => Object.hash(
    controlSize,
    symbolSize,
    symbolWeight,
    appearance,
    foregroundColor,
    backgroundColor,
    foregroundStateColors,
    backgroundStateColors,
    contentInsets,
    cornerStyle,
    cornerRadius,
    borderColor,
    borderWidth,
  );
}

/// Styling for a system AppBar item, never a standalone button.
/// iOS 26+ owns the shared background; Android menu actions are unchanged.
final class IOSBarItemStyle extends IOSIconButtonConfiguration {
  const IOSBarItemStyle.shared() : _kind = 0, fill = null;

  const IOSBarItemStyle.standalone() : _kind = 1, fill = null;

  const IOSBarItemStyle.prominent({this.fill}) : _kind = 2;

  final int _kind;

  /// Prominent background tint. Null preserves UIKit's native default.
  /// UIKit chooses glyph contrast independently of Icon.color.
  final Color? fill;

  bool get _isolated => _kind != 0;
  bool get _prominent => _kind == 2;

  @override
  bool operator ==(Object other) =>
      other is IOSBarItemStyle && _kind == other._kind && fill == other.fill;

  @override
  int get hashCode => Object.hash(_kind, fill);
}

/// A native icon control. AppBar hosts the default variant as a system item.
class IconButton extends TextButton {
  const IconButton({
    super.key,
    this.iconSize,
    this.ios,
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
    this.ios,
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
    this.ios,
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
    this.ios,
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

  /// IOSIconButtonStyle selects standalone native styling instead of Material
  /// style/theme. IOSBarItemStyle configures an AppBar action. Android preserves
  /// its Material style sources; either platform rejects a wrong-context case.
  final IOSIconButtonConfiguration? ios;

  IOSIconButtonStyle? get _iosStyle =>
      ios is IOSIconButtonStyle ? ios as IOSIconButtonStyle : null;

  IOSBarItemStyle? get _iosBarItem =>
      ios is IOSBarItemStyle ? ios as IOSBarItemStyle : null;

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

  void _validatePlatformStyle() {
    final nativeStyle = _iosStyle;
    if (nativeStyle == null) return;

    if (iconSize != null ||
        color != null ||
        disabledColor != null ||
        focusColor != null ||
        hoverColor != null ||
        highlightColor != null ||
        padding != null ||
        alignment != null ||
        constraints != null ||
        visualDensity != null ||
        enableFeedback != null) {
      throw UnsupportedError(
        'ios: IOSIconButtonStyle cannot be combined with top-level visual overrides. '
        'Use style for Android, ios for iOS, and Icon for shared properties.',
      );
    }

    for (final value in [nativeStyle.cornerRadius, nativeStyle.borderWidth]) {
      if (value != null && (!value.isFinite || value < 0)) {
        throw ArgumentError(
          'iOS radius and border width must be finite and nonnegative.',
        );
      }
    }
    if (nativeStyle.borderColor != null && nativeStyle.borderWidth == null) {
      throw ArgumentError('borderColor requires an explicit borderWidth.');
    }
    if (nativeStyle.cornerRadius != null &&
        nativeStyle.cornerStyle != IOSButtonCornerStyle.fixed &&
        nativeStyle.cornerStyle != IOSButtonCornerStyle.dynamic) {
      throw ArgumentError(
        'cornerRadius requires fixed or dynamic cornerStyle.',
      );
    }
    final insets = nativeStyle.contentInsets?.resolve(TextDirection.ltr);
    if (insets != null &&
        [
          insets.left,
          insets.top,
          insets.right,
          insets.bottom,
        ].any((value) => !value.isFinite || value < 0)) {
      throw ArgumentError(
        'IOSIconButtonStyle.contentInsets must be finite and nonnegative.',
      );
    }
    final size = nativeStyle.symbolSize;
    if (size != null && (!size.isFinite || size <= 0 || size > 4096)) {
      throw ArgumentError.value(
        size,
        'IOSIconButtonStyle.symbolSize',
        'Must be finite and in (0, 4096].',
      );
    }
  }

  void _validateHosted() {
    if (_iosBarItem?._prominent == true && color != null) {
      throw UnsupportedError(
        'On a prominent AppBar action UIKit chooses the glyph colour; '
        'IconButton.color cannot be used. Use '
        'ios: IOSBarItemStyle.prominent(fill: X) to colour the item.',
      );
    }
    final unsupported = <String>[
      if (_iosStyle != null) 'ios: IOSIconButtonStyle',
      if (style != null) 'style',
      if (iconSize != null) 'iconSize',
      if (padding != null) 'padding',
      if (alignment != null) 'alignment',
      if (constraints != null) 'constraints',
      if (visualDensity != null) 'visualDensity',
      if (disabledColor != null) 'disabledColor',
      if (focusColor != null) 'focusColor',
      if (hoverColor != null) 'hoverColor',
      if (highlightColor != null) 'highlightColor',
      if (onLongPress != null) 'onLongPress',
      if (onHover != null) 'onHover',
      if (focusNode != null) 'focusNode',
      if (statesController != null) 'statesController',
      if (enableFeedback != null) 'enableFeedback',
      if (_profile != 1) 'constructor profile (use IconButton)',
      if (autofocus) 'autofocus',
    ];
    if (unsupported.isNotEmpty) {
      throw UnsupportedError(
        'AppBar actions do not admit IconButton parameters: ${unsupported.join(', ')}. '
        'Use Icon.color or IconButton.color for glyph tint, and ios: IOSBarItemStyle '
        'for admitted iOS bar-item styling. '
        'For a coloured AppBar action on iOS, use ios: IOSBarItemStyle.prominent(fill: X).',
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
