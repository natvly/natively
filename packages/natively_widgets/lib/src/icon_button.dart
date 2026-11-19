part of 'text_button.dart';

/// UIKit control sizing; Android keeps its Material sizing.
enum IOSControlSize { mini, small, medium, large }

/// UIKit appearance factories. Explicit glass styles require iOS 26 or later.
enum IOSButtonAppearance {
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

/// iOS configuration shared by the admitted button variants.
/// IOSButtonStyle configures a native control standalone or in either AppBar
/// slot. IOSBarItemStyle explicitly requests a system toolbar item. Android
/// validates context but keeps Material rendering.
sealed class IOSButtonConfiguration {
  const IOSButtonConfiguration();
}

/// Explicit UIKit styling, independent of Android's ButtonStyle.
/// Explicit iOS configuration takes precedence over shared ButtonStyle/theme.
/// Its foregroundColor colors the symbol and label together, overriding
/// Icon.color and label colors. Omit it to use Icon.color and TextStyle.color
/// independently. Null fields retain applicable content and native defaults.
final class IOSButtonStyle extends IOSButtonConfiguration {
  const IOSButtonStyle({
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
  final IOSButtonAppearance? appearance;

  /// Whole-control foreground, including UIKit's native state transformations.
  /// Overrides both Icon.color and label/run colors; omit for separate colors.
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
      other is IOSButtonStyle &&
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

/// Compatibility names for existing icon-button callers.
typedef IOSIconButtonConfiguration = IOSButtonConfiguration;

typedef IOSIconButtonStyle = IOSButtonStyle;

typedef IOSIconButtonAppearance = IOSButtonAppearance;

/// Styling for a hosted AppBar item, never a standalone button.
/// Prominent configured content sits inside a native prominent bar item;
/// UIKit supplies its toolbar background and interaction.
/// iOS 26+ owns the shared background; Android menu actions are unchanged.
final class IOSBarItemStyle extends IOSButtonConfiguration {
  const IOSBarItemStyle.shared() : _kind = 0, fill = null;

  const IOSBarItemStyle.standalone() : _kind = 1, fill = null;

  const IOSBarItemStyle.prominent({this.fill}) : _kind = 2;

  final int _kind;

  /// Prominent background tint. Null preserves UIKit's native default.
  /// System icon items use UIKit-chosen glyph contrast. Configured text buttons
  /// retain their normal foreground precedence, including explicit Icon.color.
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
/// Passive live content also works in the body when the parent supplies finite
/// maximum width and height, for example with ConstrainedBox. Dart owns its outer
/// frame; the existing native button fitter allocates its content. See ADR-0045.
/// A local style foreground also supplies its icon color before the nearest
/// IconButtonTheme is merged. Explicit icon color and iOS content overrides keep
/// their existing precedence. Clearing overrides restores the next native/theme
/// source; a null onPressed keeps the control disabled, including menu triggers.
/// Composed content may contain passive Icons. Subtree capability 3 admits
/// inherited size and color. Older hosts require explicit values for both.
/// Native feedback belongs to the enclosing button (ADR-0045).
class IconButton extends NativeControl {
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
    required this.onPressed,
    this.onHover,
    this.onLongPress,
    this.focusNode,
    this.autofocus = false,
    this.tooltip,
    this.enableFeedback,
    this.style,
    this.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 1;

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
    required this.onPressed,
    this.onHover,
    this.onLongPress,
    this.focusNode,
    this.autofocus = false,
    this.tooltip,
    this.enableFeedback,
    this.style,
    this.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 2;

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
    required this.onPressed,
    this.onHover,
    this.onLongPress,
    this.focusNode,
    this.autofocus = false,
    this.tooltip,
    this.enableFeedback,
    this.style,
    this.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 3;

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
    required this.onPressed,
    this.onHover,
    this.onLongPress,
    this.focusNode,
    this.autofocus = false,
    this.tooltip,
    this.enableFeedback,
    this.style,
    this.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 4;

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

  final IOSButtonConfiguration? ios;
  final VoidCallback? onPressed;

  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHover;
  final FocusNode? focusNode;
  final bool autofocus;
  final ButtonStyle? style;
  final WidgetStatesController? statesController;

  // These readable defaults were previously inherited from TextButton. They
  // remain public without adding new constructor parameters.
  ValueChanged<bool>? get onFocusChange => null;
  Clip? get clipBehavior => Clip.none;
  bool? get isSemanticButton => true;

  /// Whether the nearest active native host supplies composed icon defaults.
  ///
  /// This experimental Natively extension reads the existing host snapshot
  /// without subscribing. Detached or inactive contexts, missing snapshots,
  /// and unrecognized host versions return false. Placement, composition and
  /// menu declarations remain subject to their own admission checks.
  static bool supportsComposedIconDefaults(BuildContext context) {
    if (context is! Element || !context.isActive) return false;

    final root = _nearestNativeControlRoot(context);
    return root != null &&
        root.isActive &&
        root.measurementContext?.appBarSubtreeVersion == 3;
  }

  IOSButtonStyle? get _iosStyle =>
      ios is IOSButtonStyle ? ios as IOSButtonStyle : null;

  @override
  Widget get child => isSelected == true ? selectedIcon ?? icon : icon;

  @override
  Map<String, Function> get callbacks => {
    'onPressed': ?onPressed,
    'onLongPress': ?onLongPress,
  };

  @override
  Map<String, NativeValue> get properties =>
      throw StateError('IconButton requires mounted projected content.');

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    if (context is! _ConfiguredButtonElement) {
      throw StateError('IconButton requires its configured element.');
    }
    context.ensureNativeConfigurationReady();
    return context.configuredProperties;
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _ConfiguredButtonLayoutNode(root);

  @override
  NativeControlElement createElement() => _ConfiguredButtonElement(this);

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
    final resolved = style?.merge(legacy) ?? legacy;
    // Flutter's IconButton promotes its local foreground into iconColor before
    // merging the nearest theme. A theme icon color must not mask that override.
    return resolved.iconColor == null
        ? resolved.copyWith(iconColor: resolved.foregroundColor)
        : resolved;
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
        'ios: IOSButtonStyle cannot be combined with top-level visual overrides. '
        'Use style for Android, ios for iOS, and Icon for shared properties.',
      );
    }
  }

  bool _requiresHostedControl({required bool useBarItemAppearance}) =>
      _iosStyle != null ||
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
      onFocusChange != null ||
      focusNode != null ||
      statesController != null ||
      enableFeedback != null ||
      (_profile != 1 && !useBarItemAppearance) ||
      autofocus ||
      (clipBehavior ?? Clip.none) != Clip.none ||
      isSemanticButton == false;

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
