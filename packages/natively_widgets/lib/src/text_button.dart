import 'dart:convert' show utf8, jsonEncode;
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'app_bar_envelope.dart';
import 'app_bar_theme.dart';
import 'attributed_text.dart';
import 'borders.dart';
import 'button.dart';
import 'button_style.dart';
import 'color_resolution.dart';
import 'decorated_box.dart';
import 'decoration.dart' show Clip, BoxDecoration;
import 'directionality.dart';
import 'editor_payload.dart';
import 'focus_node.dart';
import 'icon.dart';
import 'icon_button_theme.dart';
import 'indexed_stack.dart';
import 'label_button_themes.dart';
import 'layout_element.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'native_theme.dart';
import 'navigation/activity.dart';
import 'navigation/navigator.dart';
import 'padding.dart';
import 'presentation_root.dart';
import 'primary_scroll.dart';
import 'text.dart';
import 'text_button_theme.dart';
import 'text_editing_controller.dart';
import 'text_style.dart';
import 'widget_state.dart';

export 'app_bar_theme.dart' show AndroidAppBarTitleAlignment;

part 'icon_button.dart';
part 'label_button_variants.dart';
part 'native_menu.dart';
part 'app_bar.dart';
part 'app_bar_search.dart';
part 'native_subtree_host.dart';

bool _orderedStyleValuesEqual<T>(List<T>? left, List<T>? right) {
  if (identical(left, right)) return true;
  if (left == null || right == null || left.length != right.length) {
    return false;
  }
  for (var i = 0; i < left.length; i++) {
    if (left[i] != right[i]) return false;
  }
  return true;
}

/// Availability uses numeric host facts, never the opaque cache identity.
void _requireIOS26(ConfiguredButtonMeasurementContext context, String setting) {
  if (context.osMajorVersion == null ||
      context.osMinorVersion == null ||
      context.osPatchVersion == null) {
    throw UnsupportedError(
      '$setting requires iOS 26 or later; the host did not report a numeric '
      'device iOS version. Rebuild/update the iOS host to measurement ABI v10.',
    );
  }
  if (context.osMajorVersion! < 26) {
    final version =
        '${context.osMajorVersion}.${context.osMinorVersion}.${context.osPatchVersion}';
    throw UnsupportedError(
      '$setting requires iOS 26 or later; this device runs iOS $version. '
      'Remove this setting on older iOS versions.',
    );
  }
}

/// The UIButton configuration factory used for [requested] on this device.
///
/// Liquid Glass factories exist from iOS 26. Earlier systems use the same
/// fallback as the IconButton constructor defaults: glass and clearGlass become
/// plain, prominentGlass and prominentClearGlass become filled. A host that
/// cannot report its iOS version cannot transport the request.
IOSButtonAppearance? _availableIOSAppearance(
  ConfiguredButtonMeasurementContext context,
  IOSButtonAppearance? requested,
) {
  final fallback = switch (requested) {
    IOSButtonAppearance.glass ||
    IOSButtonAppearance.clearGlass => IOSButtonAppearance.plain,
    IOSButtonAppearance.prominentGlass ||
    IOSButtonAppearance.prominentClearGlass => IOSButtonAppearance.filled,
    _ => null,
  };
  if (fallback == null) return requested;
  if (context.osMajorVersion == null) {
    throw UnsupportedError(
      'IOSButtonStyle.appearance ($requested) needs the host to report a '
      'numeric device iOS version. Rebuild/update the iOS host to measurement '
      'ABI v10.',
    );
  }
  return context.osMajorVersion! >= 26 ? requested : fallback;
}

/// Whether UIKit bar items draw shared and prominent backgrounds (iOS 26+).
///
/// Before iOS 26 no bar item has a shared background, so
/// IOSBarItemStyle.standalone has no effect, and prominent(fill:) falls back to
/// the control's own appearance with `fill` as its background (hosted control)
/// or glyph tint (system item). A host that cannot report its iOS version
/// cannot transport the request and must be updated.
bool _iosBarItemBackgrounds(
  ConfiguredButtonMeasurementContext context,
  IOSBarItemStyle style,
) {
  if (context.osMajorVersion == null) {
    final setting = style._prominent
        ? 'IOSBarItemStyle.prominent'
        : 'IOSBarItemStyle.standalone';
    throw UnsupportedError(
      '$setting needs the host to report a numeric device iOS version. '
      'Rebuild/update the iOS host to measurement ABI v10.',
    );
  }
  return context.osMajorVersion! >= 26;
}

void _validateIOSButtonStyle(IOSButtonStyle? nativeStyle) {
  if (nativeStyle == null) return;
  for (final size in [
    nativeStyle.visualSize,
    nativeStyle.minimumTapTargetSize,
  ]) {
    if (size != null &&
        (!size.width.isFinite ||
            !size.height.isFinite ||
            size.width < 0 ||
            size.height < 0)) {
      throw ArgumentError.value(
        size,
        'iOS button size',
        'Expected finite, nonnegative dimensions.',
      );
    }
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
    throw ArgumentError('cornerRadius requires fixed or dynamic cornerStyle.');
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
      'IOSButtonStyle.contentInsets must be finite and nonnegative.',
    );
  }
  final size = nativeStyle.symbolSize;
  if (size != null && (!size.isFinite || size <= 0 || size > 4096)) {
    throw ArgumentError.value(
      size,
      'IOSButtonStyle.symbolSize',
      'Must be finite and in (0, 4096].',
    );
  }
}

/// A retained native button with a Text title or a native Icon/title pair.
///
/// Native controls own title arrangement, appearance and press feedback. The
/// child supplies its admitted text properties without creating a native label.
class TextButton extends _LabelButton {
  const TextButton({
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
    super.isSemanticButton,
    required Widget super.child,
  });

  /// Creates a native label button with an optional leading or trailing icon.
  /// A null [icon] uses [label] directly and leaves no icon slot. When an icon
  /// is supplied, [iconAlignment] overrides style and theme icon alignment.
  factory TextButton.icon({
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
    return TextButton(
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

  /// Builds a local style from ordinary values and optional disabled colors.
  /// The native control still determines which fields and states it admits.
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
  }) {
    WidgetStateProperty<Color?>? color(Color? normal, Color? disabled) =>
        normal == null && disabled == null
        ? null
        : _ButtonStyleFromColor(normal, disabled);
    final overlay = overlayColor ?? foregroundColor;
    return ButtonStyle(
      foregroundColor: color(foregroundColor, disabledForegroundColor),
      backgroundColor: color(backgroundColor, disabledBackgroundColor),
      overlayColor: overlay == null
          ? null
          : _TextButtonOverlay(
              overlay,
              derivedFromForeground: overlayColor == null,
            ),
      textStyle: textStyle == null ? null : WidgetStatePropertyAll(textStyle),
      padding: padding == null ? null : WidgetStatePropertyAll(padding),
      minimumSize: minimumSize == null
          ? null
          : WidgetStatePropertyAll(minimumSize),
      fixedSize: fixedSize == null ? null : WidgetStatePropertyAll(fixedSize),
      maximumSize: maximumSize == null
          ? null
          : WidgetStatePropertyAll(maximumSize),
      alignment: alignment,
      iconColor: color(iconColor, disabledIconColor),
      iconSize: iconSize == null ? null : WidgetStatePropertyAll(iconSize),
      iconAlignment: iconAlignment,
      side: side == null ? null : WidgetStatePropertyAll(side),
      shape: shape == null ? null : WidgetStatePropertyAll(shape),
      visualDensity: visualDensity,
      tapTargetSize: tapTargetSize,
      enableFeedback: enableFeedback,
    );
  }

  @override
  int get _labelProfile => _LabelButton.text;

  // Reuse the configured path for the generic Button's explicit iOS request.
  static NativeControlElement createConfiguredElement(NativeControl button) =>
      _ConfiguredButtonElement(button);
}

abstract class _LabelButton extends NativeControl {
  const _LabelButton({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.android,
    this.ios,
    this.focusNode,
    this.autofocus = false,
    this.statesController,
    this.clipBehavior = Clip.none,
    this.isSemanticButton = true,
    required Widget super.child,
  });

  static const text = 1;
  static const filled = 2;
  static const tonal = 3;
  static const outlined = 4;
  static const elevated = 5;

  int get _labelProfile;

  /// Native activation callback. The button is disabled only when this and
  /// [onLongPress] are both null; neither callback is synthesized by rebuilding.
  final VoidCallback? onPressed;

  /// Native long-press callback; null installs no application long-press action.
  final VoidCallback? onLongPress;

  /// Reports native pointer entry/exit when available; null leaves no observer.
  final ValueChanged<bool>? onHover;

  /// Reports native focus changes; observing focus does not request it.
  final ValueChanged<bool>? onFocusChange;

  /// Local style overrides, resolved ahead of component theme and native defaults.
  /// Null values fall through. Only the documented native ButtonStyle subset is
  /// admitted; the [ios] declaration can change the applicable style sources.
  @Deprecated('Use ios and android for platform-specific styling.')
  final ButtonStyle? style;

  /// Material configuration for Android.
  final ButtonStyle? android;

  /// Selects native appearance and geometry independently of Material styles.
  /// IOSBarItemStyle configures an AppBar action. Android preserves
  /// its Material style sources; either platform rejects a wrong-context case.
  final IOSButtonConfiguration? ios;

  /// Optional application-owned focus node. Retain it across builds and dispose
  /// it when its owner is finished; null uses the button's managed focus owner.
  final FocusNode? focusNode;

  /// Requests initial focus when true; defaults false. Native focus remains
  /// authoritative during interaction and this is not a repeated focus command.
  final bool autofocus;

  /// Optional application-owned style-state controller. Keep it stable and
  /// dispose it when no longer used. Adding focused does not request native focus.
  final WidgetStatesController? statesController;

  /// Optional clipping policy within the admitted native subset. This does not
  /// enable custom paths or save-layer rendering.
  final Clip? clipBehavior;

  /// Accessibility button-role intent; null preserves the native button role.
  /// This does not create a separately focusable label child.
  final bool? isSemanticButton;

  /// Whether either activation callback is supplied.
  bool get enabled => onPressed != null || onLongPress != null;

  @override
  NativeViewType get viewType => const NativeViewType('TextButton');

  @override
  Map<String, Function> get callbacks => {
    'onPressed': ?onPressed,
    'onLongPress': ?onLongPress,
  };

  @override
  Map<String, NativeValue> get properties => throw StateError(
    'A configured label button requires mounted projected content.',
  );

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    if (context is! _ConfiguredButtonElement) {
      throw StateError(
        'A configured label button requires its configured element.',
      );
    }
    context.ensureNativeConfigurationReady();
    return context._genericButton
        ? (context.widget as Button).properties
        : context.configuredProperties;
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _ConfiguredButtonLayoutNode(root);

  @override
  NativeControlElement createElement() => _ConfiguredButtonElement(this);
}

/// Retains styleFrom provenance through ButtonStyle.copyWith/merge and themes.
/// Keeps public state resolution while separating native feedback mapping.
// System bar items can resolve disabled styling without observing UIKit's
// transient press/hover/focus state. Retain how styleFrom built these values
// so arbitrary state resolvers can stay on the configured control path.
class _ButtonStyleFromColor extends WidgetStateProperty<Color?> {
  const _ButtonStyleFromColor(this.normal, this.disabled);

