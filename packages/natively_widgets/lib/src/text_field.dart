// Native editable text field widget for Natively.
//
// Conforms to docs/API_FIDELITY.md, docs/TEXT_INPUT.md, and the Flutter 3.47.2 baseline.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';

import 'directionality.dart';
import 'focus_node.dart';
import 'input_decoration.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'scroll_visibility.dart';
import 'text_editing_controller.dart';
import 'text_input_configuration.dart';
import 'text_style.dart';

/// Decoded payload for the 'edit' event emitted by the native text input control.
class _TextEditingPayload {
  const _TextEditingPayload({
    required this.text,
    required this.selectionBase,
    required this.selectionExtent,
    required this.composingStart,
    required this.composingEnd,
  });

  final String text;
  final int selectionBase;
  final int selectionExtent;
  final int composingStart;
  final int composingEnd;

  /// Decodes a binary wire buffer into a [TextEditingPayload].
  ///
  /// Wire layout:
  /// - `textLength`: uint32 (Little-Endian)
  /// - `textUtf8`: bytes
  /// - `selectionBase`: int32 (Little-Endian)
  /// - `selectionExtent`: int32 (Little-Endian)
  /// - `composingStart`: int32 (Little-Endian)
  /// - `composingEnd`: int32 (Little-Endian)
  static _TextEditingPayload decode(Uint8List bytes) {
    if (bytes.length < 20) {
      throw FormatException(
        'TextEditingPayload buffer truncated: length ${bytes.length}',
      );
    }
    final data = ByteData.sublistView(bytes);
    final textLen = data.getUint32(0, Endian.little);
    if (bytes.length != 20 + textLen) {
      throw const FormatException('TextEditingPayload text truncated');
    }
    final text = utf8.decode(
      bytes.sublist(4, 4 + textLen),
      allowMalformed: false,
    );
    final offset = 4 + textLen;
    final selectionBase = data.getInt32(offset, Endian.little);
    final selectionExtent = data.getInt32(offset + 4, Endian.little);
    final composingStart = data.getInt32(offset + 8, Endian.little);
    final composingEnd = data.getInt32(offset + 12, Endian.little);

    final payload = _TextEditingPayload(
      text: text,
      selectionBase: selectionBase,
      selectionExtent: selectionExtent,
      composingStart: composingStart,
      composingEnd: composingEnd,
    );
    payload._validate();
    return payload;
  }

  void _validate() {
    final textLength = text.length;
    final selectionUnset = selectionBase == -1 && selectionExtent == -1;
    final selectionValid =
        selectionBase >= 0 &&
        selectionExtent >= 0 &&
        selectionBase <= textLength &&
        selectionExtent <= textLength;
    if (!selectionUnset && !selectionValid) {
      throw const FormatException('Invalid text selection range');
    }
    final composingUnset = composingStart == -1 && composingEnd == -1;
    final composingValid =
        composingStart >= 0 &&
        composingEnd >= composingStart &&
        composingEnd <= textLength;
    if (!composingUnset && !composingValid) {
      throw const FormatException('Invalid composing range');
    }
  }

  /// Encodes this payload into binary bytes.
  Uint8List encode() {
    _validate();
    final textBytes = utf8.encode(text);
    final totalLen = 4 + textBytes.length + 16;
    final bytes = Uint8List(totalLen);
    final data = ByteData.sublistView(bytes);

    data.setUint32(0, textBytes.length, Endian.little);
    bytes.setRange(4, 4 + textBytes.length, textBytes);
    final offset = 4 + textBytes.length;
    data.setInt32(offset, selectionBase, Endian.little);
    data.setInt32(offset + 4, selectionExtent, Endian.little);
    data.setInt32(offset + 8, composingStart, Endian.little);
    data.setInt32(offset + 12, composingEnd, Endian.little);

    return bytes;
  }
}

/// Binary payload for the native `submit` event.
class _TextSubmitPayload {
  const _TextSubmitPayload(this.text);

  final String text;

  Uint8List encode() {
    final textBytes = utf8.encode(text);
    final bytes = Uint8List(4 + textBytes.length);
    final data = ByteData.sublistView(bytes);
    data.setUint32(0, textBytes.length, Endian.little);
    bytes.setRange(4, bytes.length, textBytes);
    return bytes;
  }

