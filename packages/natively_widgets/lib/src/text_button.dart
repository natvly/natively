import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'button_style.dart';
import 'focus_node.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'native_theme.dart';
import 'navigation/activity.dart';
import 'text.dart';
import 'text_button_theme.dart';
import 'text_style.dart';
import 'widget_state.dart';

/// A configured native text button whose component child resolves to plain [Text].
///
/// Native controls own title arrangement, appearance and press feedback. The
/// child supplies its admitted text properties without creating a native label.
class TextButton extends NativeControl {
  const TextButton({
    super.key,
    required this.onPressed,
    this.onLongPress,
    this.onHover,
    this.onFocusChange,
    this.style,
    this.focusNode,
    this.autofocus = false,
    this.statesController,
    required Widget super.child,
  });

  factory TextButton.icon({
    Key? key,
    required VoidCallback? onPressed,
    VoidCallback? onLongPress,
    ValueChanged<bool>? onHover,
    ValueChanged<bool>? onFocusChange,
    ButtonStyle? style,
    FocusNode? focusNode,
    bool autofocus = false,
    WidgetStatesController? statesController,
    Widget? icon,
    required Widget label,
  }) {
    if (icon != null) {
      throw UnsupportedError(
        'Non-null TextButton icons await the resource contract.',
      );
    }
    return TextButton(
      key: key,
      onPressed: onPressed,
      onLongPress: onLongPress,
      onHover: onHover,
      onFocusChange: onFocusChange,
      style: style,
      focusNode: focusNode,
      autofocus: autofocus,
      statesController: statesController,
      child: label,
    );
  }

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
  }) {
    WidgetStateProperty<Color?>? color(Color? normal, Color? disabled) =>
        normal == null && disabled == null
        ? null
        : WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.disabled) ? disabled : normal,
          );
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
    );
  }

  final VoidCallback? onPressed;

  final VoidCallback? onLongPress;
  final ValueChanged<bool>? onHover;
  final ValueChanged<bool>? onFocusChange;
  final ButtonStyle? style;
  final FocusNode? focusNode;
  final bool autofocus;
  final WidgetStatesController? statesController;

  bool get enabled => onPressed != null || onLongPress != null;

  @override
  NativeViewType get viewType => const NativeViewType('TextButton');

  @override
  Map<String, Function> get callbacks => {
    'onPressed': ?onPressed,
    'onLongPress': ?onLongPress,
  };

  @override
  Map<String, NativeValue> get properties =>
      throw StateError('TextButton requires mounted projected content.');

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    if (context is! _TextButtonElement) {
      throw StateError('TextButton requires its configured element.');
    }
    context.ensureNativeConfigurationReady();
    return context._configuration!.properties;
  }

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      _ConfiguredButtonLayoutNode(root);

  @override
  NativeControlElement createElement() => _TextButtonElement(this);
}

/// Retains styleFrom provenance through ButtonStyle.copyWith/merge and themes.
/// Keeps public state resolution while separating native feedback mapping.
class _TextButtonOverlay extends WidgetStateProperty<Color?> {
  const _TextButtonOverlay(this.color, {required this.derivedFromForeground});

  final Color color;
  final bool derivedFromForeground;

  @override
  Color? resolve(Set<WidgetState> states) {
    if (color.value == 0) return color;

    final alpha =
        states.contains(WidgetState.pressed) ||
            states.contains(WidgetState.focused)
        ? 0x1a
        : states.contains(WidgetState.hovered)
        ? 0x14
        : null;

    return alpha == null
        ? null
        : Color((color.value & 0x00ffffff) | (alpha << 24));
  }
}

class _TextButtonElement extends NativeControlElement implements FocusClient {
  _TextButtonElement(TextButton super.widget);

  _ButtonConfiguration? _configuration;
  bool _ready = false;
  WidgetStatesController? _internalController;
  WidgetStatesController? _attachedController;
  FocusNode? _internalFocus;
  FocusNode? _attachedFocus;
  int _focusRequest = 0;
  bool _focusTarget = false;
  final _nativeStates = <WidgetState>{};