  final Color? normal;
  final Color? disabled;

  @override
  Color? resolve(Set<WidgetState> states) =>
      states.contains(WidgetState.disabled) ? disabled : normal;
}

class _TextButtonOverlay extends WidgetStateProperty<Color?> {
  const _TextButtonOverlay(this.color, {required this.derivedFromForeground})
    : fallback = null,
      focusColor = null,
      hoverColor = null,
      highlightColor = null;

  const _TextButtonOverlay.withStateColors({
    required this.fallback,
    this.focusColor,
    this.hoverColor,
    this.highlightColor,
  }) : color = null,
       derivedFromForeground = false;

  final Color? color;
  final bool derivedFromForeground;
  final WidgetStateProperty<Color?>? fallback;
  final Color? focusColor;
  final Color? hoverColor;
  final Color? highlightColor;

  Color? _explicitColor(Set<WidgetState> states) =>
      states.contains(WidgetState.pressed) && highlightColor != null
      ? highlightColor
      : states.contains(WidgetState.hovered) && hoverColor != null
      ? hoverColor
      : states.contains(WidgetState.focused) && focusColor != null
      ? focusColor
      : null;

  Color? resolveNative(int platform, Set<WidgetState> states) {
    final explicit = _explicitColor(states);
    if (explicit != null) return explicit;
    if (fallback case final _TextButtonOverlay overlay) {
      return overlay.resolveNative(platform, states);
    }
    if (fallback != null) return fallback!.resolve(states);
    return platform == 1 && derivedFromForeground ? null : resolve(states);
  }

  @override
  Color? resolve(Set<WidgetState> states) {
    final explicit = _explicitColor(states);
    if (explicit != null) return explicit;
    if (fallback != null) return fallback!.resolve(states);
    // State colours without a fallback leave other states to the native default.
    final value = color;
    if (value == null) return null;
    if (!value.isAdaptiveColor && value.toARGB32() == 0) return value;

    final alpha =
        states.contains(WidgetState.pressed) ||
            states.contains(WidgetState.focused)
        ? 0x1a
        : states.contains(WidgetState.hovered)
        ? 0x14
        : null;

    return alpha == null
        ? null
        : value.withValues(alpha: alpha / 255);
  }
}

/// Inputs to the existing configured-button owner, independent of public inheritance.
class _ButtonInputs extends NativeControl {
  const _ButtonInputs(this.control);

  final NativeControl control;

  @override
  Widget? get child =>
      control is Button ? Text((control as Button).label) : control.child;

  @override
  NativeViewType get viewType => control.viewType;

  @override
  Map<String, NativeValue> get properties => control.properties;

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      control is Button
      ? _ConfiguredButtonLayoutNode(root)
      : control.createLayoutNode(root);

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) =>
      control.updateLayoutNode(node, root);

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) => control.updateLayoutContext(context, node, root);

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    if (control is! Button) return control.computeProperties(context);
    if (context is! _ConfiguredButtonElement) {
      throw StateError('Button requires its configured element.');
    }
    context.ensureNativeConfigurationReady();
    return context._genericButton
        ? {
            ...control.properties,
            if (context._menuAnchor case final anchor?)
              'menuAnchor': anchor._descriptor(context),
          }
        : context.configuredProperties;
  }

  IconButton? get iconButton =>
      control is IconButton ? control as IconButton : null;
  IOSButtonConfiguration? get ios => switch (control) {
    _LabelButton(:final ios) ||
    IconButton(:final ios) ||
    Button(:final ios) => ios,
    _ => throw StateError('Not a configured button.'),
  };
  IOSButtonStyle? get _iosStyle =>
      ios is IOSButtonStyle ? ios as IOSButtonStyle : null;
  IOSBarItemStyle? get _iosBarItem =>
      ios is IOSBarItemStyle ? ios as IOSBarItemStyle : null;

  VoidCallback? get onPressed => switch (control) {
    _LabelButton(:final onPressed) ||
    IconButton(:final onPressed) ||
    Button(:final onPressed) => onPressed,
    _ => null,
  };
  VoidCallback? get onLongPress => switch (control) {
    _LabelButton(:final onLongPress) ||
    IconButton(:final onLongPress) => onLongPress,
    _ => null,
  };
  ValueChanged<bool>? get onHover => switch (control) {
    _LabelButton(:final onHover) || IconButton(:final onHover) => onHover,
    _ => null,
  };
  ValueChanged<bool>? get onFocusChange => switch (control) {
    _LabelButton(:final onFocusChange) ||
    IconButton(:final onFocusChange) => onFocusChange,
    _ => null,
  };
  ButtonStyle? get style => switch (control) {
    _LabelButton(:final style) || IconButton(:final style) => style,
    _ => null,
  };
  FocusNode? get focusNode => switch (control) {
    _LabelButton(:final focusNode) || IconButton(:final focusNode) => focusNode,
    _ => null,
  };
  bool get autofocus => switch (control) {
    _LabelButton(:final autofocus) || IconButton(:final autofocus) => autofocus,
    _ => false,
  };
  WidgetStatesController? get statesController => switch (control) {
    _LabelButton(:final statesController) ||
    IconButton(:final statesController) => statesController,
    _ => null,
  };
  Clip? get clipBehavior => switch (control) {
    _LabelButton(:final clipBehavior) ||
    IconButton(:final clipBehavior) => clipBehavior,
    _ => Clip.none,
  };
  bool? get isSemanticButton => switch (control) {
    _LabelButton(:final isSemanticButton) ||
    IconButton(:final isSemanticButton) => isSemanticButton,
    _ => true,
  };

  bool get enabled => switch (control) {
    _LabelButton(:final enabled) || IconButton(:final enabled) => enabled,
    Button(:final onPressed) => onPressed != null,
    _ => throw StateError('Not a configured button.'),
  };

  @override
  Map<String, Function> get callbacks => control.callbacks;

  void _validatePlatformStyle() {
    // Validate the combined style once the mounted component theme is known.
    iconButton?._validatePlatformStyle();
  }
}