  static _TextSubmitPayload decode(Uint8List bytes) {
    if (bytes.length < 4) {
      throw const FormatException('TextSubmitPayload buffer truncated');
    }
    final length = ByteData.sublistView(bytes).getUint32(0, Endian.little);
    if (bytes.length != 4 + length) {
      throw const FormatException('TextSubmitPayload length mismatch');
    }
    return _TextSubmitPayload(
      utf8.decode(bytes.sublist(4), allowMalformed: false),
    );
  }
}

/// A Material Design text field backed by genuine platform native controls:
/// - iOS: [UITextField] (or [UITextView] when multiline).
/// - Android: `EditText`.
class TextField extends NativeControl {
  /// Creates a native text field.
  const TextField({
    super.key,
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.style,
    this.textAlign = TextAlign.start,
    this.textDirection,
    this.readOnly = false,
    this.autofocus = false,
    this.obscureText = false,
    this.autocorrect,
    this.enableSuggestions = true,
    this.maxLines = 1,
    this.scrollPadding = const EdgeInsets.all(20.0),
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
    this.enabled,
    this.selectAllOnFocus,
    this.onTap,
    this.canRequestFocus = true,
  }) : assert(maxLines == 1 || maxLines == null),
       assert(
         !obscureText || maxLines == 1,
         'Obscured fields cannot be multiline.',
       );

  /// Controls the text being edited.
  final TextEditingController? controller;

  /// Defines the keyboard focus for this widget.
  final FocusNode? focusNode;

  /// The decoration to show around the text field.
  final InputDecoration? decoration;

  /// The type of keyboard to use for editing the text.
  final TextInputType? keyboardType;

  /// The type of action button to use for the keyboard.
  final TextInputAction? textInputAction;

  /// Configures how the keyboard automatically capitalizes text.
  final TextCapitalization textCapitalization;

  /// The style to use for the text being edited.
  final TextStyle? style;

  /// How the text should be aligned horizontally.
  final TextAlign textAlign;

  /// The directionality of the text.
  final TextDirection? textDirection;

  /// Whether the text can be changed.
  final bool readOnly;

  /// Whether this text field should focus itself on mount.
  final bool autofocus;

  /// Whether to hide the text being edited.
  final bool obscureText;

  /// Whether to enable autocorrection.
  final bool? autocorrect;

  /// Whether to show input suggestions.
  final bool enableSuggestions;

  /// The maximum number of lines for the text to span.
  final int? maxLines;

  /// Padding around this field when a surrounding Natively scrollable reveals
  /// it for native keyboard/IME occlusion.
  final EdgeInsets scrollPadding;

  /// Called when the user changes the text.
  final ValueChanged<String>? onChanged;

  /// Called when the user submits editing.
  final VoidCallback? onEditingComplete;

  /// Called when the user indicates that they are done editing the text.
  final ValueChanged<String>? onSubmitted;

  /// Whether the text field is enabled.
  final bool? enabled;

  /// Whether to select all text when focused.
  final bool? selectAllOnFocus;

  /// Called for each distinct tap on the text field.
  final GestureTapCallback? onTap;

  /// Whether this text field can request focus.
  final bool canRequestFocus;

  @override
  NativeViewType get viewType {
    if (maxLines != 1 && decoration?.hintText != null) {
      throw UnsupportedError(
        'InputDecoration.hintText is admitted only for single-line TextField; '
        'UITextView has no genuine native placeholder property.',
      );
    }
    if (maxLines != 1 && maxLines != null) {
      throw UnsupportedError(
        'Phase 13 TextField.maxLines supports only 1 (single-line) or null '
        '(unbounded multiline). Fixed multiline line limits are deferred.',
      );
    }
    return maxLines == 1
        ? const NativeViewType('UITextField')
        : const NativeViewType('NativelyTextView');
  }

  @override
  Map<String, Function> get callbacks => const {};

