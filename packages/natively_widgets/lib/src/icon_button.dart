part of 'text_button.dart';

/// UIKit control sizing; Android keeps its Material sizing.
enum IOSControlSize {
  /// UIKit's smallest button-size preset.
  mini,

  /// UIKit's small preset, above [mini].
  small,

  /// UIKit's medium preset, between [small] and [large].
  medium,

  /// UIKit's largest button-size preset.
  large,
}

/// UIKit appearance factories.
///
/// Glass uses its native appearance on iOS 26+. On older iOS versions, [glass]
/// and [clearGlass] use [plain], and the two prominent glass styles use [filled].
enum IOSButtonAppearance {
  /// Plain UIKit content with no requested tinted or filled background.
  plain,

  /// UIKit's gray-background configuration.
  gray,

  /// UIKit's tint-derived background configuration.
  tinted,

  /// UIKit's filled configuration for stronger emphasis.
  filled,

  /// Selects UIKit's separate borderless configuration.
  borderless,

  /// Selects UIKit's standard bordered configuration.
  bordered,

  /// Selects UIKit's tinted bordered configuration.
  borderedTinted,

  /// Selects UIKit's prominent bordered configuration.
  borderedProminent,

  /// Standard Liquid Glass on iOS 26 and later. Falls back to [plain].
  /// Use a fill-capable appearance to specify a literal background color.
  glass,

  /// Prominent Liquid Glass on iOS 26 and later. Falls back to [filled].
  prominentGlass,

  /// Clear Liquid Glass on iOS 26 and later. Falls back to [plain].
  /// Use a fill-capable appearance to specify a literal background color.
  clearGlass,

  /// Prominent clear Liquid Glass on iOS 26 and later. Falls back to [filled].
  prominentClearGlass,
}

/// UIKit corner policy for [IOSButtonStyle], independent of Android styling.
///
/// An explicit corner radius requires [fixed] or [dynamic]; other policies let
/// UIKit choose the corresponding native corner shape.
enum IOSButtonCornerStyle {
  /// Preserves the configured corner radius as the control size changes.
  fixed,

  /// Lets UIKit adjust the configured radius for the control size.
  dynamic,

  /// Uses UIKit's small corner-radius preset.
  small,

  /// Uses UIKit's medium corner-radius preset.
  medium,

  /// Uses UIKit's large corner-radius preset.
  large,

  /// Uses UIKit's capsule shape, with the radius determined by the control.
  capsule,
}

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

  /// Override for a disabled control. Wins over other supplied matching states.
  final Color? disabled;

  /// Override for UIKit's highlighted state during native interaction.
  final Color? highlighted;

  /// Override for an already selected control. Setting a color does not
  /// change selection.
  final Color? selected;

  /// Override for UIKit focus. Setting a color does not request focus.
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
/// IOSButtonStyle configures an ordinary native control. AppBar IconButton
/// slots use IOSBarItemStyle. Android validates context and keeps Material
/// rendering.
sealed class IOSButtonConfiguration {
  const IOSButtonConfiguration();
}