class _ConfiguredButtonElement extends NativeControlElement
    implements FocusClient {
  _ConfiguredButtonElement(super.widget, {this.hosted = false});

  final bool hosted;

  @override
  bool get hasNativeOwnedGeometry => hosted;

  @override
  NativeViewType get viewType => hosted
      ? const NativeViewType('AppBarIconButton')
      : super.control.viewType;

  _ButtonConfiguration? _configuration;

  @override
  Map<String, NativeValue> get properties {
    ensureNativeConfigurationReady();
    return _genericButton ? super.properties : configuredProperties;
  }

  Map<String, NativeValue> get configuredProperties {
    final configuration = _configuration!;
    if (hosted) return configuration.properties;
    final node = layoutNode;
    return {
      ...configuration.properties,
      if (!hosted &&
          node is _ConfiguredButtonLayoutNode &&
          node.hasSize &&
          configuration.separateGeometry) ...{
        'buttonVisualInsetX': NativeValue.double(node.visualInsetX),
        'buttonVisualInsetY': NativeValue.double(node.visualInsetY),
      },
    };
  }

  bool _ready = false;
  _MenuAnchorScopeElement? _menuAnchor;
  WidgetStatesController? _internalController;
  WidgetStatesController? _attachedController;
  FocusNode? _internalFocus;
  FocusNode? _attachedFocus;
  int _focusRequest = 0;
  bool _focusTarget = false;
  final _nativeStates = <WidgetState>{};

  // The mounted widget remains the public button. This input adapter supplies
  // the shared layout/configuration hooks without constructing another public
  // button or taking ownership of Element identity.
  @override
  _ButtonInputs get control => _ButtonInputs(super.control);

  _ButtonInputs get button => control;

  // Generic Button keeps its original finite-tight, unconfigured native path
  // until an explicit iOS configuration is requested. The element stays stable
  // when that configuration is added or cleared.
  ({ButtonStyle? legacy, ButtonStyle? android, IOSButtonStyle? ios})
  get _componentStyles {
    switch (button.control) {
      case FilledButton():
        final theme = FilledButtonTheme.of(this);
        return (legacy: theme.style, android: theme.android, ios: theme.ios);
      case OutlinedButton():
        final theme = OutlinedButtonTheme.of(this);
        return (legacy: theme.style, android: theme.android, ios: theme.ios);
      case ElevatedButton():
        final theme = ElevatedButtonTheme.of(this);
        return (legacy: theme.style, android: theme.android, ios: theme.ios);
      case IconButton():
        final theme = IconButtonTheme.of(this);
        return (legacy: theme.style, android: theme.android, ios: theme.ios);
      case TextButton():
        final theme = TextButtonTheme.of(this);
        return (legacy: theme.style, android: theme.android, ios: theme.ios);
      default:
        final ios =
            root.measurementContext?.platform == 1 &&
                !hosted &&
                getInheritedWidgetOfExactType<Theme>() != null
            ? Theme.of(this).buttonTheme.ios
            : null;
        return (legacy: null, android: null, ios: ios);
    }
  }

  (ButtonStyle?, ButtonStyle?) _platformButtonStyles(
    ({ButtonStyle? legacy, ButtonStyle? android, IOSButtonStyle? ios}) theme,
  ) {
    if (root.measurementContext?.platform == 1 &&
        (button.ios != null || !hosted && theme.ios != null)) {
      return (button.iconButton?._localStyle(null), null);
    }
    final android = switch (button.control) {
      _LabelButton(:final android) || IconButton(:final android) => android,
      _ => null,
    };
    if (root.measurementContext?.platform == 2 &&
        (android != null || theme.android != null)) {
      return (
        button.iconButton?._localStyle(android) ?? android,
        theme.android,
      );
    }
    return (
      button.iconButton?._localStyle(button.style) ?? button.style,
      theme.legacy,
    );
  }

  IOSButtonStyle? _resolveIOSStyle(IOSButtonStyle? inherited) {
    final local = button._iosStyle;
    if (hosted || root.measurementContext?.platform != 1) return local;
    if (inherited == null) {
      _validateIOSButtonStyle(local);
      return local;
    }
    final cornerStyle = local?.cornerStyle ?? inherited.cornerStyle;
    final result = IOSButtonStyle(
      controlSize: local?.controlSize ?? inherited.controlSize,
      visualSize: local?.visualSize ?? inherited.visualSize,
      minimumTapTargetSize:
          local?.minimumTapTargetSize ?? inherited.minimumTapTargetSize,
      symbolSize: local?.symbolSize ?? inherited.symbolSize,
      symbolWeight: local?.symbolWeight ?? inherited.symbolWeight,
      appearance: local?.appearance ?? inherited.appearance,
      foregroundColor: local?.foregroundColor ?? inherited.foregroundColor,
      backgroundColor: local?.backgroundColor ?? inherited.backgroundColor,
      contentInsets: local?.contentInsets ?? inherited.contentInsets,
      cornerStyle: cornerStyle,
      cornerRadius:
          local?.cornerRadius ??
          (cornerStyle == IOSButtonCornerStyle.fixed ||
                  cornerStyle == IOSButtonCornerStyle.dynamic
              ? inherited.cornerRadius
              : null),
      borderColor: local?.borderColor ?? inherited.borderColor,
      borderWidth: local?.borderWidth ?? inherited.borderWidth,
      foregroundStateColors: _mergeStateColors(
        local?.foregroundStateColors,
        inherited.foregroundStateColors,
      ),
      backgroundStateColors: _mergeStateColors(
        local?.backgroundStateColors,
        inherited.backgroundStateColors,
      ),
    );
    _validateIOSButtonStyle(result);
    return result;
  }

  IOSButtonStateColors? _mergeStateColors(
    IOSButtonStateColors? local,
    IOSButtonStateColors? inherited,
  ) {
    if (local == null || inherited == null) return local ?? inherited;
    return IOSButtonStateColors(
      disabled: local.disabled ?? inherited.disabled,
      highlighted: local.highlighted ?? inherited.highlighted,
      selected: local.selected ?? inherited.selected,
      focused: local.focused ?? inherited.focused,
    );
  }

  bool get _genericButton =>
      !hosted &&
      super.control is Button &&
      (root.measurementContext?.platform != 1 ||
          _resolveIOSStyle(_componentStyles.ios) == null &&
              (super.control as Button).ios == null);

  bool get _isIOSSystemIcon =>
      hosted &&
      root.measurementContext?.platform == 1 &&
      button.iconButton != null;

  bool get _isIOSSystemMenuTitle =>
      hosted &&
      root.measurementContext?.platform == 1 &&
      super.control is TextButton &&
      button.control.child is! _NativeIconTitle &&
      button.ios == null &&
      button.style == null &&
      _enclosingMenuAnchor?._isToolbar == true;

  bool get _usesDirectIOSMenuTitle =>
      _isIOSSystemMenuTitle &&
      root.measurementContext?.appBarButtonHostingVersion == 5;

  bool get _usesDirectIOSMenu {
    final capability = root.measurementContext?.appBarButtonHostingVersion;
    return _usesDirectIOSMenuTitle ||
        _isIOSSystemIcon && (capability == 4 || capability == 5);
  }

  // Constructor defaults are contextual; explicit button or bar appearances win.
  // Resolve this before selecting a representation; style resolution must not
  // depend on whether the requested features require a configured control.
  IOSBarItemStyle? get _hostedBarStyle {
    if (!hosted) return null;
    if (button._iosBarItem case final explicit?) return explicit;
    if (root.measurementContext?.platform == 1 && button.ios == null) {
      final themed = AppBarTheme.of(this).iosBarItemStyle;
      if (themed != null) {
        if (_isIOSSystemIcon &&
            (_iconSource != null || _composedContent?.artwork == true)) {
          return themed;
        }
        if (themed._prominent) {
          // UIKit exposes a bar-item glyph tint only for image actions.
          return IOSBarItemStyle.prominent(fill: themed.fill);
        }
      }
    }
    if (!_isIOSSystemIcon) return null;

    final states = _styleStates;
    final fill =
        button.style?.backgroundColor?.resolve(states) ??
        IconButtonTheme.of(this).style?.backgroundColor?.resolve(states);
    if (fill != null || button.iconButton!._profile == 2) {
      return IOSBarItemStyle.prominent(fill: fill);
    }
    if (button.iconButton!._profile != 3) return null;

    Element? owner = parent;
    while (owner != null && owner is! _AppBarElement) {
      if (owner is _AppBarSlotElement && owner.configuration.role == 0) {
        return const IOSBarItemStyle.standalone();
      }
      owner = owner.parent;
    }
    if (owner is _AppBarElement &&
        (owner.widget as AppBar).ios?.actionGroups == null) {
      return const IOSBarItemStyle.standalone();
    }
    return null;
  }

  // Android menus can anchor the existing toolbar item View. Association alone
  // must not change that item's fitting or native representation. The approved
  // UIKit programmatic opener currently requires a configured UIButton.
  bool get _hostedControl =>
      hosted &&
      !_isIOSSystemIcon &&
      !_usesDirectIOSMenuTitle &&
      ((_menuAnchor != null && root.measurementContext?.platform == 1) ||
          _ordinaryRequiresHostedControl);

  bool get _ordinaryRequiresHostedControl {
    final icon = button.iconButton;
    if (_composedContent != null || icon == null) return true;
    final component = _componentStyles;
    final styles = _platformButtonStyles(component);
    final android = root.measurementContext?.platform == 2;
    final hasLocalStyle =
        android && (icon.android != null || component.android != null)
        ? icon.android != null
        : icon.style != null;
    return icon._requiresHostedControl(hasLocalStyle) || styles.$2 != null;
  }

  WidgetStatesController get states =>
      button.statesController ??
      (_internalController ??= WidgetStatesController());

  Set<WidgetState> get _styleStates => Set<WidgetState>.unmodifiable(
    {
      ...states.value,
      if (!button.enabled) WidgetState.disabled,
      if (button.iconButton?.isSelected == true) WidgetState.selected,
    }..removeWhere((state) => state == WidgetState.disabled && button.enabled),
  );

  FocusNode get focus => button.focusNode ?? (_internalFocus ??= FocusNode());

  void _styleChanged() {
    _ready = false;
    markNeedsBuild();
  }

  void _attachInputs() {
    if (!identical(_attachedController, states)) {
      _attachedController?.removeListener(_styleChanged);
      _attachedController = states;
      for (final state in _nativeStates) {
        states.update(state, true);
      }
      states.addListener(_styleChanged);
    }
    states.update(WidgetState.disabled, !button.enabled);
    if (!button.enabled) {
      _nativeStates.remove(WidgetState.pressed);
      states.update(WidgetState.pressed, false);
    }
    if (!identical(_attachedFocus, focus)) {
      _attachedFocus?.removeListener(_styleChanged);
      _attachedFocus?.detachClient(this);
      _attachedFocus?.setHasFocus(false);
      _attachedFocus = focus;
      focus.setHasFocus(_nativeStates.contains(WidgetState.focused));
      focus.attachClient(this);
      focus.addListener(_styleChanged);
    }
  }

  void _nativeState(String name, Object? payload) {
    if (payload is! Uint8List || payload.length != 1 || payload[0] > 1) {
      throw FormatException('Invalid TextButton $name event.');
    }
    final value = payload[0] == 1;
    final state = switch (name) {
      'buttonPressed' => WidgetState.pressed,
      'buttonHover' => WidgetState.hovered,
      'buttonFocus' => WidgetState.focused,
      _ => throw StateError('Unexpected native button state.'),
    };
    final changed = value
        ? _nativeStates.add(state)
        : _nativeStates.remove(state);
    states.update(state, value);
    if (!changed) return;
    if (state == WidgetState.focused) {
      focus.setHasFocus(value);
      button.onFocusChange?.call(value);
    } else if (state == WidgetState.hovered) {
      button.onHover?.call(value);
    }
  }

  @override
  Map<String, Function> get callbacks => {
    if (_menuAnchor == null || !_usesDirectIOSMenu) ...button.callbacks,
    if (_menuAnchor != null) 'nativeMenuSelect': _menuAnchor!._select,
    if (_menuAnchor != null) 'nativeMenuLifecycle': _menuAnchor!._observe,
    if (!_genericButton && (!hosted || _hostedControl))
      'buttonPressed': (Object? payload) =>
          _nativeState('buttonPressed', payload),
    if (!_genericButton && (!hosted || _hostedControl))
      'buttonHover': (Object? payload) => _nativeState('buttonHover', payload),
    if (!_genericButton && (!hosted || _hostedControl))
      'buttonFocus': (Object? payload) => _nativeState('buttonFocus', payload),
  };

  @override
  bool get isEligibleForFocusTraversal =>
      isActive &&
      !_isIOSSystemIcon &&
      !_usesDirectIOSMenuTitle &&
      button.enabled &&
      focus.canRequestFocus &&
      isIndexedStackBranchVisible(this) &&
      NavigationActivity.acceptsNativeAction(this);

  @override
  void requestNativeFocus({bool restoreSelection = false}) {
    if (!isEligibleForFocusTraversal) {
      return;
    }
    _focusRequest++;
    _focusTarget = true;
    _styleChanged();
  }

  @override
  void resignNativeFocus() {
    _focusRequest++;
    _focusTarget = false;
    _styleChanged();
  }

  @override
  void unmount() {
    _menuAnchor?._detachButton(this);
    _attachedController?.removeListener(_styleChanged);
    _attachedFocus?.detachClient(this);
    _attachedFocus?.removeListener(_styleChanged);
    _attachedFocus?.setHasFocus(false);
    _internalController?.dispose();
    _internalFocus?.dispose();
    super.unmount();
  }

  @override
  bool get reconcileChildBeforeProperties => true;

  static void _validateText(Text text) {
    if (text.softWrap != null ||
        text.overflow != null ||
        text.style?.overflow != null ||
        text.textScaleFactor != null ||
        text.textScaler != null) {
      throw UnsupportedError(
        'Native title projections do not admit paragraph wrapping, overflow or per-widget scaling. Use the existing button/title typography styling.',
      );
    }

    if (text.maxLines != null && text.maxLines! <= 0) {
      throw ArgumentError.value(text.maxLines, 'maxLines');
    }
    if (text.maxLines != null && text.maxLines != 1) {
      throw UnsupportedError(
        'Native title projections admit only maxLines: 1.',
      );
    }
    final title =
        text.data ??
        FlattenedText.fromSpan(
          text.textSpan!,
          defaultStyle: text.style,
        ).plainText;
    if (title.contains(RegExp(r'[\r\n\u0085\u2028\u2029]'))) {
      throw UnsupportedError(
        'TextButton admits single-line native title content.',
      );
    }
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _attachInputs();
    if (button.autofocus) requestNativeFocus();
    // Lazy viewports can mount this branch during layout. Finish the initial
    // controller/focus configuration synchronously, like the normal mount
    // rebuild, before that same layout visits the configured native leaf.
    performRebuild();
    if (!hosted) {
      (layoutNode as _ConfiguredButtonLayoutNode).requireReady =
          ensureNativeConfigurationReady;
    }
  }

  @override
  void update(covariant NativeControl newWidget) {
    _ready = false;
    try {
      super.update(newWidget);
      _attachInputs();
    } catch (_) {
      markNeedsBuild();
      scheduleDirtyDescendantsForRetry();
      rethrow;
    }
  }

  @override
  Element? scopedChildElement(Widget candidate) {
    _ready = false;
    if (candidate is _NativeIconTitle) {
      return _NativeIconTitleElement(candidate);
    }
    if (candidate.runtimeType == Icon) {
      return _ProjectedIconElement(candidate as Icon, this);
    }
    if (candidate.runtimeType == Text) {
      _validateText(candidate as Text);
      return _ProjectedTextElement(candidate, this);
    }
    if (candidate is StatelessWidget ||
        candidate is StatefulWidget ||
        candidate is InheritedWidget) {
      return null;
    }
    if (button.iconButton != null) {
      if (_isIOSSystemIcon && _enclosingMenuAnchor == null) {
        _rejectIOSSystemIconContent();
      }
      if (_isIOSSystemIcon) _requireSystemItemMenuHost();
      Element? ancestor = parent;
      var role = 2;
      while (ancestor != null && ancestor is! _AppBarElement) {
        if (ancestor is _AppBarSlotElement &&
            ancestor.configuration.role == 0) {
          role = 0;
        }
        ancestor = ancestor.parent;
      }
      return _HostedContentElement(
        candidate,
        bar: null,
        role: role,
        button: this,
        artwork: _isIOSSystemIcon,
      );
    }
    throw UnsupportedError(
      'TextButton content must resolve through non-layout components to Text or an eligible Icon/title pair.',
    );
  }

  @override
  void scopedChildReconciled() {
    _ready = false;
    markNeedsBuild();
  }

  Element? get _contentTerminal {
    Element? current = child;
    while (current is ComponentElement) {
      current = current.child;
    }
    return current;
  }

  _HostedContentElement? get _composedContent =>
      _contentTerminal is _HostedContentElement
      ? _contentTerminal as _HostedContentElement
      : null;

  Never _rejectIOSSystemIconContent() {
    throw UnsupportedError(
      'An iOS AppBar IconButton requires an Icon terminal. '
      'Use a single Icon or move the composed IconButton into the body.',
    );
  }

  _ProjectedTextElement? get _source {
    final terminal = _contentTerminal;
    Element? current = terminal is _NativeIconTitleElement
        ? terminal.label
        : terminal;
    while (current is ComponentElement) {
      if (!current.isActive) return null;
      current = current.child;
    }
    return current is _ProjectedTextElement &&
            current.isActiveDescendantOf(this)
        ? current
        : null;
  }

  _ProjectedIconElement? get _iconSource {
    Element? current = _contentTerminal is _NativeIconTitleElement
        ? (_contentTerminal as _NativeIconTitleElement).icon
        : _contentTerminal;
    while (current is ComponentElement) {
      current = current.child;
    }
    return current is _ProjectedIconElement &&
            current.isActiveDescendantOf(this)
        ? current
        : null;
  }

  @override
  bool get childConfigurationPending {
    bool pending(Element current) {
      // Hosted descendants configure their own native leaves. Only the path
      // resolving the button's content terminal participates in projection.
      if (current is _HostedContentElement) return false;
      if (current.dirty && current is ComponentElement) return true;
      var result = false;
      current.visitChildren((child) {
        result |= pending(child);
      });
      return result;
    }

    return child != null && pending(child!);
  }

  bool _owns(_ProjectedTextElement source) =>
      isActive && identical(_source, source);

  void _sourceChanged(_ProjectedTextElement source) {
    // During inflation the pending child has not yet been installed by updateChild.
    if (!isActive) return;
    _ready = false;
    markNeedsBuild();
  }

  void _sourceRemoved(_ProjectedTextElement source) {
    if (!_owns(source)) return;
    _ready = false;
  }

  bool get _supportsComposedIconDefaults =>
      root.measurementContext?.appBarSubtreeVersion == 3;

  ({double? size, Color? color, FontWeight? weight}) _composedIconDefaults(
    BuildContext context,
  ) {
    final component = _componentStyles;
    final (local, theme) = _platformButtonStyles(component);
    final ios = root.measurementContext?.platform == 1
        ? _resolveIOSStyle(component.ios)
        : null;
    final active = {
      ...states.value,
      if (!button.enabled) WidgetState.disabled,
      if (button.iconButton!.isSelected == true) WidgetState.selected,
    }..removeWhere((state) => state == WidgetState.disabled && button.enabled);
    final palette = ios?.foregroundStateColors;
    final tint =
        (!button.enabled ? palette?.disabled : null) ??
        (active.contains(WidgetState.pressed) ? palette?.highlighted : null) ??
        (active.contains(WidgetState.selected) ? palette?.selected : null) ??
        (active.contains(WidgetState.focused) ? palette?.focused : null) ??
        (_composedContent?.artwork == true
            ? _hostedBarStyle?.foregroundColor
            : null) ??
        ios?.foregroundColor ??
        local?.iconColor?.resolve(active) ??
        theme?.iconColor?.resolve(active) ??
        local?.foregroundColor?.resolve(active) ??
        theme?.foregroundColor?.resolve(active);
    return (
      size:
          ios?.symbolSize ??
          local?.iconSize?.resolve(active) ??
          theme?.iconSize?.resolve(active),
      color: tint,
      weight: ios?.symbolWeight,
    );
  }

  Object? get _composedIconFitRevision {
    final configuration = _configuration;
    if (configuration == null) return null;
    return (
      configuration.request.context,
      configuration.request.style,
      configuration.request.iosAppearance,
      configuration.request.iosCornerStyle,
      configuration.request.iosControlSize,
      configuration.request.brightness,
      configuration.request.direction,
      _glyphAppearanceFlags(configuration.properties),
    );
  }

  int _glyphAppearanceFlags(Map<String, NativeValue> properties) {
    final explicitFactory =
        properties['buttonIOSNativeStyle'] == const NativeValue.bool(true);
    final prominent =
        properties['buttonIOSBarProminent'] == const NativeValue.bool(true);
    final customDecoration = properties.keys.any(
      (name) =>
          const {
            'buttonBackground',
            'buttonOverlay',
            'buttonShape',
            'buttonBorderWidth',
            'buttonBorderColor',
            'buttonCornerRadius',
          }.contains(name) ||
          name.startsWith('buttonIOSForeground') ||
          name.startsWith('buttonIOSBackground'),
    );
    return (explicitFactory ? 1 : 0) |
        (prominent ? 2 : 0) |
        (customDecoration ? 4 : 0);
  }

  Size _fitComposedIcon(
    IconResource resource,
    FontWeight weight,
    double scale,
  ) {
    final configuration = _configuration!;
    final input = configuration.request;
    final ios = input.context.platform == 1;
    final glyph = resource.glyph;
    final fit = root.measurementService!
        .measureButton(
          ConfiguredButtonMeasurementRequest(
            context: input.context,
            title: '',
            family: 2,
            style: input.style,
            typographyVersion: ios ? 0 : 1,
            iconMetricsVersion: ios ? 0 : 1,
            fontSize: ios ? 14 : 0,
            fontWeight: ios ? FontWeight.normal : null,
            fontStyle: ios ? FontStyle.normal : null,
            iconTag: ios ? 4 : 1,
            iconSymbol: resource.symbol ?? '',
            iconSelector: glyph?.selector(weight) ?? '',
            iconCodePoint: glyph?.codePoint ?? 0,
            iconFontWeight: weight.value,
            iconSize: ios ? 0 : null,
            iconSizeScale: ios ? 1 : scale,
            iosAppearance: input.iosAppearance,
            iosCornerStyle: input.iosCornerStyle,
            iosControlSize: input.iosControlSize,
            brightness: input.brightness,
            direction: input.direction,
            paddingMode: input.paddingMode,
            padding: input.padding,
            glyphFit: (
              owner: ios && hosted && !_isIOSSystemIcon ? nativeId.value : 0,
              appearanceFlags: ios && !_isIOSSystemIcon
                  ? _glyphAppearanceFlags(configuration.properties)
                  : 0,
            ),
          ),
        )
        .size;
    return ios ? Size(fit.width * scale, fit.height * scale) : fit;
  }

  _MenuAnchorScopeElement? get _enclosingMenuAnchor {
    for (Element? current = parent; current != null; current = current.parent) {
      if (current is _MenuAnchorScopeElement) return current;
      if (current is NativeControlElement) break;
    }
    return null;
  }

  void _requireSystemItemMenuHost() {
    final capability = root.measurementContext?.appBarButtonHostingVersion;
    if (capability == 3 || capability == 4 || capability == 5) return;
    throw UnsupportedError(
      'An iOS AppBar IconButton with MenuController requires AppBar button '
      'capability 3. Rebuild the native app or use TextButton.icon.',
    );
  }

  @override
  void completeChildConfiguration() {
    final previous = _configuration;
    _ready = false;
    final anchor = _enclosingMenuAnchor;
    if (hosted &&
        root.measurementContext?.platform == 1 &&
        anchor?._isToolbar == true &&
        !_isIOSSystemIcon &&
        !_isIOSSystemMenuTitle) {
      throw UnsupportedError(
        'On iOS MenuAnchor.toolbar supports IconButton or a plain title-only '
        'TextButton. Use one of those triggers for the native toolbar menu.',
      );
    }
    if (_isIOSSystemMenuTitle &&
        !_usesDirectIOSMenuTitle &&
        !_usesActionSheet(root.measurementContext)) {
      throw UnsupportedError(
        'A title-only iOS toolbar menu requires AppBar button capability 5. '
        'Rebuild the native app.',
      );
    }
    if (_isIOSSystemIcon) {
      if (anchor != null) _requireSystemItemMenuHost();
      if (_iconSource == null && _composedContent == null) {
        _rejectIOSSystemIconContent();
      }
    }
    if (_isIOSSystemIcon || _usesDirectIOSMenuTitle) {
      if (button.onLongPress != null ||
          button.onHover != null ||
          button.onFocusChange != null) {
        final callback = button.onLongPress != null
            ? 'onLongPress'
            : button.onHover != null
            ? 'onHover'
            : 'onFocusChange';
        throw UnsupportedError(
          'An iOS AppBar system item does not support $callback. '
          'Use onPressed for a toolbar action or move the button into the body.',
        );
      }
      if (button.focusNode != null || button.autofocus) {
        throw UnsupportedError(
          'UIKit manages focus for iOS AppBar system items. '
          'Omit focusNode and autofocus, or move the button into the body.',
        );
      }
    }
    if (!identical(anchor, _menuAnchor)) {
      _menuAnchor?._detachButton(this);
      _menuAnchor = anchor;
      root.markEventsChanged(nativeId);
    }
    anchor?._attachButton(this);
    if (!hosted) {
      (layoutNode as _ConfiguredButtonLayoutNode).genericButton =
          _genericButton;
    }
    if (_genericButton) {
      _configuration = null;
      _ready = true;
      return;
    }
    if (!hosted && button._iosBarItem != null) {
      throw UnsupportedError(
        'ios: IOSBarItemStyle requires an AppBar-hosted button. '
        'Use ios: IOSButtonStyle for a standalone button.',
      );
    }
    if (hosted && button.iconButton?._iosStyle != null) {
      throw UnsupportedError(
        'IOSButtonStyle is for ordinary buttons. Use IOSBarItemStyle in '
        'AppBar.leading or AppBar.actions IconButton slots.',
      );
    }
    if (button.iconButton == null &&
        button._iosBarItem != null &&
        !button._iosBarItem!._prominent) {
      throw UnsupportedError(
        'IOSBarItemStyle requires an icon-only system item; '
        'use IOSButtonStyle to preserve a text or image-and-text control.',
      );
    }
    final source = _source;
    if (button.iconButton == null) {
      if (source == null || !_owns(source)) {
        throw StateError('TextButton has no current projected Text.');
      }
      source.resolveAndPublish();
    } else if (_iconSource == null && _composedContent == null) {
      throw UnsupportedError(
        'IconButton requires an Icon terminal or admitted hosted content.',
      );
    }
    if (_contentTerminal is _NativeIconTitleElement && _iconSource == null) {
      throw UnsupportedError(
        'TextButton.icon requires an Icon terminal and a Text label.',
      );
    }
    _iconSource?.resolveAndPublish();
    final context = root.measurementContext;
    if (context == null || root.measurementService == null) {
      throw UnsupportedError('TextButton needs negotiated button measurement.');
    }
    final brightness = getInheritedWidgetOfExactType<Theme>() == null
        ? MediaQuery.maybePlatformBrightnessOf(this) ?? Brightness.light
        : Theme.brightnessOf(this);
    final next = _ButtonConfiguration.resolve(
      button,
      source,
      context,
      brightness,
      this,
    );
    if (_usesDirectIOSMenuTitle &&
        (next.request.title.trim().isEmpty ||
            next.properties.containsKey('buttonAttributedTitle'))) {
      throw UnsupportedError(
        'A native iOS title-only toolbar menu requires a nonempty plain Text label.',
      );
    }
    if (_composedContent != null) {
      if (button.iconButton!.tooltip?.trim().isNotEmpty != true) {
        throw UnsupportedError(
          'Composed AppBar IconButton requires a nonempty tooltip for accessibility and native overflow.',
        );
      }
      if (button.iconButton!.onLongPress != null) {
        throw UnsupportedError(
          'Composed AppBar IconButton.onLongPress has no admitted overflow representation.',
        );
      }
      if (!_supportsComposedIconDefaults &&
          (next.properties.containsKey('textColor') ||
              next.properties.containsKey('buttonIconColor'))) {
        throw UnsupportedError(
          'Composed AppBar content does not inherit button foreground/tint. Style its Text and decoration explicitly.',
        );
      }
    }
    final barStyle = _hostedBarStyle;
    if (_hostedControl && context.appBarButtonHostingVersion < 1) {
      throw UnsupportedError(
        'Configured AppBar.leading/actions buttons require AppBar button hosting ABI v1. Rebuild/update the native host.',
      );
    }
    if (barStyle?.foregroundColor != null &&
        (button.iconButton == null ||
            (_iconSource == null && _composedContent?.artwork != true))) {
      throw UnsupportedError(
        'IOSBarItemStyle.foregroundColor requires an image-only AppBar '
        'IconButton. Style configured text or composed content directly.',
      );
    }
    final isolated =
        context.platform == 1 &&
        barStyle?._isolated == true &&
        _iosBarItemBackgrounds(context, barStyle!);
    final prominent = isolated && barStyle._prominent;
    final systemProminent =
        context.platform == 1 &&
        !_hostedControl &&
        barStyle?._prominent == true;
    final systemGlyph = systemProminent
        ? next.properties['buttonIconColor']
        : null;
    final systemFill = systemProminent
        ? barStyle!.fill == null
              ? (_isIOSSystemIcon ? next.properties['buttonBackground'] : null)
              : NativeValue.fromColor(barStyle.fill!)
        : null;
    if (prominent &&
        systemGlyph != null &&
        context.appBarButtonHostingVersion < 2) {
      throw UnsupportedError(
        'Independent prominent AppBar glyph and fill colors require '
        'AppBar button hosting ABI v2. Rebuild/update the iOS host.',
      );
    }
    if (!hosted) {
      final node = layoutNode as _ConfiguredButtonLayoutNode;
      node.geometryChanged = () => root.markPropertyChanged(nativeId);
      node.composedContent = _composedContent;
      node.configuration = next;
    }
    _configuration = hosted
        ? _ButtonConfiguration(
            next.request,
            Map.unmodifiable({
              if (anchor != null) 'menuAnchor': anchor._descriptor(this),
              if (_usesDirectIOSMenuTitle) ...{
                'title': NativeValue.string(next.request.title),
                'buttonIconTag': const NativeValue.int(0),
                'buttonIconSelector': const NativeValue.string(''),
                'buttonIconCodePoint': const NativeValue.int(0),
                'buttonIconFontWeight': const NativeValue.int(0),
                'buttonIconSize': const NativeValue.double(0),
                'buttonIconMirror': const NativeValue.bool(false),
                'buttonSelected': const NativeValue.bool(false),
              },
              if (_composedContent case final artwork? when _isIOSSystemIcon)
                'navigationArtwork': NativeValue.string(
                  jsonEncode([
                    1,
                    [
                      [0, artwork.rootId.value],
                    ],
                  ]),
                ),
              if (isolated)
                'buttonIOSBarSharesBackground': const NativeValue.bool(false),
              if (prominent)
                'buttonIOSBarProminent': const NativeValue.bool(true),
              // Before iOS 26 the single tint channel belongs to the glyph.
              'buttonIconColor': ?(prominent
                  ? systemFill
                  : systemGlyph ?? systemFill),
              if (prominent) 'buttonIOSBarForegroundColor': ?systemGlyph,
              if (_hostedControl) ...{
                ...next.properties,
                if (_composedContent case final content?) ...{
                  'hostedSubtreeRoot': NativeValue.int(content.rootId.value),
                  'hostedSubtreeMode': const NativeValue.int(1),
                },
                'buttonHostedControl': const NativeValue.int(1),
                if (super.control is Button)
                  'buttonHostedGeneric': const NativeValue.bool(true),
                'buttonHostedMinWidth': NativeValue.double(
                  next.styleConstraints.minWidth,
                ),
                'buttonHostedMinHeight': NativeValue.double(
                  next.styleConstraints.minHeight,
                ),
                if (next.styleConstraints.maxWidth.isFinite)
                  'buttonHostedMaxWidth': NativeValue.double(
                    next.styleConstraints.maxWidth,
                  ),
                if (next.styleConstraints.maxHeight.isFinite)
                  'buttonHostedMaxHeight': NativeValue.double(
                    next.styleConstraints.maxHeight,
                  ),
                if (next.fixedSize?.width.isFinite == true)
                  'buttonHostedFixedWidth': NativeValue.double(
                    next.fixedSize!.width,
                  ),
                if (next.fixedSize?.height.isFinite == true)
                  'buttonHostedFixedHeight': NativeValue.double(
                    next.fixedSize!.height,
                  ),
              },
              for (final entry in next.properties.entries)
                if (!_hostedControl &&
                    {
                      'nativeTheme',
                      'buttonIconTag',
                      'buttonIconSelector',
                      'buttonIconSymbol',
                      'buttonIconCodePoint',
                      'buttonIconFontWeight',
                      'buttonIconSize',
                      if (context.platform == 2) ...{
                        'buttonIconMetricsVersion',
                        'buttonIconSizeScale',
                        'buttonIconGap',
                        'buttonBrightness',
                      },
                      'buttonIconMirror',
                      'buttonIconColor',
                      'textColor',
                      'enabled',
                      'buttonSelected',
                      'semanticsLabel',
                      'textDirection',
                    }.contains(entry.key) &&
                    !(systemProminent &&
                        (entry.key == 'buttonIconColor' ||
                            entry.key == 'textColor')))
                  entry.key: entry.value,
              if (_isIOSSystemIcon && _composedContent != null) ...{
                'buttonArtworkProfile': NativeValue.int(next.request.style),
                'buttonIconTag': const NativeValue.int(2),
                'buttonIconSelector': const NativeValue.string(''),
                'buttonIconCodePoint': const NativeValue.int(0),
                'buttonIconFontWeight': const NativeValue.int(0),
                'buttonIconSize': const NativeValue.double(0),
                'buttonIconMirror': const NativeValue.bool(false),
              },
            }),
            next.styleConstraints,
            next.fixedSize,
          )
        : _ButtonConfiguration(
            next.request,
            Map.unmodifiable({
              ...next.properties,
              if (anchor != null) 'menuAnchor': anchor._descriptor(this),
              if (_composedContent case final content?) ...{
                'hostedSubtreeRoot': NativeValue.int(content.rootId.value),
                'hostedSubtreeMode': const NativeValue.int(1),
              },
            }),
            next.styleConstraints,
            next.fixedSize,
            separateGeometry: next.separateGeometry,
            interactionMinimum: next.interactionMinimum,
          );
    _ready = true;
    if (_supportsComposedIconDefaults && previous != null) {
      _composedContent?.contentRoot?.rebuildIcons();
    }
  }

  @override
  void ensureNativeConfigurationReady() {
    if (_genericButton && _ready) return;
    final source = _source;
    if (!_ready ||
        childConfigurationPending ||
        (button.iconButton == null
            ? source == null || source.dirty || !_owns(source)
            : _composedContent == null &&
                  (_iconSource == null || _iconSource!.dirty)) ||
        _configuration?.request.context != root.measurementContext) {
      throw StateError('TextButton configuration is unresolved.');
    }
  }

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) {
    _ready = false;
    if (!hosted) {
      (layoutNode as _ConfiguredButtonLayoutNode).markNeedsLayout();
    }
    markNeedsBuild();
    scheduleDirtyDescendantsForRetry();
  }
}