  @override
  Map<String, NativeValue> get properties =>
      _computePropertiesForScaleAndDirection(
        1.0,
        TextDirection.ltr,
        controller?.text ?? '',
        controller?.selection ?? const TextSelection.collapsed(offset: -1),
        controller?.value.composing ?? TextRange.empty,
        false,
      );

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) {
    final scale = context == null
        ? 1.0
        : MediaQuery.maybeTextScaleFactorOf(context) ?? 1.0;
    final effectiveDirection =
        textDirection ??
        (context != null ? Directionality.maybeOf(context) : null) ??
        TextDirection.ltr;

    String currentText = controller?.text ?? '';
    TextSelection currentSelection =
        controller?.selection ?? const TextSelection.collapsed(offset: -1);
    TextRange currentComposing = controller?.value.composing ?? TextRange.empty;
    bool isFocused = focusNode?.hasFocus ?? false;

    if (context is TextFieldElement) {
      final effectiveCtrl = context.effectiveController;
      currentText = effectiveCtrl.text;
      currentSelection = effectiveCtrl.selection;
      currentComposing = effectiveCtrl.value.composing;
      isFocused = context.isFocused;
    }

    return _computePropertiesForScaleAndDirection(
      scale,
      effectiveDirection,
      currentText,
      currentSelection,
      currentComposing,
      isFocused,
    );
  }

  Map<String, NativeValue> _computePropertiesForScaleAndDirection(
    double textScaleFactor,
    TextDirection effectiveDirection,
    String text,
    TextSelection selection,
    TextRange composing,
    bool isFocused,
  ) {
    final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
    final map = <String, NativeValue>{
      'text': NativeStringValue(text),
      'isFocused': NativeBoolValue(isFocused),
      'readOnly': NativeBoolValue(readOnly),
      'autocorrect': NativeBoolValue(autocorrect ?? true),
      'enableSuggestions': NativeBoolValue(enableSuggestions),
      'keyboardType': NativeIntValue(
        keyboardType?.indexCode ??
            (maxLines == 1
                ? TextInputType.text.indexCode
                : TextInputType.multiline.indexCode),
      ),
      'numberSigned': NativeBoolValue(keyboardType?.signed ?? false),
      'numberDecimal': NativeBoolValue(keyboardType?.decimal ?? false),
      'textInputAction': NativeIntValue(
        textInputAction?.indexCode ??
            (maxLines == 1
                ? TextInputAction.done.indexCode
                : TextInputAction.newline.indexCode),
      ),
      'textCapitalization': NativeIntValue(textCapitalization.indexCode),
      'enabled': NativeBoolValue(enabled ?? true),
      'selectAllOnFocus': NativeBoolValue(selectAllOnFocus ?? false),
      'fontSize': NativeDoubleValue(metrics.fontSize * textScaleFactor),
      'fontWeight': NativeIntValue(metrics.fontWeight.value),
      'fontStyle': NativeIntValue(metrics.fontStyle.index),
      'textAlign': NativeIntValue(
        _resolveTextAlign(textAlign, effectiveDirection),
      ),
      'textDirection': NativeIntValue(
        effectiveDirection == TextDirection.rtl ? 0 : 1,
      ),
      'selectionBase': NativeIntValue(selection.baseOffset),
      'selectionExtent': NativeIntValue(selection.extentOffset),
      'composingStart': NativeIntValue(composing.start),
      'composingEnd': NativeIntValue(composing.end),
    };

    // These properties belong only to the genuine single-line UITextField
    // contract. A multiline TextField is backed by UITextView on iOS, which
    // has neither an admitted native placeholder property nor secure-entry
    // support. Do not emit unsupported no-op values for NativelyTextView.
    if (maxLines == 1) {
      map['placeholder'] = NativeStringValue(decoration?.hintText ?? '');
      map['obscureText'] = NativeBoolValue(obscureText);
    }

    if (metrics.fontFamily != null) {
      map['fontFamily'] = NativeStringValue(metrics.fontFamily!);
    }
    final color = style?.color;
    if (color != null) {
      map['textColor'] = NativeColorValue(color.value);
    }
    return map;
  }

  static int _resolveTextAlign(TextAlign align, TextDirection direction) {
    switch (align) {
      case TextAlign.left:
        return 0;
      case TextAlign.right:
        return 1;
      case TextAlign.center:
        return 2;
      case TextAlign.start:
        return direction == TextDirection.rtl ? 1 : 0;
      case TextAlign.end:
        return direction == TextDirection.rtl ? 0 : 1;
    }
  }

  @override
  NativeControlElement createElement() => TextFieldElement(this);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) {
    final service = root.measurementService;
    if (service == null) {
      return NativeLeafLayoutNode(() => root.markNativeGeometryChanged());
    }

    final sampleContent = (controller?.text.isNotEmpty == true)
        ? controller!.text
        : (decoration?.hintText?.isNotEmpty == true
              ? decoration!.hintText!
              : ' ');
    final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();

    return IntrinsicLeafLayoutNode(
      content: sampleContent,
      measurementService: service,
      fontSize: metrics.fontSize,
      fontWeight: metrics.fontWeight,
      fontStyle: metrics.fontStyle,
      fontFamily: metrics.fontFamily,
      textScaleFactor: root.textScaleFactor,
      onLayout: () => root.markNativeGeometryChanged(),
    );
  }

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    if (node is IntrinsicLeafLayoutNode) {
      final service = root.measurementService;
      if (service != null && !identical(node.measurementService, service)) {
        node.measurementService = service;
      }
      final sampleContent = (controller?.text.isNotEmpty == true)
          ? controller!.text
          : (decoration?.hintText?.isNotEmpty == true
                ? decoration!.hintText!
                : ' ');
      final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();

      if (node.content != sampleContent ||
          node.textMetricsIdentity != metrics) {
        node.content = sampleContent;
        node.textMetricsIdentity = metrics;
      }
    }
  }
}