/// Explicit UIKit styling, independent of Android's ButtonStyle.
/// An explicit iOS branch excludes the legacy button style on iOS.
/// Its foregroundColor colors the symbol and label together, overriding
/// Icon.color and label colors. Omit it to use Icon.color and TextStyle.color
/// independently. Null fields retain applicable content and native defaults.
final class IOSButtonStyle extends IOSButtonConfiguration {
  const IOSButtonStyle({
    this.controlSize,
    this.visualSize,
    this.minimumTapTargetSize,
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

  /// Native control size. Null preserves the constructor's native sizing policy.
  final IOSControlSize? controlSize;

  /// Preferred size of the standalone button's painted surface, in points.
  /// Null uses the native fit. Parent constraints take precedence.
  final Size? visualSize;

  /// Minimum size of the standalone button's hit area, in points.
  /// The painted surface stays centered. Null adds no minimum.
  final Size? minimumTapTargetSize;

  /// SF Symbol point size, overriding Icon.size independently of control size.
  final double? symbolSize;

  /// SF Symbol weight, overriding Icon.fontWeight on iOS.
  final FontWeight? symbolWeight;

  /// Null retains the constructor profile. See [IOSButtonAppearance] for the
  /// fallback on older iOS versions.
  final IOSButtonAppearance? appearance;

  /// Whole-control foreground, including UIKit's native state transformations.
  /// Overrides both Icon.color and label/run colors; omit for separate colors.
  final Color? foregroundColor;

  /// UIKit's base background color, with native state transformations.
  final Color? backgroundColor;

  /// Optional native state overrides for foreground, ahead of the base color.
  final IOSButtonStateColors? foregroundStateColors;

  /// Optional native state overrides for background, ahead of the base color.
  final IOSButtonStateColors? backgroundStateColors;

  /// Nonnegative finite insets. Null preserves the factory defaults.
  final EdgeInsetsGeometry? contentInsets;

  /// Native corner policy. Null preserves the appearance factory's default.
  final IOSButtonCornerStyle? cornerStyle;

  /// Requires fixed or dynamic cornerStyle; measured in logical points.
  final double? cornerRadius;

  /// Requires borderWidth. Null keeps the factory stroke color.
  final Color? borderColor;

  /// Native stroke width in logical points. If supplied, it must be finite and
  /// nonnegative. Null keeps the factory default.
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
      visualSize == other.visualSize &&
      minimumTapTargetSize == other.minimumTapTargetSize &&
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
    visualSize,
    minimumTapTargetSize,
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

/// Compatibility alias for [IOSButtonStyle]; use the shared button name in new code.
typedef IOSIconButtonStyle = IOSButtonStyle;

/// Compatibility alias for [IOSButtonAppearance], with the same OS availability.
typedef IOSIconButtonAppearance = IOSButtonAppearance;

/// Styling for a hosted AppBar item, never a standalone button.
/// Prominent configured content sits inside a native prominent bar item;
/// UIKit supplies its toolbar background and interaction.
/// iOS 26+ owns the shared background; Android menu actions are unchanged.
final class IOSBarItemStyle extends IOSButtonConfiguration {
  /// Keeps the item in UIKit's normal adjacency and background grouping.
  const IOSBarItemStyle.shared({this.foregroundColor}) : _kind = 0, fill = null;

  /// Isolates a plain item on iOS 26 and later. On older iOS versions this
  /// uses ordinary unstyled hosting.
  const IOSBarItemStyle.standalone({this.foregroundColor})
    : _kind = 1,
      fill = null;

  /// Isolates a prominent item on iOS 26 and later. On older iOS versions,
  /// a system icon item uses [foregroundColor] or [fill] as glyph tint.
  /// A hosted text-bearing control keeps its own appearance.
  const IOSBarItemStyle.prominent({this.fill, this.foregroundColor})
    : _kind = 2;

  final int _kind;

  /// Prominent background tint. Null preserves UIKit's native default.
  final Color? fill;

  /// Glyph color in an AppBar IconButton. Null allows content and shared
  /// styling to resolve first, then leaves contrast to UIKit.
  final Color? foregroundColor;

  bool get _isolated => _kind != 0;
  bool get _prominent => _kind == 2;

  @override
  bool operator ==(Object other) =>
      other is IOSBarItemStyle &&
      _kind == other._kind &&
      fill == other.fill &&
      foregroundColor == other.foregroundColor;

  @override
  int get hashCode => Object.hash(_kind, fill, foregroundColor);
}

/// A native icon control. On iOS, either AppBar slot uses a system bar item
/// and requires an [Icon] terminal, optionally behind non-layout wrappers.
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
  /// Requests the standard Material profile on Android. Standalone iOS
  /// defaults to glass on iOS 26 and later and plain on older iOS.
  /// An explicit [ios] style or AppBar hosting can change that appearance.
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
    this.android,
    this.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 1;

  /// Requests the filled Material profile on Android. Standalone iOS uses
  /// prominent glass on iOS 26 and later and filled appearance on older iOS
  /// by default. AppBar hosting and an explicit [ios] style can change that.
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
    this.android,
    this.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 2;

  /// Requests the tonal Material profile on Android. Standalone iOS uses the
  /// same default appearance as [IconButton.new]. Eligible AppBar items use an
  /// isolated toolbar background on iOS 26 and later.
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
    this.android,
    this.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 3;

  /// Requests the outlined Material profile on Android. On iOS this uses the
  /// standard standalone appearance unless an explicit style changes it.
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
    this.android,
    this.statesController,
    this.isSelected,
    this.selectedIcon,
    required this.icon,
  }) : _profile = 4;

  final int _profile;

  /// Preferred icon size; null uses the resolved style/theme/native profile.
  final double? iconSize;

  /// Density adjustment to outer constraints; null retains the native profile.
  final VisualDensity? visualDensity;

  /// Content insets, resolved against directionality; null uses style/theme defaults.
  final EdgeInsetsGeometry? padding;