/// A logical Text role selected before inflation; never a layout/native leaf.
class _ProjectedTextElement extends Element {
  _ProjectedTextElement(Text super.widget, this.button);

  final _ConfiguredButtonElement button;
  Map<String, NativeValue>? resolved;
  double scale = 1;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    resolveAndPublish();
  }

  @override
  void update(covariant Text newWidget) {
    super.update(newWidget);
    resolveAndPublish();
  }

  @override
  void performRebuild() => resolveAndPublish();

  void resolveAndPublish() {
    button._sourceChanged(this);
    try {
      final text = widget as Text;
      final next = Map<String, NativeValue>.unmodifiable(
        text.computeProperties(this),
      );
      final localScale = MediaQuery.maybeTextScaleFactorOf(this) ?? 1;
      if (!localScale.isFinite || localScale <= 0) {
        throw StateError('Invalid projected Text scale.');
      }
      resolved = next;
      scale = localScale;
      super.performRebuild();
    } catch (_) {
      markNeedsBuild();
      scheduleDirtyDescendantsForRetry();
      rethrow;
    }
  }

  @override
  void unmount() {
    button._sourceRemoved(this);
    resolved = null;
    super.unmount();
  }
}

class _ButtonConfiguration {
  _ButtonConfiguration(
    this.request,
    this.properties,
    this.styleConstraints,
    this.fixedSize, {
    this.separateGeometry = false,
    this.interactionMinimum = Size.zero,
  });