/// Element managing the lifecycle and two-way native synchronization of a [TextField].
class TextFieldElement extends NativeControlElement implements FocusClient {
  TextFieldElement(TextField super.widget);

  TextField get textField => widget as TextField;

  TextEditingController? _internalController;
  FocusNode? _internalFocusNode;

  TextEditingController get effectiveController =>
      textField.controller ?? (_internalController ??= TextEditingController());

  FocusNode get effectiveFocusNode =>
      textField.focusNode ?? (_internalFocusNode ??= FocusNode());

  bool _isHandlingHostEdit = false;
  TextEditingValue? _lastCommandedEditingValue;
  bool _localFocused = false;
  bool _ensureVisibleScheduled = false;
  EdgeInsets _viewInsets = EdgeInsets.zero;

  /// Whether the control is currently focused.
  bool get isFocused => _localFocused;

  /// Native selection/composing changes are authoritative until Dart
  /// deliberately changes the controller again. Keep only the last
  /// Dart-commanded ranges in the declarative command projection; accepted
  /// native ranges must not become delayed commands during an unrelated
  /// rebuild. Text still follows the controller so native typing adopted by
  /// Dart cannot be replaced by stale pre-edit content.
  @override
  Map<String, NativeValue> get properties {
    final properties = Map<String, NativeValue>.of(
      textField.computeProperties(this),
    );
    final commanded = _lastCommandedEditingValue ?? effectiveController.value;
    properties['selectionBase'] = NativeIntValue(
      commanded.selection.baseOffset,
    );
    properties['selectionExtent'] = NativeIntValue(
      commanded.selection.extentOffset,
    );
    properties['composingStart'] = NativeIntValue(commanded.composing.start);
    properties['composingEnd'] = NativeIntValue(commanded.composing.end);
    return properties;
  }

  @override
  void performRebuild() {
    // Subscribe to environment changes so an already-focused editor is
    // revealed again when the software keyboard changes viewInsets. Do not
    // restart the reveal for unrelated parent rebuilds while focus/insets are
    // unchanged.
    final previousViewInsets = _viewInsets;
    _viewInsets = MediaQuery.maybeOf(this)?.viewInsets ?? EdgeInsets.zero;
    super.performRebuild();
    if (_localFocused && _viewInsets != previousViewInsets) {
      _scheduleEnsureVisible();
    }
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    _lastCommandedEditingValue = effectiveController.value;
    super.mount(parent, newSlot);
    effectiveController.addListener(_handleControllerChange);
    effectiveFocusNode.addListener(_handleFocusNodeChange);
    effectiveFocusNode.attachClient(this);

    if (textField.autofocus &&
        textField.canRequestFocus &&
        effectiveFocusNode.canRequestFocus) {
      requestNativeFocus();
    }
  }