  /// Image placement in the allocated control; null retains style/theme defaults.
  final AlignmentGeometry? alignment;

  /// Optional minimum/maximum outer bounds, still subject to parent constraints.
  /// These are not a replacement for the native intrinsic measurement.
  final BoxConstraints? constraints;

  /// Legacy enabled foreground override; explicit style fields take precedence.
  final Color? color;

  /// Legacy disabled foreground override; null retains resolved native styling.
  final Color? disabledColor;

  /// Legacy focus-state color input to the admitted native state mapping.
  final Color? focusColor;

  /// Legacy hover-state color input; it does not synthesize pointer interaction.
  final Color? hoverColor;

  /// Legacy pressed-state color input; native contact and feedback remain native-owned.
  final Color? highlightColor;

  /// Optional native tooltip text; availability and presentation follow the host.
  final String? tooltip;

  /// Optional native feedback policy; null retains the native control default.
  final bool? enableFeedback;

  /// Application-controlled selection state. Null is an ordinary action; true uses
  /// [selectedIcon] when supplied. Activation does not toggle this value for the app.
  final bool? isSelected;

  /// Selected content when isSelected is true; null reuses icon.
  final Widget? selectedIcon;

  /// Normal icon content; only the documented native icon/composition subset is admitted.
  final Widget icon;

  /// Explicit UIKit configuration. Use [IOSBarItemStyle] in AppBar slots and
  /// [IOSButtonStyle] on body controls. An explicit plain bar variant leaves
  /// shared background style to Android.
  final IOSButtonConfiguration? ios;

  /// Native activation callback. Null disables IconButton even when onLongPress is
  /// supplied; unlike TextButton, long press alone does not enable this control.
  final VoidCallback? onPressed;

  /// Native long-press callback for an enabled control; null adds no action.
  final VoidCallback? onLongPress;

  /// Reports native pointer entry/exit; null leaves no application observer.
  final ValueChanged<bool>? onHover;

  /// Application-owned focus node; retain across builds and dispose when no longer used.
  final FocusNode? focusNode;

  /// Requests initial native focus when true; defaults false, not a repeated focus command.
  final bool autofocus;

  /// Local style resolved ahead of legacy visual fields, component theme and
  /// native defaults. An iOS AppBar item uses shared glyph styling and the
  /// admitted prominent fill. UIKit owns its geometry and feedback.
  @Deprecated('Use ios and android for platform-specific styling.')
  final ButtonStyle? style;

  /// Material configuration for Android.
  final ButtonStyle? android;

  /// Optional application-owned style-state controller. Retain and dispose it with
  /// its owner; setting focused describes style state and does not request focus.
  final WidgetStatesController? statesController;

  // These readable defaults were previously inherited from TextButton. They
  // remain public without adding new constructor parameters.
  /// Readable compatibility default: always null; this constructor exposes no focus callback.
  ValueChanged<bool>? get onFocusChange => null;

  /// Readable compatibility default: IconButton adds no clipping request.
  Clip? get clipBehavior => Clip.none;

  /// Readable compatibility default: the native accessible control has a button role.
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

  /// Whether the primary activation callback is present.
  /// A long-press callback alone does not enable this control.
  bool get enabled => onPressed != null;

  @override
  NativeViewType get viewType => const NativeViewType('IconButton');

  ButtonStyle _localStyle(ButtonStyle? style) {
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

  bool _requiresHostedControl(bool hasLocalStyle) =>
      _iosStyle != null ||
      hasLocalStyle ||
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
      _profile != 1 ||
      autofocus ||
      (clipBehavior ?? Clip.none) != Clip.none ||
      isSemanticButton == false;

  /// Builds a local style from ordinary values and optional state colors.
  /// The native control still determines which fields and states it admits.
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

/// Checks that native list projection preserves every explicit button option.
bool isDefaultListTileAccessory(IconButton button) =>
    button._profile == 1 &&
    button.key == null &&
    button.iconSize == null &&
    button.ios == null &&
    button.visualDensity == null &&
    button.padding == null &&
    button.alignment == null &&
    button.constraints == null &&
    button.color == null &&
    button.disabledColor == null &&
    button.focusColor == null &&
    button.hoverColor == null &&
    button.highlightColor == null &&
    button.onHover == null &&
    button.onLongPress == null &&
    button.focusNode == null &&
    !button.autofocus &&
    button.tooltip == null &&
    button.enableFeedback == null &&
    button.style == null &&
    button.statesController == null &&
    button.isSelected == null &&
    button.selectedIcon == null;