  final ConfiguredButtonMeasurementRequest request;
  final Map<String, NativeValue> properties;
  final BoxConstraints styleConstraints;
  final Size? fixedSize;
  final bool separateGeometry;
  final Size interactionMinimum;

  BoxConstraints constraintsWithin(BoxConstraints parent) {
    var c = styleConstraints.enforce(
      separateGeometry ? parent.loosen() : parent,
    );
    final fixed = fixedSize;
    if (fixed != null) {
      final constrained = c.constrain(fixed);
      c = c.tighten(
        width: constrained.width.isFinite ? constrained.width : null,
        height: constrained.height.isFinite ? constrained.height : null,
      );
    }
    return c;
  }

  ConfiguredButtonMeasurementRequest measurementWithin(
    BoxConstraints parent, {
    Size? preferredContent,
  }) {
    final c = constraintsWithin(parent);
    final base = request;
    return ConfiguredButtonMeasurementRequest(
      context: base.context,
      preferredContentWidth: preferredContent?.width,
      preferredContentHeight: preferredContent?.height,
      typographyVersion: preferredContent == null ? base.typographyVersion : 0,
      iconMetricsVersion: preferredContent == null
          ? base.iconMetricsVersion
          : 0,
      iconSizeScale: base.iconSizeScale,
      family: base.family,
      style: base.style,
      title: base.title,
      titleMode: base.titleMode,
      spans: base.spans,
      iconTag: base.iconTag,
      iconSelector: base.iconSelector,
      iconSymbol: base.iconSymbol,
      iconCodePoint: base.iconCodePoint,
      iconFontWeight: base.iconFontWeight,
      iconSize: base.iconSize,
      iosControlSize: base.iosControlSize,
      iosAppearance: base.iosAppearance,
      iosCornerStyle: base.iosCornerStyle,
      iconGap: base.iconGap,
      iconPlacement: base.iconPlacement,
      iconMirror: base.iconMirror,
      fontSize: base.fontSize == 0 && preferredContent != null
          ? 14
          : base.fontSize,
      fontWeight: preferredContent == null
          ? base.fontWeight
          : base.fontWeight ?? FontWeight.normal,
      fontStyle: preferredContent == null
          ? base.fontStyle
          : base.fontStyle ?? FontStyle.normal,
      fontFamily: base.fontFamily,
      textScaleFactor: base.textScaleFactor,
      direction: base.direction,
      alignment: base.alignment,
      linePolicy: base.linePolicy,
      brightness: base.brightness,
      paddingMode: base.paddingMode,
      padding: base.padding,
      minWidth: c.minWidth,
      maxWidth: c.maxWidth,
      minHeight: c.minHeight,
      maxHeight: c.maxHeight,
    );
  }