  TextButton get button => control as TextButton;
  WidgetStatesController get states =>
      button.statesController ??
      (_internalController ??= WidgetStatesController());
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
    ...button.callbacks,
    'buttonPressed': (Object? payload) =>
        _nativeState('buttonPressed', payload),
    'buttonHover': (Object? payload) => _nativeState('buttonHover', payload),
    'buttonFocus': (Object? payload) => _nativeState('buttonFocus', payload),
  };

  @override
  bool get isEligibleForFocusTraversal =>
      isActive &&
      button.enabled &&
      focus.canRequestFocus &&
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
    if (text.textSpan != null ||
        text.data == null ||
        text.data!.contains(RegExp(r'[\r\n\u0085\u2028\u2029]'))) {
      throw UnsupportedError(
        'TextButton admits single-line plain Text content.',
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
    (layoutNode as _ConfiguredButtonLayoutNode).requireReady =
        ensureNativeConfigurationReady;
  }

  @override
  void update(covariant TextButton newWidget) {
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
    if (candidate.runtimeType == Text) {
      _validateText(candidate as Text);
      return _ProjectedTextElement(candidate, this);
    }
    if (candidate is StatelessWidget ||
        candidate is StatefulWidget ||
        candidate is InheritedWidget) {
      return null;
    }
    throw UnsupportedError(
      'TextButton content must resolve through non-layout components to plain Text.',
    );
  }

  @override
  void scopedChildReconciled() {
    _ready = false;
    markNeedsBuild();
  }

  _ProjectedTextElement? get _source {
    Element? current = child;
    while (current is ComponentElement) {
      if (!current.isActive) return null;
      current = current.child;
    }
    return current is _ProjectedTextElement &&
            current.isActiveDescendantOf(this)
        ? current
        : null;
  }

  @override
  bool get childConfigurationPending {
    Element? current = child;
    while (current is ComponentElement) {
      if (current.dirty) return true;
      current = current.child;
    }
    return false;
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

  @override
  void completeChildConfiguration() {
    _ready = false;
    final source = _source;
    if (source is! _ProjectedTextElement || !_owns(source)) {
      throw StateError('TextButton has no current projected Text.');
    }
    source.resolveAndPublish();
    final context = root.measurementContext;
    if (context == null || root.measurementService == null) {
      throw UnsupportedError('TextButton needs negotiated button measurement.');
    }
    final brightness = getInheritedWidgetOfExactType<Theme>() == null
        ? MediaQuery.maybePlatformBrightnessOf(this) ?? Brightness.light
        : Theme.brightnessOf(this);
    final next = _ButtonConfiguration.resolve(
      control as TextButton,
      source,
      context,
      brightness,
      this,
    );
    final node = layoutNode as _ConfiguredButtonLayoutNode;
    node.configuration = next;
    _configuration = next;
    _ready = true;
  }

  @override
  void ensureNativeConfigurationReady() {
    final source = _source;
    if (!_ready ||
        childConfigurationPending ||
        source is! _ProjectedTextElement ||
        source.dirty ||
        !_owns(source) ||
        _configuration?.request.context != root.measurementContext) {
      throw StateError('TextButton configuration is unresolved.');
    }
  }

  @override
  void updateMeasurementContext(ConfiguredButtonMeasurementContext? context) {
    _ready = false;
    (layoutNode as _ConfiguredButtonLayoutNode).markNeedsLayout();
    markNeedsBuild();
    scheduleDirtyDescendantsForRetry();
  }
}

/// A logical Text role selected before inflation; never a layout/native leaf.
class _ProjectedTextElement extends Element {
  _ProjectedTextElement(Text super.widget, this.button);

  final _TextButtonElement button;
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
    this.fixedSize,
  );

  final ConfiguredButtonMeasurementRequest request;
  final Map<String, NativeValue> properties;
  final BoxConstraints styleConstraints;
  final Size? fixedSize;

  static _ButtonConfiguration resolve(
    TextButton button,
    _ProjectedTextElement source,
    ConfiguredButtonMeasurementContext context,
    Brightness brightness,
    _TextButtonElement element,
  ) {
    final text = source.widget as Text;
    final resolved = source.resolved!;
    final themeStyle = TextButtonTheme.of(element).style;
    final stateSet = Set<WidgetState>.unmodifiable(
      {...element.states.value, if (!button.enabled) WidgetState.disabled}
        ..removeWhere(
          (state) => state == WidgetState.disabled && button.enabled,
        ),
    );
    T? resolve<T>(
      WidgetStateProperty<T?>? local,
      WidgetStateProperty<T?>? inherited,
    ) => local?.resolve(stateSet) ?? inherited?.resolve(stateSet);
    final baseStyle =
        resolve(button.style?.textStyle, themeStyle?.textStyle) ??
        (source.getInheritedWidgetOfExactType<Theme>() == null
            ? null
            : Theme.textStyleOf(source)) ??
        const TextStyle();
    final foreground = resolve(
      button.style?.foregroundColor,
      themeStyle?.foregroundColor,
    );
    final effectiveStyle =
        (foreground == null ? baseStyle : baseStyle.copyWith(color: foreground))
            .merge(text.style);
    final metrics = effectiveStyle.metricsIdentity;
    final padding = resolve(button.style?.padding, themeStyle?.padding);
    final minimum =
        resolve(button.style?.minimumSize, themeStyle?.minimumSize) ??
        Size.zero;
    final maximum =
        resolve(button.style?.maximumSize, themeStyle?.maximumSize) ??
        Size.infinite;
    final fixed = resolve(button.style?.fixedSize, themeStyle?.fixedSize);
    if (![minimum.width, minimum.height].every((v) => v.isFinite && v >= 0) ||
        [maximum.width, maximum.height].any((v) => v.isNaN || v < 0) ||
        maximum.width < minimum.width ||
        maximum.height < minimum.height ||
        (fixed != null &&
            [fixed.width, fixed.height].any((v) => v.isNaN || v < 0))) {
      throw ArgumentError('Invalid button style size bounds.');
    }
    final background = resolve(
      button.style?.backgroundColor,
      themeStyle?.backgroundColor,
    );

    Color? nativeOverlay(WidgetStateProperty<Color?>? property) {
      // UIKit owns ordinary system-button feedback. A Material overlay derived
      // from foreground styling is not an explicit native background request.
      // Ignore it before fallthrough so explicit component overlays still apply.
      if (context.platform == 1 &&
          property is _TextButtonOverlay &&
          property.derivedFromForeground) {
        return null;
      }
      return property?.resolve(stateSet);
    }

    final overlay =
        nativeOverlay(button.style?.overlayColor) ??
        nativeOverlay(themeStyle?.overlayColor);
    final direction = (resolved['textDirection']! as NativeIntValue).value;
    final labelAlignment = resolved['textAlign'] as NativeIntValue?;
    final contentAlignment = (button.style?.alignment ?? themeStyle?.alignment)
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
    final request = ConfiguredButtonMeasurementRequest(
      context: context,
      title: text.data!,
      paddingMode: padding == null ? 0 : 1,
      padding:
          padding?.resolve(
            direction == 0 ? TextDirection.rtl : TextDirection.ltr,
          ) ??
          EdgeInsets.zero,
      fontSize: metrics.fontSize,
      fontWeight: metrics.fontWeight,
      fontStyle: metrics.fontStyle,
      fontFamily: metrics.fontFamily,
      textScaleFactor: source.scale,
      direction: direction,
      alignment: alignment,
      brightness: brightness == Brightness.light ? 1 : 0,
    );
    request.validate();
    return _ButtonConfiguration(
      request,
      Map.unmodifiable({
        'title': NativeValue.string(request.title),
        'enabled': NativeValue.bool(button.enabled),
        'buttonFocusRequest': NativeValue.int(element._focusRequest),
        'buttonFocusTarget': NativeValue.bool(element._focusTarget),
        'buttonCanRequestFocus': NativeValue.bool(
          element.focus.canRequestFocus,
        ),
        if (contentAlignment != null)
          'buttonVerticalAlignment': NativeValue.double(contentAlignment.y),
        if (background != null)
          'buttonBackground': NativeValue.color(background.value),
        if (overlay != null) 'buttonOverlay': NativeValue.color(overlay.value),
        if (effectiveStyle.color != null)
          'textColor': NativeValue.color(effectiveStyle.color!.value),
        'buttonResolvedForeground': NativeValue.bool(
          foreground != null || text.style?.color != null,
        ),
        'buttonFamily': const NativeValue.int(1),
        'buttonStyle': const NativeValue.int(1),
        'buttonMappingVersion': NativeValue.int(context.mappingVersion),
        if (context.mappingVersion == 2) ...{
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
        'buttonFontSize': NativeValue.double(request.fontSize),
        'buttonTextScale': NativeValue.double(request.textScaleFactor),
        'buttonFontWeight': NativeValue.int(request.fontWeight.value),
        'buttonFontStyle': NativeValue.int(request.fontStyle.index),
        if (request.fontFamily != null)
          'buttonFontFamily': NativeValue.string(request.fontFamily!),
        'textDirection': NativeValue.int(direction),
        'buttonAlignment': NativeValue.int(alignment),
        'buttonLinePolicy': const NativeValue.int(0),
        'buttonBrightness': NativeValue.int(request.brightness),
        if (resolved.containsKey('semanticsLabel'))
          'semanticsLabel': resolved['semanticsLabel']!,
      }),
      BoxConstraints(
        minWidth: minimum.width,
        maxWidth: maximum.width,
        minHeight: minimum.height,
        maxHeight: maximum.height,
      ),
      fixed,
    );
  }
}

class _ConfiguredButtonLayoutNode extends LayoutNode {
  _ConfiguredButtonLayoutNode(this.root);

  final NativeControlRootElement root;
  _ButtonConfiguration? _configuration;
  void Function()? requireReady;

  set configuration(_ButtonConfiguration next) {
    final previous = _configuration;
    _configuration = next;
    if (previous?.request != next.request ||
        previous?.styleConstraints != next.styleConstraints ||
        previous?.fixedSize != next.fixedSize) {
      markNeedsLayout();
    }
  }

  @override
  void performLayout() {
    requireReady?.call();
    final configuration = _configuration;
    final service = root.measurementService;
    if (configuration == null || service == null) {
      throw StateError('Configured button layout is unresolved.');
    }
    var c = configuration.styleConstraints.enforce(constraints!);
    final fixed = configuration.fixedSize;
    if (fixed != null) {
      final constrained = c.constrain(fixed);
      c = c.tighten(
        width: constrained.width.isFinite ? constrained.width : null,
        height: constrained.height.isFinite ? constrained.height : null,
      );
    }
    final base = configuration.request;
    final request = ConfiguredButtonMeasurementRequest(
      context: base.context,
      title: base.title,
      fontSize: base.fontSize,
      fontWeight: base.fontWeight,
      fontStyle: base.fontStyle,
      fontFamily: base.fontFamily,
      textScaleFactor: base.textScaleFactor,
      direction: base.direction,
      alignment: base.alignment,
      brightness: base.brightness,
      paddingMode: base.paddingMode,
      padding: base.padding,
      minWidth: c.minWidth,
      maxWidth: c.maxWidth,
      minHeight: c.minHeight,
      maxHeight: c.maxHeight,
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
    size = c.constrain(measured);
    if (previous != size) root.markNativeGeometryChanged();
  }

  @override
  void visitChildren(void Function(LayoutNode) visitor) {}
}