  @override
  void update(NativeControl newWidget) {
    final oldTextField = textField;
    final oldController = effectiveController;
    final oldFocusNode = effectiveFocusNode;
    final wasFocused = _localFocused;
    super.update(newWidget);
    final newTextField = newWidget as TextField;

    if (!identical(oldTextField.controller, newTextField.controller)) {
      oldController.removeListener(_handleControllerChange);
      if (oldTextField.controller == null &&
          identical(_internalController, oldController)) {
        _internalController = null;
        oldController.dispose();
      }
      effectiveController.addListener(_handleControllerChange);
      _lastCommandedEditingValue = effectiveController.value;
      root.markPropertyChanged(nativeId);
    }

    if (!identical(oldTextField.focusNode, newTextField.focusNode)) {
      oldFocusNode.removeListener(_handleFocusNodeChange);
      oldFocusNode.detachClient(this);
      if (wasFocused) {
        oldFocusNode.setHasFocus(false);
      }
      if (oldTextField.focusNode == null &&
          identical(_internalFocusNode, oldFocusNode)) {
        _internalFocusNode = null;
        oldFocusNode.dispose();
      }

      final newFocusNode = effectiveFocusNode;
      newFocusNode.attachClient(this);
      newFocusNode.addListener(_handleFocusNodeChange);
      if (wasFocused) {
        final canKeepFocus =
            (newTextField.enabled ?? true) &&
            newTextField.canRequestFocus &&
            newFocusNode.canRequestFocus;
        if (canKeepFocus) {
          // The native editor itself was retained and is still focused. Move
          // the logical observation to the replacement FocusNode.
          newFocusNode.setHasFocus(true);
        } else {
          resignNativeFocus();
        }
      }
    }

    final becameUnfocusable =
        (oldTextField.canRequestFocus && !newTextField.canRequestFocus) ||
        ((oldTextField.enabled ?? true) && !(newTextField.enabled ?? true));
    if (becameUnfocusable && _localFocused) {
      resignNativeFocus();
    }
  }

  @override
  void unmount() {
    final controller = effectiveController;
    final focusNode = effectiveFocusNode;
    controller.removeListener(_handleControllerChange);
    focusNode.removeListener(_handleFocusNodeChange);
    if (_localFocused) {
      _localFocused = false;
      focusNode.setHasFocus(false);
    }
    focusNode.detachClient(this);
    _internalController?.dispose();
    _internalFocusNode?.dispose();
    super.unmount();
  }

  void _handleControllerChange() {
    if (_isHandlingHostEdit) return;
    _lastCommandedEditingValue = effectiveController.value;
    root.markPropertyChanged(nativeId);
    if (layoutNode is IntrinsicLeafLayoutNode) {
      (layoutNode as IntrinsicLeafLayoutNode).content =
          effectiveController.text;
    }
  }

  void _handleFocusNodeChange() {
    if (_localFocused != effectiveFocusNode.hasFocus) {
      _localFocused = effectiveFocusNode.hasFocus;
      root.markPropertyChanged(nativeId);
      if (_localFocused) {
        _scheduleEnsureVisible();
      }
    }
  }

  void _scheduleEnsureVisible() {
    if (!_localFocused || _ensureVisibleScheduled || !mounted) return;
    _ensureVisibleScheduled = true;
    scheduleMicrotask(() {
      _ensureVisibleScheduled = false;
      if (!mounted || !_localFocused) return;
      _ensureVisibleInScrollable();
    });
  }

  void _ensureVisibleInScrollable() {
    if (!_localFocused || !layoutNode.hasSize || layoutNode.needsLayout) return;

    // Prefer the nearest vertical scrollable because bottom IME occlusion is
    // the common cross-platform case. Keep the nearest non-vertical host as a
    // fallback for left/right viewInsets and horizontal-only layouts.
    ScrollVisibilityHost? fallback;
    Element? ancestor = parent;
    while (ancestor != null) {
      if (ancestor is ScrollVisibilityHost) {
        final host = ancestor as ScrollVisibilityHost;
        fallback ??= host;
        if (host.visibilityAxis == Axis.vertical) {
          host.ensureDescendantVisible(
            layoutNode,
            viewInsets: _viewInsets,
            scrollPadding: textField.scrollPadding,
          );
          return;
        }
      }
      ancestor = ancestor.parent;
    }

    fallback?.ensureDescendantVisible(
      layoutNode,
      viewInsets: _viewInsets,
      scrollPadding: textField.scrollPadding,
    );
  }

  @override
  void requestNativeFocus() {
    if (!(textField.enabled ?? true) ||
        !textField.canRequestFocus ||
        !effectiveFocusNode.canRequestFocus) {
      return;
    }
    if (_localFocused) return;
    _localFocused = true;
    effectiveFocusNode.setHasFocus(true);
    root.markPropertyChanged(nativeId);
    _scheduleEnsureVisible();
  }