  static _ButtonConfiguration resolve(
    _ButtonInputs button,
    _ProjectedTextElement? source,
    ConfiguredButtonMeasurementContext context,
    Brightness brightness,
    _ConfiguredButtonElement element,
  ) {
    final text = source?.widget as Text?;
    final resolved =
        source?.resolved ??
        <String, NativeValue>{
          'textDirection': NativeValue.int(
            Directionality.maybeOf(element) == TextDirection.rtl ? 0 : 1,
          ),
        };
    final scale =
        source?.scale ?? MediaQuery.maybeTextScaleFactorOf(element) ?? 1.0;
    if (!scale.isFinite || scale <= 0) {
      throw StateError('Invalid configured button text scale.');
    }
    final contentContext = source ?? element;
    final iconButton = button.iconButton;
    final labelProfile = switch (button.control) {
      _LabelButton(:final _labelProfile) => _labelProfile,
      _ => _LabelButton.text,
    };
    if (labelProfile != _LabelButton.text &&
        context.labelButtonVariantsVersion != 1) {
      throw UnsupportedError(
        '${button.control.runtimeType} requires a native host with '
        'label-button variants capability 1. Rebuild the native app.',
      );
    }
    button._validatePlatformStyle();
    if (context.platform != 1 || element.hosted) {
      _validateIOSButtonStyle(button._iosStyle);
    }
    final component = element._componentStyles;
    final iosStyle = context.platform == 1
        ? element._resolveIOSStyle(component.ios)
        : null;
    final systemIconItem = element._isIOSSystemIcon;
    // Semantic bar appearances keep configured content. UIKit's bar
    // item owns the background and toolbar interaction, not a standalone glass
    // button nested inside it. Explicit button factories remain independent.
    final barStyle = element._hostedBarStyle;
    // Before iOS 26 an isolated bar style has no bar-owned background, so the
    // control keeps its own appearance (see _iosBarItemBackgrounds).
    final hostedBarControl =
        context.platform == 1 &&
        element.hosted &&
        element._hostedControl &&
        barStyle != null;
    final barAppearance =
        hostedBarControl &&
        (!barStyle._isolated || _iosBarItemBackgrounds(context, barStyle));
    final prominentControl = barAppearance && barStyle._prominent;
    // Partial iOS styling on a body label button keeps its constructor's
    // factory. Both the fitter and existing hosts consume the same appearance.
    final labelAppearance = iosStyle == null || element.hosted
        ? null
        : switch (labelProfile) {
            _LabelButton.filled => IOSButtonAppearance.filled,
            _LabelButton.tonal => IOSButtonAppearance.tinted,
            _LabelButton.outlined ||
            _LabelButton.elevated => IOSButtonAppearance.bordered,
            _ => null,
          };
    final requested = barAppearance
        ? IOSButtonAppearance.plain
        : iosStyle?.appearance ?? labelAppearance;
    if (prominentControl) _requireIOS26(context, 'IOSBarItemStyle.prominent');
    final appearance = context.platform == 1
        ? _availableIOSAppearance(context, requested)
        : requested;
    if ((barAppearance || iosStyle?._requiresNativeStyle == true) &&
        context.mappingVersion < 7) {
      throw UnsupportedError(
        'Expanded IOSIconButtonStyle requires iOS measurement ABI v9; rebuild the native host.',
      );
    }
    if (context.platform == 1 &&
        iconButton == null &&
        (iosStyle != null || element.hosted) &&
        context.mappingVersion < 9) {
      throw UnsupportedError(
        'Shared iOS button configuration and toolbar defaults '
        'require measurement ABI v11; rebuild/update the native host.',
      );
    }
    if (iosStyle?.backgroundColor != null &&
        (requested == IOSButtonAppearance.glass ||
            requested == IOSButtonAppearance.clearGlass)) {
      throw UnsupportedError(
        'This glass factory does not preserve a literal '
        'backgroundColor; use prominentGlass or filled for an explicit fill.',
      );
    }
    final iosAppearance = appearance == null
        ? (context.platform == 1 &&
                  iconButton == null &&
                  (element.hosted || iosStyle != null)
              ? 1
              : 0)
        : appearance.index + 1;
    final iosCornerStyle = iosStyle?.cornerStyle == null
        ? 0
        : iosStyle!.cornerStyle!.index + 1;
    final (contentLocalStyle, contentThemeStyle) = element
        ._platformButtonStyles(component);
    final localStyle = systemIconItem ? null : contentLocalStyle;
    final themeStyle = systemIconItem ? null : contentThemeStyle;
    // C2 admits explicit local geometry independently of platform appearance.
    // Hosted controls retain C1's sizing and native bar ownership.
    final geometryLocal = !element.hosted ? contentLocalStyle : localStyle;
    final geometryTheme = themeStyle;
    final separateGeometry =
        !element.hosted &&
        (iosStyle?.visualSize != null ||
            iosStyle?.minimumTapTargetSize != null ||
            [geometryLocal, geometryTheme].any(
              (style) =>
                  style?.minimumSize != null ||
                  style?.fixedSize != null ||
                  style?.maximumSize != null ||
                  style?.visualDensity != null ||
                  style?.tapTargetSize != null,
            ));
    final composed = element._composedContent != null;
    final composedStyles = [contentLocalStyle, contentThemeStyle];
    final legacyComposedColor =
        !element._supportsComposedIconDefaults &&
        (composedStyles.any(
              (style) =>
                  style?.foregroundColor != null || style?.iconColor != null,
            ) ||
            iosStyle?.foregroundColor != null ||
            iosStyle?.foregroundStateColors != null);
    if (composed &&
        (legacyComposedColor ||
            composedStyles.any((style) => style?.textStyle != null))) {
      throw UnsupportedError(
        'Composed IconButton supports only the negotiated icon style. Style descendant Text explicitly and use explicit Icon values on older hosts.',
      );
    }
    if (context.platform == 2 &&
        (localStyle?.shape != null || themeStyle?.shape != null)) {
      throw UnsupportedError(
        'ButtonStyle.shape is not supported on Android, including '
        'component themes and styleFrom(shape:). '
        'Use the native button variant/style for its Expressive shape; '
        'use ButtonStyle.side for a border without replacing that shape.',
      );
    }
    final stateSet = element._styleStates;
    T? resolve<T>(
      WidgetStateProperty<T?>? local,
      WidgetStateProperty<T?>? inherited,
    ) => local?.resolve(stateSet) ?? inherited?.resolve(stateSet);
    final appBarDefaults = element.hosted
        ? element.dependOnInheritedWidgetOfExactType<_AppBarItemDefaults>()
        : null;
    final explicitStyle = resolve(
      contentLocalStyle?.textStyle,
      contentThemeStyle?.textStyle,
    );
    TextStyle ambientStyle() =>
        (composed ||
                contentContext.getInheritedWidgetOfExactType<Theme>() == null
            ? null
            : Theme.textStyleOf(contentContext)) ??
        const TextStyle();
    final toolbarStyle = iconButton == null ? appBarDefaults?.label : null;
    final baseStyle = toolbarStyle == null
        ? explicitStyle ?? ambientStyle()
        : ambientStyle().merge(toolbarStyle).merge(explicitStyle);
    final foreground =
        iosStyle?.foregroundColor ??
        resolve(
          contentLocalStyle?.foregroundColor,
          contentThemeStyle?.foregroundColor,
        );
    var effectiveStyle =
        (foreground == null ? baseStyle : baseStyle.copyWith(color: foreground))
            .merge(text?.style);
    if (iosStyle?.foregroundColor != null) {
      effectiveStyle = effectiveStyle.copyWith(
        color: iosStyle!.foregroundColor,
      );
    }
    var flattened = text?.textSpan == null
        ? null
        : FlattenedText.fromSpan(text!.textSpan!, defaultStyle: effectiveStyle);
    if (flattened != null && iosStyle?.foregroundColor != null) {
      flattened = FlattenedText(
        plainText: flattened.plainText,
        runs: [
          for (final run in flattened.runs)
            TextRun(
              start: run.start,
              end: run.end,
              style: run.style.copyWith(color: iosStyle!.foregroundColor),
            ),
        ],
      );
    }
    final title = flattened?.plainText ?? text?.data ?? '';
    final metrics = effectiveStyle.metricsIdentity;
    final nativeTypography = context.platform == 2;
    if (nativeTypography && context.nativeButtonTypographyVersion != 1) {
      throw UnsupportedError(
        'Android native-default button typography requires native button typography capability 1; rebuild/update the host.',
      );
    }
    final iconSource = element._iconSource;
    final icon = iconSource?.widget as Icon?;
    final specifiedIconSize =
        iosStyle?.symbolSize ??
        resolve(
          (systemIconItem ? contentLocalStyle : localStyle)?.iconSize,
          (systemIconItem ? contentThemeStyle : themeStyle)?.iconSize,
        ) ??
        appBarDefaults?.icon?.size;
    final controlSize = iosStyle?.controlSize;
    final iosControlSize = context.platform == 1 && controlSize != null
        ? controlSize.index + 1
        : 0;
    if (iosControlSize != 0 && context.mappingVersion < 6) {
      throw UnsupportedError(
        'IOSIconButtonStyle.controlSize requires iOS measurement ABI v8.',
      );
    }
    final nativeIconSize =
        context.platform == 1 &&
        icon?.sfSymbol != null &&
        icon!.size == null &&
        specifiedIconSize == null &&
        icon.applyTextScaling != true;
    if (nativeIconSize && context.mappingVersion < 5) {
      throw UnsupportedError(
        'Native button icon sizing requires iOS measurement ABI v7.',
      );
    }
    final nativeIconMetrics = context.platform == 2 && icon != null;
    if (nativeIconMetrics && context.nativeButtonIconMetricsVersion != 1) {
      throw UnsupportedError(
        'Android button icons require native icon metrics capability 1. Rebuild/update the native host.',
      );
    }
    final absentIconSize =
        nativeIconMetrics && icon.size == null && specifiedIconSize == null;
    final iconSizeScale = absentIconSize && icon.applyTextScaling == true
        ? MediaQuery.maybeTextScaleFactorOf(iconSource!) ?? 1.0
        : 1.0;
    final iconSize = absentIconSize
        ? null
        : nativeIconSize
        ? 0.0
        : icon?.resolvedSize(
                iconSource,
                buttonSize: specifiedIconSize,
                overrideSize: iosStyle?.symbolSize,
              ) ??
              0.0;
    final iconOrder =
        (element._contentTerminal is _NativeIconTitleElement
            ? (element._contentTerminal!.widget as _NativeIconTitle).alignment
            : null) ??
        localStyle?.iconAlignment ??
        themeStyle?.iconAlignment ??
        IconAlignment.start;
    final iconColor =
        (context.platform == 1 ? barStyle?.foregroundColor : null) ??
        iosStyle?.foregroundColor ??
        icon?.color ??
        resolve(contentLocalStyle?.iconColor, contentThemeStyle?.iconColor) ??
        foreground ??
        appBarDefaults?.icon?.color;
    final gapScale = (scale * metrics.fontSize / 14).clamp(1.0, 2.0) - 1;
    final iconGap = nativeIconMetrics
        ? null
        : icon == null || iconButton != null
        ? 0.0
        : 8.0 - 4.0 * gapScale;
    final outline = resolve(localStyle?.shape, themeStyle?.shape);
    final border = resolve(localStyle?.side, themeStyle?.side) ?? outline?.side;
    double? corner;
    if (outline is RoundedRectangleBorder) {
      if (!outline.borderRadius.isCircular) {
        throw UnsupportedError(
          'Button shape requires uniform circular corners.',
        );
      }
      corner = outline.borderRadius.topLeft.x;
    } else if (outline != null && outline is! StadiumBorder) {
      throw UnsupportedError(
        'Only rounded rectangle and stadium native button shapes are admitted.',
      );
    }
    if (corner != null && (!corner.isFinite || corner < 0) ||
        border != null && (!border.width.isFinite || border.width < 0) ||
        button.clipBehavior == Clip.antiAliasWithSaveLayer) {
      throw UnsupportedError('Invalid border or unsupported button clipping.');
    }
    final padding =
        iosStyle?.contentInsets ??
        resolve(localStyle?.padding, themeStyle?.padding);
    final minimum =
        resolve(geometryLocal?.minimumSize, geometryTheme?.minimumSize) ??
        Size.zero;
    final maximum =
        resolve(geometryLocal?.maximumSize, geometryTheme?.maximumSize) ??
        Size.infinite;
    final fixed =
        (!element.hosted ? iosStyle?.visualSize : null) ??
        resolve(geometryLocal?.fixedSize, geometryTheme?.fixedSize);
    if (![minimum.width, minimum.height].every((v) => v.isFinite && v >= 0) ||
        [maximum.width, maximum.height].any((v) => v.isNaN || v < 0) ||
        maximum.width < minimum.width ||
        maximum.height < minimum.height ||
        (fixed != null &&
            [fixed.width, fixed.height].any((v) => v.isNaN || v < 0))) {
      throw ArgumentError('Invalid button style size bounds.');
    }
    final sharedBackground =
        context.platform == 1 &&
            element.hosted &&
            iconButton != null &&
            button._iosBarItem?._prominent == false
        ? null
        : resolve(
            (systemIconItem ? contentLocalStyle : localStyle)?.backgroundColor,
            (systemIconItem ? contentThemeStyle : themeStyle)?.backgroundColor,
          );
    final background =
        (hostedBarControl && barStyle._prominent ? barStyle.fill : null) ??
        iosStyle?.backgroundColor ??
        sharedBackground;

    Color? nativeOverlay(WidgetStateProperty<Color?>? property) {
      // UIKit owns ordinary system-button feedback. A Material overlay derived
      // from foreground styling is not an explicit native background request.
      // Ignore it before fallthrough so explicit component overlays still apply.
      if (property is _TextButtonOverlay) {
        return property.resolveNative(context.platform, stateSet);
      }
      return property?.resolve(stateSet);
    }

    final overlay =
        nativeOverlay(localStyle?.overlayColor) ??
        nativeOverlay(themeStyle?.overlayColor);
    final direction = (resolved['textDirection']! as NativeIntValue).value;
    final labelAlignment = resolved['textAlign'] as NativeIntValue?;
    final contentAlignment = (localStyle?.alignment ?? themeStyle?.alignment)
        ?.resolve(direction == 0 ? TextDirection.rtl : TextDirection.ltr);
    if (contentAlignment != null &&
        (!contentAlignment.x.isFinite ||
            !contentAlignment.y.isFinite ||
            contentAlignment.x.abs() > 1 ||
            contentAlignment.y.abs() > 1 ||
            !const [-1.0, 0.0, 1.0].contains(contentAlignment.x) ||
            !const [-1.0, 0.0, 1.0].contains(contentAlignment.y))) {
      throw ArgumentError(
        'Native button alignment admits the nine edge/centre positions.',
      );
    }
    final alignment = contentAlignment == null
        ? (labelAlignment == null ? 0 : labelAlignment.value + 1)
        : contentAlignment.x < 0
        ? 1
        : contentAlignment.x > 0
        ? 2
        : 0;
    // ADR-0038: the same resource resolution (and iOS rejection) as the Icon
    // leaf, even for a zero-size square. An empty square keeps tag 2; a system
    // symbol is its own kind (tag 3), never a glyph.
    final iconResource = icon?.resolveResource(iconSource, context);
    final resource = iconSize == 0 && !nativeIconSize ? null : iconResource;
    final glyph = resource?.glyph;
    final symbol = resource?.symbol;
    final request = ConfiguredButtonMeasurementRequest(
      context: context,
      typographyVersion: nativeTypography ? 1 : 0,
      iconMetricsVersion: nativeIconMetrics ? 1 : 0,
      iconSizeScale: iconSizeScale,
      family: iconButton == null ? 1 : 2,
      style: iconButton?._profile ?? labelProfile,
      title: title,
      titleMode: flattened == null ? 0 : 1,
      spans: flattened?.toMetricRuns(scale, nativeTypography) ?? const [],
      iconTag: icon == null
          ? 0
          : symbol != null
          ? (nativeIconSize ? 4 : 3)
          : glyph == null
          ? 2
          : 1,
      iconSelector: glyph?.selector(icon!.fontWeight) ?? '',
      iconSymbol: symbol ?? '',
      iconCodePoint: glyph?.codePoint ?? 0,
      iconFontWeight: resource == null
          ? 0
          : (iosStyle?.symbolWeight ?? icon!.fontWeight ?? FontWeight.normal)
                .value,
      iconSize: iconSize,
      iosControlSize: iosControlSize,
      iosAppearance: iosAppearance,
      iosCornerStyle: iosCornerStyle,
      iconGap: iconGap,
      iconPlacement: icon == null ? 0 : iconOrder.index,
      iconMirror: glyph != null && icon!.mirrored(iconSource),
      paddingMode: padding == null ? 0 : 1,
      padding:
          padding?.resolve(
            direction == 0 ? TextDirection.rtl : TextDirection.ltr,
          ) ??
          EdgeInsets.zero,
      fontSize: nativeTypography
          ? effectiveStyle.fontSize ?? 0
          : metrics.fontSize,
      fontWeight: nativeTypography
          ? effectiveStyle.fontWeight
          : metrics.fontWeight,
      fontStyle: nativeTypography
          ? effectiveStyle.fontStyle
          : metrics.fontStyle,
      fontFamily: metrics.fontFamily,
      textScaleFactor: scale,
      direction: direction,
      alignment: alignment,
      brightness: brightness == Brightness.light ? 1 : 0,
    );
    if (context.mappingVersion < 3 && (flattened != null || icon != null)) {
      throw UnsupportedError(
        'Native rich title and icon fitting requires measurement v5.',
      );
    }
    request.validate();
    return _ButtonConfiguration(
      request,
      Map.unmodifiable({
        ...nativeThemeProperties(element, context),
        'title': NativeValue.string(request.title),
        if (flattened != null)
          'buttonAttributedTitle': NativeValue.attributedText(
            flattened.toNativeAttributedText(scale, nativeTypography),
          ),
        // A menu-only host preserves the equivalent system item's contextual
        // fitting. Existing configured controls keep their factory semantics.
        if ((barAppearance && element._ordinaryRequiresHostedControl) ||
            iosStyle?._requiresNativeStyle == true ||
            (iosStyle != null && iconButton == null))
          'buttonIOSNativeStyle': const NativeValue.bool(true),
        if (iosAppearance != 0)
          'buttonIOSAppearance': NativeValue.int(iosAppearance),
        if (iosCornerStyle != 0)
          'buttonIOSCornerStyle': NativeValue.int(iosCornerStyle),
        if (iosStyle?.cornerRadius != null)
          'buttonCornerRadius': NativeValue.double(iosStyle!.cornerRadius!),
        if (iosStyle?.borderWidth != null)
          'buttonBorderWidth': NativeValue.double(iosStyle!.borderWidth!),
        if (iosStyle?.borderColor != null)
          'buttonBorderColor': NativeValue.fromColor(iosStyle!.borderColor!),
        for (final group in [if (!composed) 'Foreground', 'Background'])
          for (final state in [
            'Disabled',
            'Highlighted',
            'Selected',
            'Focused',
          ])
            if (_iosStateColor(
                  group == 'Foreground'
                      ? iosStyle?.foregroundStateColors
                      : iosStyle?.backgroundStateColors,
                  state,
                )
                case final Color color)
              'buttonIOS$group$state': NativeValue.fromColor(color),
        if (iosControlSize != 0)
          'buttonIOSControlSize': NativeValue.int(iosControlSize),
        if (nativeIconMetrics) ...{
          'buttonIconMetricsVersion': const NativeValue.int(1),
          'buttonIconSizeScale': NativeValue.double(iconSizeScale),
        },
        if (icon != null) ...{
          'buttonIconTag': NativeValue.int(request.iconTag),
          'buttonIconSelector': NativeValue.string(request.iconSelector),
          if (request.iconTag >= 3)
            'buttonIconSymbol': NativeValue.string(request.iconSymbol),
          'buttonIconCodePoint': NativeValue.int(request.iconCodePoint),
          'buttonIconFontWeight': NativeValue.int(request.iconFontWeight),
          'buttonIconSize': NativeValue.double(request.iconSize ?? -1),
          'buttonIconGap': NativeValue.double(request.iconGap ?? -1),
          'buttonIconPlacement': NativeValue.int(request.iconPlacement),
          'buttonIconMirror': NativeValue.bool(request.iconMirror),
          if (iconColor != null)
            'buttonIconColor': NativeValue.fromColor(iconColor),
        },
        if (border != null) ...{
          'buttonBorderWidth': NativeValue.double(
            border.style == BorderStyle.none ? 0 : border.width,
          ),
          'buttonBorderColor': NativeValue.fromColor(border.color),
        },
        if (outline != null)
          'buttonShape': NativeValue.int(outline is StadiumBorder ? 2 : 1),
        if (corner != null) 'buttonCornerRadius': NativeValue.double(corner),
        'buttonClip': NativeValue.bool(
          (button.clipBehavior ?? Clip.none) != Clip.none,
        ),
        'buttonSemanticRole': NativeValue.bool(button.isSemanticButton ?? true),
        if (localStyle?.enableFeedback ?? themeStyle?.enableFeedback
            case final feedback?)
          'buttonEnableFeedback': NativeValue.bool(feedback),
        'enabled': NativeValue.bool(button.enabled),
        'buttonFocusRequest': NativeValue.int(element._focusRequest),
        'buttonFocusTarget': NativeValue.bool(element._focusTarget),
        'buttonCanRequestFocus': NativeValue.bool(
          element.focus.canRequestFocus,
        ),
        if (contentAlignment != null)
          'buttonVerticalAlignment': NativeValue.double(contentAlignment.y),
        if (background != null)
          'buttonBackground': NativeValue.fromColor(background),
        if (overlay != null) 'buttonOverlay': NativeValue.fromColor(overlay),
        if (!composed && effectiveStyle.color != null)
          'textColor': NativeValue.fromColor(effectiveStyle.color!),
        'buttonResolvedForeground': NativeValue.bool(
          foreground != null ||
              text?.style?.color != null ||
              toolbarStyle?.color != null,
        ),
        'buttonFamily': NativeValue.int(request.family),
        'buttonStyle': NativeValue.int(request.style),
        if (iconButton != null) ...{
          'buttonSelected': NativeValue.bool(iconButton.isSelected == true),
          'buttonSelectable': NativeValue.bool(iconButton.isSelected != null),
          if (iconButton.tooltip ?? icon?.semanticLabel case final label?)
            'semanticsLabel': NativeValue.string(label),
        },
        'buttonMappingVersion': NativeValue.int(context.mappingVersion),
        if (context.mappingVersion >= 2) ...{
          'buttonPaddingMode': NativeValue.int(request.paddingMode),
          'buttonPaddingLeft': NativeValue.double(request.padding.left),
          'buttonPaddingTop': NativeValue.double(request.padding.top),
          'buttonPaddingRight': NativeValue.double(request.padding.right),
          'buttonPaddingBottom': NativeValue.double(request.padding.bottom),
        },
        'buttonMetricContext': NativeValue.int(context.metricContextSerial),
        'buttonResourceIdentity': NativeValue.string(context.resourceIdentity),
        'buttonLocale': NativeValue.string(context.locale),
        'buttonDensity': NativeValue.double(context.density),
        if (nativeTypography)
          'buttonTypographyVersion': const NativeValue.int(1),
        'buttonFontSize': NativeValue.double(request.fontSize),
        'buttonTextScale': NativeValue.double(request.textScaleFactor),
        'buttonFontWeight': NativeValue.int(request.fontWeight?.value ?? 0),
        'buttonFontStyle': NativeValue.int(request.fontStyle?.index ?? 255),
        if (request.fontFamily != null)
          'buttonFontFamily': NativeValue.string(request.fontFamily!),
        'textDirection': NativeValue.int(direction),
        'buttonAlignment': NativeValue.int(alignment),
        'buttonLinePolicy': const NativeValue.int(0),
        'buttonBrightness': NativeValue.int(request.brightness),
        if (resolved.containsKey('semanticsLabel'))
          'semanticsLabel': resolved['semanticsLabel']!,
      }),
      _styleConstraints(
        geometryLocal,
        geometryTheme,
        minimum,
        maximum,
        separateGeometry: separateGeometry,
      ),
      fixed,
      separateGeometry: separateGeometry,
      interactionMinimum:
          (!element.hosted ? iosStyle?.minimumTapTargetSize : null) ??
          (separateGeometry &&
                  (geometryLocal?.tapTargetSize ??
                          geometryTheme?.tapTargetSize) ==
                      MaterialTapTargetSize.padded
              ? Size(
                  48 +
                      (geometryLocal?.visualDensity ??
                              geometryTheme?.visualDensity ??
                              VisualDensity.standard)
                          .baseSizeAdjustment
                          .dx,
                  48 +
                      (geometryLocal?.visualDensity ??
                              geometryTheme?.visualDensity ??
                              VisualDensity.standard)
                          .baseSizeAdjustment
                          .dy,
                )
              : Size.zero),
    );
  }

  static BoxConstraints _styleConstraints(
    ButtonStyle? local,
    ButtonStyle? theme,
    Size minimum,
    Size maximum, {
    bool separateGeometry = false,
  }) {
    final density =
        local?.visualDensity ?? theme?.visualDensity ?? VisualDensity.standard;
    if (!density.horizontal.isFinite ||
        !density.vertical.isFinite ||
        density.horizontal.abs() > 4 ||
        density.vertical.abs() > 4) {
      throw ArgumentError('Invalid button density.');
    }
    final padded =
        !separateGeometry &&
        (local?.tapTargetSize ?? theme?.tapTargetSize) ==
            MaterialTapTargetSize.padded;
    return density.effectiveConstraints(
      BoxConstraints(
        minWidth: padded
            ? minimum.width
                  .clamp(48, double.infinity)
                  .clamp(0, maximum.width)
                  .toDouble()
            : minimum.width,
        maxWidth: maximum.width,
        minHeight: padded
            ? minimum.height
                  .clamp(48, double.infinity)
                  .clamp(0, maximum.height)
                  .toDouble()
            : minimum.height,
        maxHeight: maximum.height,
      ),
    );
  }
}

class _ConfiguredButtonLayoutNode extends LayoutNode {
  _ConfiguredButtonLayoutNode(this.root);