  @override
  void resignNativeFocus() {
    if (!_localFocused) return;
    _localFocused = false;
    effectiveFocusNode.setHasFocus(false);
    root.markPropertyChanged(nativeId);
  }

  @override
  Map<String, Function> get callbacks {
    return <String, Function>{
      'edit': _handleHostEdit,
      'submit': _handleHostSubmit,
      'focusChange': _handleHostFocusChange,
      if (textField.onTap != null) 'onTap': textField.onTap!,
    };
  }

  void _handleHostEdit([Object? payload]) {
    if (payload is! Uint8List) {
      throw const FormatException('edit payload must be binary bytes');
    }
    final editPayload = _TextEditingPayload.decode(payload);

    _isHandlingHostEdit = true;
    try {
      final newValue = TextEditingValue(
        text: editPayload.text,
        selection: TextSelection(
          baseOffset: editPayload.selectionBase,
          extentOffset: editPayload.selectionExtent,
        ),
        composing: TextRange(
          start: editPayload.composingStart,
          end: editPayload.composingEnd,
        ),
      );

      final oldText = effectiveController.text;
      effectiveController.value = newValue;

      if (oldText != editPayload.text) {
        textField.onChanged?.call(editPayload.text);
      }
      final controllerValue = effectiveController.value;
      if (layoutNode is IntrinsicLeafLayoutNode) {
        (layoutNode as IntrinsicLeafLayoutNode).content = controllerValue.text;
      }

      // The native editor already owns [newValue]. The controller adopts it,
      // but the declarative command projection deliberately stays at the last
      // explicit Dart value. Otherwise an unrelated frame can turn an
      // intermediate handle-drag callback into a delayed selection command and
      // pull UIKit's live selection backwards. A different controller value is
      // application-authored and remains a genuine Dart -> native command.
      if (controllerValue != newValue) {
        _lastCommandedEditingValue = controllerValue;
        root.markPropertyChanged(nativeId);
      }
    } finally {
      _isHandlingHostEdit = false;
    }
  }

  void _handleHostSubmit([Object? payload]) {
    if (payload is! Uint8List) {
      throw const FormatException('submit payload must be binary bytes');
    }
    final text = _TextSubmitPayload.decode(payload).text;

    final action =
        textField.textInputAction ??
        (textField.maxLines == 1
            ? TextInputAction.done
            : TextInputAction.newline);

    // A native multiline newline is an edit, not a submit. Both native hosts
    // are configured not to emit this event, but keep the Dart boundary
    // defensive so a malformed host event cannot finalize editing.
    if (action == TextInputAction.newline && textField.maxLines != 1) {
      return;
    }

    if (textField.onEditingComplete case final onEditingComplete?) {
      onEditingComplete();
    } else {
      // Match Flutter's default completion contract where it maps to the
      // native-first architecture: commit composition before changing focus.
      effectiveController.clearComposing();
      if (_defaultSubmitShouldUnfocus(action)) {
        effectiveFocusNode.unfocus();
      }
      // Flutter moves next/previous through its FocusTraversal tree. Natively
      // deliberately does not invent a traversal system in Phase 13, so those
      // actions retain native focus and callers can move focus from onSubmitted.
    }

    textField.onSubmitted?.call(text);
  }

  static bool _defaultSubmitShouldUnfocus(TextInputAction action) {
    switch (action) {
      case TextInputAction.done:
      case TextInputAction.go:
      case TextInputAction.search:
      case TextInputAction.send:
      case TextInputAction.newline:
        return true;
      case TextInputAction.none:
      case TextInputAction.unspecified:
      case TextInputAction.next:
      case TextInputAction.previous:
      case TextInputAction.continueAction:
      case TextInputAction.join:
      case TextInputAction.route:
      case TextInputAction.emergencyCall:
        return false;
    }
  }

  void _handleHostFocusChange([Object? payload]) {
    if (payload is! Uint8List || payload.length != 1) {
      throw const FormatException(
        'focusChange payload must contain exactly one byte',
      );
    }
    final value = payload[0];
    if (value != 0 && value != 1) {
      throw const FormatException('focusChange payload must be 0 or 1');
    }
    final hasFocus = value == 1;

    _localFocused = hasFocus;
    effectiveFocusNode.setHasFocus(hasFocus);
    root.markPropertyChanged(nativeId);
    if (hasFocus) {
      _scheduleEnsureVisible();
    }
  }
}