  final NativeControlRootElement root;
  _ButtonConfiguration? _configuration;
  void Function()? requireReady;
  bool _genericButton = false;
  _HostedContentElement? composedContent;
  void Function()? geometryChanged;

  double visualInsetX = 0;
  double visualInsetY = 0;

  @override
  LayoutNode? copyIsolatedLeaf() {
    if (composedContent != null) return null;
    if (_genericButton) return NativeLeafLayoutNode(() {});
    return _configuration == null ? null : IsolatedResolvedLeaf(this);
  }

  set genericButton(bool value) {
    if (_genericButton == value) return;
    _genericButton = value;
    markNeedsLayout();
  }

  set configuration(_ButtonConfiguration next) {
    final previous = _configuration;
    _configuration = next;
    if (previous?.request != next.request ||
        previous?.styleConstraints != next.styleConstraints ||
        previous?.fixedSize != next.fixedSize ||
        previous?.separateGeometry != next.separateGeometry ||
        previous?.interactionMinimum != next.interactionMinimum) {
      markNeedsLayout();
    }
  }

  @override
  void performLayout() {
    requireReady?.call();
    if (_genericButton) {
      final c = constraints!;
      if (!c.isTight || !c.maxWidth.isFinite || !c.maxHeight.isFinite) {
        throw StateError('Button requires finite tight constraints.');
      }
      final previous = hasSize ? size : null;
      size = c.biggest;
      if (previous != size) root.markNativeGeometryChanged();
      return;
    }
    final configuration = _configuration;
    final service = root.measurementService;
    if (configuration == null || service == null) {
      throw StateError('Configured button layout is unresolved.');
    }
    final c = configuration.constraintsWithin(constraints!);
    Size? preferredContent;
    final content = composedContent;
    if (content != null) {
      final parent = constraints!;
      if (!parent.maxWidth.isFinite || !parent.maxHeight.isFinite) {
        throw StateError(
          'Composed body IconButton requires finite width and height constraints. Use SizedBox or ConstrainedBox.',
        );
      }
      content.offer = Size(parent.maxWidth, parent.maxHeight);
      content.contentRoot!.layoutNode.layout(
        BoxConstraints(maxWidth: parent.maxWidth, maxHeight: parent.maxHeight),
        parentUsesSize: true,
      );
      preferredContent = content.preferred;
    }
    final request = configuration.measurementWithin(
      constraints!,
      preferredContent: preferredContent,
    );
    request.validate();
    final measured = service.measureButton(request).size;
    if (!measured.width.isFinite ||
        measured.width < 0 ||
        !measured.height.isFinite ||
        measured.height < 0) {
      throw StateError('Invalid configured button measurement.');
    }
    final previous = hasSize ? size : null;
    final visible = c.constrain(measured);
    final target = configuration.interactionMinimum;
    size = configuration.separateGeometry
        ? constraints!.constrain(
            Size(
              visible.width < target.width ? target.width : visible.width,
              visible.height < target.height ? target.height : visible.height,
            ),
          )
        : visible;
    final insetX = (size.width - visible.width) / 2;
    final insetY = (size.height - visible.height) / 2;
    if (visualInsetX != insetX || visualInsetY != insetY) {
      visualInsetX = insetX;
      visualInsetY = insetY;
      geometryChanged?.call();
    }
    if (previous != size) root.markNativeGeometryChanged();
  }

  @override
  void visitChildren(void Function(LayoutNode) visitor) {}
}

/// Logical title/image roles. It performs no structural or native child layout.
class _NativeIconTitle extends Widget {
  const _NativeIconTitle({
    required this.icon,
    required this.label,
    this.alignment,
  });

  final Widget icon;
  final Widget label;
  final IconAlignment? alignment;

  @override
  Element createElement() => _NativeIconTitleElement(this);
}

class _NativeIconTitleElement extends Element {
  _NativeIconTitleElement(_NativeIconTitle super.widget);

  Element? icon;
  Element? label;

  @override
  void mount(Element? parent, Object? slot) {
    super.mount(parent, slot);
    performRebuild();
  }

  @override
  void update(covariant _NativeIconTitle widget) {
    super.update(widget);
    performRebuild();
  }

  @override
  void performRebuild() {
    final content = widget as _NativeIconTitle;
    icon = updateChild(icon, content.icon, 0);
    label = updateChild(label, content.label, 1);
    super.performRebuild();
    scopedChildReconciled();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (icon != null) visitor(icon!);
    if (label != null) visitor(label!);
  }
}

class _ProjectedIconElement extends Element {
  _ProjectedIconElement(Icon super.widget, this.button);

  final _ConfiguredButtonElement button;

  void resolveAndPublish() {
    (widget as Icon).computeProperties(this);
    button._ready = false;
    super.performRebuild();
  }

  @override
  void mount(Element? parent, Object? slot) {
    super.mount(parent, slot);
    resolveAndPublish();
  }

  @override
  void update(covariant Icon widget) {
    super.update(widget);
    resolveAndPublish();
  }

  @override
  void performRebuild() {
    resolveAndPublish();
    button.markNeedsBuild();
  }
}

Color? _iosStateColor(IOSButtonStateColors? colors, String state) =>
    switch (state) {
      'Disabled' => colors?.disabled,
      'Highlighted' => colors?.highlighted,
      'Selected' => colors?.selected,
      'Focused' => colors?.focused,
      _ => null,
    };
