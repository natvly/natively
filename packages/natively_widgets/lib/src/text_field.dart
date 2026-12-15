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

import 'autofill.dart';
import 'borders.dart';
import 'button_style.dart';
import 'color_resolution.dart';
import 'constrained_box.dart';
import 'directionality.dart';
import 'editor_payload.dart';
import 'flex.dart';
import 'focus_node.dart';
import 'indexed_stack.dart';
import 'input_decoration.dart';
import 'layout_element.dart';
import 'media_query.dart';
import 'native_control.dart';
import 'navigation/activity.dart';
import 'primary_scroll.dart';
import 'scroll_visibility.dart';
import 'text_editing_controller.dart';
import 'text_input_configuration.dart';
import 'text_input_formatter.dart';
import 'text_style.dart';

part 'text_field_decoration.dart';

/// A Material Design text field backed by genuine platform native controls:
/// - iOS: `UITextField` (or `UITextView` when multiline).
/// - Android: `EditText`.
class TextField extends StatefulWidget {
  /// Creates a native text field.
  const TextField({
    super.key,
    this.controller,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.tapTargetSize,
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
    this.minLines,
    this.inputFormatters,
    this.maxLength,
    this.maxLengthEnforcement,
    this.scrollPadding = const EdgeInsets.all(20.0),
    this.onChanged,
    this.onEditingComplete,
    this.onSubmitted,
    this.enabled,
    this.selectAllOnFocus,
    this.onTap,
    this.canRequestFocus = true,
    this.autofillHints,
  }) : assert(maxLines == null || maxLines > 0),
       assert(minLines == null || minLines > 0),
       assert(
         maxLength == null ||
             maxLength == TextField.noMaxLength ||
             maxLength > 0,
       ),
       assert(maxLines == null || minLines == null || maxLines >= minLines),
       assert(
         !obscureText || maxLines == 1,
         'Obscured fields cannot be multiline.',
       );

  /// Disables length enforcement. Flutter's count-only counter is not displayed.
  static const int noMaxLength = -1;

  /// Controls the text being edited.
  final TextEditingController? controller;

  /// Defines the keyboard focus for this widget.
  final FocusNode? focusNode;

  /// The decoration to show around the text field.
  final InputDecoration? decoration;

  /// Natively extension: separates native fitted decoration from touch height.
  /// Null preserves existing sizing; padded requests a parent-constrained 48-unit
  /// touch floor and shrinkWrap adds none. Native editing owns the whole frame.
  final MaterialTapTargetSize? tapTargetSize;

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

  /// Minimum visible lines. A distinct maximum permits content-driven growth.
  final int? minLines;

  /// Ordered transformations of user edits; controller assignments bypass these.
  final List<TextInputFormatter>? inputFormatters;

  /// Maximum Unicode grapheme clusters, enforced after [inputFormatters].
  /// Null and [TextField.noMaxLength] disable limiting. Counter UI is not admitted.
  final int? maxLength;

  /// Composition policy for [maxLength]; null uses the native platform default.
  final MaxLengthEnforcement? maxLengthEnforcement;

  bool get _growsWithContent =>
      maxLines == null || (minLines != null && minLines != maxLines);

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

  /// Semantic hints supplied to the native platform autofill service.
  ///
  /// Null disables autofill. An empty iterable enables platform inference.
  final Iterable<String>? autofillHints;

  NativeViewType get viewType {
    return maxLines == 1
        ? const NativeViewType('UITextField')
        : const NativeViewType('NativelyTextView');
  }

  Map<String, Function> get callbacks => const {};

  Map<String, NativeValue> get properties =>
      _computePropertiesForScaleAndDirection(
        1.0,
        TextDirection.ltr,
        controller?.text ?? '',
        controller?.selection ?? const TextSelection.collapsed(offset: -1),
        controller?.value.composing ?? TextRange.empty,
        false,
      );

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

    if (context is _TextFieldElement) {
      final effectiveCtrl = context.effectiveController;
      currentText = effectiveCtrl.text;
      currentSelection = effectiveCtrl.selection;
      currentComposing = effectiveCtrl.value.composing;
      isFocused = context.isFocused;
    }

    final map = _computePropertiesForScaleAndDirection(
      scale,
      effectiveDirection,
      currentText,
      currentSelection,
      currentComposing,
      isFocused,
      context: context,
    );
    final inputDecoration = decoration;
    if (inputDecoration != null &&
        inputDecoration.suffixIcon == null &&
        context is _TextFieldElement &&
        context.root.measurementContext?.platform == 2 &&
        _specifiedInputBorder(
              inputDecoration,
              enabled: enabled ?? true,
              focused: isFocused,
            ) ==
            null) {
      // Absence preserves Android's genuine stateful editor background. A
      // supplied border, including black or none, remains an explicit command.
      map.remove('borders');
      map.remove('borderRadius');
      map.remove('borderRadiusCorners');
    }
    if (autofillHints != null && context is _TextFieldElement) {
      final group = context.autofillGroup;
      if (group != null) {
        map['autofillGroupId'] = NativeStringValue(group.autofillGroupId);
      }
    }
    return map;
  }

  Map<String, NativeValue> _computePropertiesForScaleAndDirection(
    double textScaleFactor,
    TextDirection effectiveDirection,
    String text,
    TextSelection selection,
    TextRange composing,
    bool isFocused, {
    BuildContext? context,
  }) {
    _validateDecorationCapabilities();
    final metrics = _effectiveTextMetrics(style);
    final effectiveEnabled = enabled ?? true;
    final hints = autofillHints?.toList(growable: false);
    if (hints != null) {
      final unsupported = hints.where(
        (hint) => !AutofillHints.supported.contains(hint),
      );
      if (unsupported.isNotEmpty) {
        throw UnsupportedError(
          'Unsupported autofill hint(s): ${unsupported.join(', ')}. '
          'Use constants admitted by AutofillHints.',
        );
      }
    }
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
      'enabled': NativeBoolValue(effectiveEnabled),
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
      'autofillEnabled': NativeBoolValue(hints != null),
      if (hints != null) 'autofillHints': NativeStringValue(jsonEncode(hints)),
    };

    if (maxLines == 1) {
      map['obscureText'] = NativeBoolValue(obscureText);
    }
    // Both editors own their native placeholder presentation independently
    // of editable text; secure entry remains single-line only.
    {
      map['placeholder'] = NativeStringValue(decoration?.hintText ?? '');
      final hintStyle = decoration?.hintStyle;
      if (hintStyle != null) {
        final hintMetrics = _effectiveTextMetrics(hintStyle, fallback: metrics);
        map['placeholderFontSize'] = NativeDoubleValue(
          hintMetrics.fontSize * textScaleFactor,
        );
        map['placeholderFontWeight'] = NativeIntValue(
          hintMetrics.fontWeight.value,
        );
        map['placeholderFontStyle'] = NativeIntValue(
          hintMetrics.fontStyle.index,
        );
        if (hintMetrics.fontFamily != null) {
          map['placeholderFontFamily'] = NativeStringValue(
            hintMetrics.fontFamily!,
          );
        }
      }
      final hintColor = decoration?.hintStyle?.color;
      if (hintColor != null) {
        map['placeholderColor'] = NativeValue.fromColor(hintColor);
      }
    }

    if (metrics.fontFamily != null) {
      map['fontFamily'] = NativeStringValue(metrics.fontFamily!);
    }
    final color = style?.color;
    if (color != null) {
      map['textColor'] = NativeValue.fromColor(color);
    }

    final inputDecoration = decoration;
    if (inputDecoration == null) {
      map['contentPaddingLeft'] = const NativeDoubleValue(0.0);
      map['contentPaddingTop'] = const NativeDoubleValue(0.0);
      map['contentPaddingRight'] = const NativeDoubleValue(0.0);
      map['contentPaddingBottom'] = const NativeDoubleValue(0.0);
      _encodeInputBorder(map, InputBorder.none);
    } else {
      if (inputDecoration.filled ?? false) {
        final fillColor = inputDecoration.fillColor;
        if (fillColor == null) {
          throw UnsupportedError(
            'InputDecoration.filled requires an explicit fillColor because '
            'Natively does not admit Material theme-derived fill colors.',
          );
        }
        map['backgroundColor'] = NativeValue.fromColor(fillColor);
      }
      final padding = _effectiveContentPadding(
        effectiveDirection,
        enabled: effectiveEnabled,
        focused: isFocused,
      );
      map['contentPaddingLeft'] = NativeDoubleValue(padding.left);
      map['contentPaddingTop'] = NativeDoubleValue(padding.top);
      map['contentPaddingRight'] = NativeDoubleValue(padding.right);
      map['contentPaddingBottom'] = NativeDoubleValue(padding.bottom);
      _encodeInputBorder(
        map,
        _resolveInputBorder(
          inputDecoration,
          enabled: effectiveEnabled,
          focused: isFocused,
        ),
        context: context,
      );
    }
    return map;
  }

  void _validateDecorationCapabilities() {
    final decoration = this.decoration;
    if (decoration == null) return;

    final unsupported = <String>[
      if (decoration.prefixIcon != null) 'prefixIcon',
      if (decoration.prefix != null) 'prefix',
      if (decoration.suffix != null) 'suffix',
    ];
    if (unsupported.isEmpty) return;

    throw UnsupportedError(
      'InputDecoration.${unsupported.join(', InputDecoration.')} '
      '${unsupported.length == 1 ? 'is' : 'are'} not admitted by the '
      'native-backed TextField. Natively does not wrap the platform editor '
      'in a generic decoration container, and these widget slots do not have '
      'a complete symmetric native accessory mapping on UITextField, '
      'UITextView, and Android EditText.',
    );
  }

  EdgeInsets _effectiveContentPadding(
    TextDirection direction, {
    required bool enabled,
    required bool focused,
  }) {
    final inputDecoration = decoration;

    if (inputDecoration == null) return EdgeInsets.zero;

    final explicit = inputDecoration.contentPadding?.resolve(direction);
    if (explicit != null) {
      if (!explicit.isNonNegative) {
        throw ArgumentError.value(
          inputDecoration.contentPadding,
          'decoration.contentPadding',
          'must be non-negative',
        );
      }

      return explicit;
    }

    if (inputDecoration.isCollapsed ?? false) {
      return EdgeInsets.zero;
    }

    final border = _resolveInputBorder(
      inputDecoration,
      enabled: enabled,
      focused: focused,
    );
    if (border.isOutline) {
      // Flutter's Material 3 outline default starts from asymmetric decorator
      // padding, then lays the editable line out in a 56px container. The
      // observable editable rect is 16px from every edge. A native editor has
      // no floating-label decorator to perform that second layout step, so
      // publish the final observable inset directly instead of handing UIKit
      // or Android the intermediate 20px/12px values that shift text down.
      return const EdgeInsets.all(16.0);
    }
    if (inputDecoration.filled ?? false) {
      return const EdgeInsets.fromLTRB(12.0, 8.0, 12.0, 8.0);
    }
    return const EdgeInsets.symmetric(vertical: 8.0);
  }

  double _minimumFieldHeight({required bool enabled, required bool focused}) {
    final inputDecoration = decoration;
    if (tapTargetSize != null ||
        inputDecoration == null ||
        (inputDecoration.isCollapsed ?? false)) {
      return 0.0;
    }
    final border = _resolveInputBorder(
      inputDecoration,
      enabled: enabled,
      focused: focused,
    );
    return inputDecoration.contentPadding == null && border.isOutline
        ? 56.0
        : 48.0;
  }

  void _configureIntrinsicLayoutNode(
    IntrinsicLeafLayoutNode node,
    NativeControlRootElement root, {
    required TextDirection direction,
    required bool focused,
    String? currentText,
  }) {
    final service = root.measurementService;
    if (service != null && !identical(node.measurementService, service)) {
      node.measurementService = service;
    }
    final metrics = _effectiveTextMetrics(style);
    final singleLine = maxLines == 1;
    final hint = decoration?.hintText;
    final fixedLineSample = !_growsWithContent && maxLines! > 1
        ? List<String>.filled(maxLines!, ' ').join('\n')
        : null;
    final minimumLineSample = _growsWithContent && minLines != null
        ? List<String>.filled(minLines!, ' ').join('\n')
        : null;

    final resolvedPadding = _effectiveContentPadding(
      direction,
      enabled: enabled ?? true,
      focused: focused,
    );
    final fieldMinimumHeight = _minimumFieldHeight(
      enabled: enabled ?? true,
      focused: focused,
    );
    node
      ..content = singleLine
          ? ' '
          : fixedLineSample ?? (currentText ?? controller?.text ?? ' ')
      ..textMetricsIdentity = metrics
      ..softWrap = !singleLine
      ..maxLines = maxLines
      ..contentPadding = resolvedPadding
      ..minimumHeight = fieldMinimumHeight
      ..interactionMinimum = tapTargetSize == MaterialTapTargetSize.padded
          ? const Size(48, 48)
          : null
      // A fixed viewport depends on configured line metrics, not live text.
      // Native overflow scrolling must not invalidate outer geometry.
      ..secondaryContent = singleLine && hint?.isNotEmpty == true
          ? hint
          : minimumLineSample
      ..secondaryTextMetricsIdentity = singleLine && hint?.isNotEmpty == true
          ? _effectiveTextMetrics(decoration?.hintStyle, fallback: metrics)
          : minimumLineSample != null
          ? metrics
          : null;
  }

  static TextMetricsIdentity _effectiveTextMetrics(
    TextStyle? style, {
    TextMetricsIdentity? fallback,
  }) => TextMetricsIdentity(
    fontFamily: style?.fontFamily ?? fallback?.fontFamily,
    fontSize: style?.fontSize ?? fallback?.fontSize ?? 16.0,
    fontWeight: style?.fontWeight ?? fallback?.fontWeight ?? FontWeight.normal,
    fontStyle: style?.fontStyle ?? fallback?.fontStyle ?? FontStyle.normal,
  );

  static InputBorder _resolveInputBorder(
    InputDecoration decoration, {
    required bool enabled,
    required bool focused,
  }) {
    return _specifiedInputBorder(
          decoration,
          enabled: enabled,
          focused: focused,
        ) ??
        const UnderlineInputBorder();
  }

  static InputBorder? _specifiedInputBorder(
    InputDecoration decoration, {
    required bool enabled,
    required bool focused,
  }) {
    final stateBorder = !enabled
        ? decoration.disabledBorder
        : focused
        ? decoration.focusedBorder
        : decoration.enabledBorder;
    return stateBorder ?? decoration.border;
  }

  static void _encodeInputBorder(
    Map<String, NativeValue> map,
    InputBorder border, {
    BuildContext? context,
  }) {
    if (identical(border, InputBorder.none)) {
      map['borderWidth'] = const NativeDoubleValue(0.0);
      map['borderStyle'] = NativeIntValue(BorderStyle.none.index);
      return;
    }

    final side = border.borderSide;
    if (border is OutlineInputBorder) {
      final radius = border.borderRadius;
      if (radius.topLeft.x != radius.topLeft.y ||
          radius.topRight.x != radius.topRight.y ||
          radius.bottomRight.x != radius.bottomRight.y ||
          radius.bottomLeft.x != radius.bottomLeft.y) {
        throw ArgumentError.value(
          radius,
          'OutlineInputBorder.borderRadius',
          'corner radii must be circular',
        );
      }
      map['borderWidth'] = NativeDoubleValue(side.width);
      map['borderColor'] = NativeValue.fromColor(
        projectColorForHost(side.color, context),
      );
      map['borderStyle'] = NativeIntValue(side.style.index);
      _encodeBorderRadius(map, radius);
      return;
    }

    final underline = border as UnderlineInputBorder;
    const none = BorderSide.none;
    final sides = [none, none, side, none];
    final colors = [
      for (final side in sides) projectColorForHost(side.color, context),
    ];
    map['borders'] = NativeStringValue(
      colors.every((color) => color.isLegacyColor)
          ? List.generate(
              sides.length,
              (i) =>
                  '${sides[i].width},${colors[i].toARGB32()},${sides[i].style.index}',
            ).join(';')
          : jsonEncode([
              1,
              [
                for (var i = 0; i < sides.length; i++)
                  [
                    sides[i].width,
                    colors[i].toColorRecord(),
                    sides[i].style.index,
                  ],
              ],
            ]),
    );
    _encodeBorderRadius(map, underline.borderRadius);
  }

  static void _encodeBorderRadius(
    Map<String, NativeValue> map,
    BorderRadius radius,
  ) {
    if (radius.isCircular) {
      map['borderRadius'] = NativeDoubleValue(radius.topLeft.x);
    } else {
      map['borderRadiusCorners'] = NativeStringValue(
        '${radius.topLeft.x},${radius.topLeft.y},'
        '${radius.topRight.x},${radius.topRight.y},'
        '${radius.bottomRight.x},${radius.bottomRight.y},'
        '${radius.bottomLeft.x},${radius.bottomLeft.y}',
      );
    }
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

  LayoutNode createLayoutNode(NativeControlRootElement root) {
    _validateDecorationCapabilities();
    final service = root.measurementService;
    if (service == null) {
      if (tapTargetSize != null) {
        throw UnsupportedError(
          'TextField.tapTargetSize requires native intrinsic measurement.',
        );
      }
      return _TextEditorFallbackLayoutNode(
        preferredHeight: _minimumFieldHeight(
          enabled: enabled ?? true,
          focused: focusNode?.hasFocus ?? false,
        ),
        onLayout: root.markNativeGeometryChanged,
      );
    }

    final metrics = style?.metricsIdentity ?? const TextMetricsIdentity();
    final node = IntrinsicLeafLayoutNode(
      content: maxLines == 1 ? ' ' : (controller?.text ?? ' '),
      measurementService: service,
      fontSize: metrics.fontSize,
      fontWeight: metrics.fontWeight,
      fontStyle: metrics.fontStyle,
      fontFamily: metrics.fontFamily,
      textScaleFactor: root.textScaleFactor,
      onLayout: () => root.markNativeGeometryChanged(),
    );
    _configureIntrinsicLayoutNode(
      node,
      root,
      direction: textDirection ?? TextDirection.ltr,
      focused: focusNode?.hasFocus ?? false,
    );
    return node;
  }

  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    _validateDecorationCapabilities();
    if (node is IntrinsicLeafLayoutNode) {
      _configureIntrinsicLayoutNode(
        node,
        root,
        direction: textDirection ?? TextDirection.ltr,
        focused: focusNode?.hasFocus ?? false,
      );
    } else if (node is _TextEditorFallbackLayoutNode) {
      if (tapTargetSize != null) {
        throw UnsupportedError(
          'TextField.tapTargetSize requires native intrinsic measurement.',
        );
      }

      node.preferredHeight = _minimumFieldHeight(
        enabled: enabled ?? true,
        focused: focusNode?.hasFocus ?? false,
      );
    }
  }

  @override
  State<TextField> createState() => _TextFieldState();
}

class _TextFieldState extends State<TextField> {
  TextEditingController? _internalController;
  FocusNode? _internalFocusNode;
  NativeViewType? _editorType;

  TextEditingController get _effectiveController =>
      widget.controller ?? (_internalController ??= TextEditingController());

  FocusNode get _effectiveFocusNode =>
      widget.focusNode ?? (_internalFocusNode ??= FocusNode());

  @override
  void didUpdateWidget(TextField oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (!identical(oldWidget.controller, widget.controller)) {
      if (oldWidget.controller == null && _internalController != null) {
        final oldController = _internalController!;
        _internalController = null;
        oldController.dispose();
      }
    }

    if (!identical(oldWidget.focusNode, widget.focusNode)) {
      if (oldWidget.focusNode == null && _internalFocusNode != null) {
        final oldInternal = _internalFocusNode!;
        _internalFocusNode = null;
        oldInternal.dispose();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    widget._validateDecorationCapabilities();
    final type = widget.viewType;
    final restoreFocus =
        _editorType != null &&
        _editorType != type &&
        _effectiveFocusNode.hasFocus;
    _editorType = type;
    return _TextFieldDecoration(
      textField: widget,

      child: _TextFieldRow(
        textDirection:
            widget.textDirection ??
            Directionality.maybeOf(context) ??
            TextDirection.ltr,
        crossAxisAlignment: CrossAxisAlignment.end,

        children: [
          Expanded(
            child: _NativeTextEditor(
              key: ValueKey<NativeViewType>(type),
              textField: widget,
              controller: _effectiveController,
              focusNode: _effectiveFocusNode,
              restoreFocusOnMount: restoreFocus,
            ),
          ),

          if (widget.decoration?.suffixIcon case final suffix?)
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),

              child: suffix,
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _internalController?.dispose();
    _internalFocusNode?.dispose();
    super.dispose();
  }
}

class _NativeTextEditor extends NativeControl {
  const _NativeTextEditor({
    super.key,
    required this.textField,
    required this.controller,
    required this.focusNode,
    this.restoreFocusOnMount = false,
  });

  final TextField textField;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool restoreFocusOnMount;

  @override
  NativeViewType get viewType => textField.viewType;

  @override
  Map<String, NativeValue> get properties => textField.properties;

  @override
  Map<String, NativeValue> computeProperties(BuildContext? context) =>
      textField.computeProperties(context);

  @override
  LayoutNode createLayoutNode(NativeControlRootElement root) =>
      textField.createLayoutNode(root);

  @override
  void updateLayoutNode(LayoutNode node, NativeControlRootElement root) {
    textField.updateLayoutNode(node, root);
  }

  @override
  void updateLayoutContext(
    BuildContext context,
    LayoutNode node,
    NativeControlRootElement root,
  ) {
    if (node is IntrinsicLeafLayoutNode) {
      node.textScaleFactor =
          MediaQuery.maybeTextScaleFactorOf(context) ?? root.textScaleFactor;
    }
  }

  @override
  NativeControlElement createElement() => _TextFieldElement(this);
}

/// Deterministic native editor geometry for hosts without text measurement.
class _TextEditorFallbackLayoutNode extends LayoutNode {
  _TextEditorFallbackLayoutNode({
    required this._preferredHeight,
    required this.onLayout,
  });

  double _preferredHeight;
  double get preferredHeight => _preferredHeight;
  set preferredHeight(double value) {
    if (_preferredHeight == value) return;
    _preferredHeight = value;
    markNeedsLayout();
  }

  final VoidCallback onLayout;

  @override
  void performLayout() {
    final constraints = this.constraints!;
    final width = constraints.maxWidth.isFinite
        ? constraints.maxWidth
        : constraints.minWidth;
    size = constraints.constrain(Size(width, _preferredHeight));
    onLayout();
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}

/// Element managing the lifecycle and two-way native synchronization of a [TextField].
class _TextFieldElement extends NativeControlElement
    implements FocusClient, AutofillClient, FocusedVisibilityClient {
  _TextFieldElement(_NativeTextEditor super.widget);

  _NativeTextEditor get editor => widget as _NativeTextEditor;

  TextField get textField => editor.textField;

  TextEditingController get effectiveController => editor.controller;

  FocusNode get effectiveFocusNode => editor.focusNode;

  bool _isHandlingHostEdit = false;
  NativeBoolValue _focusIntent = const NativeBoolValue(false);
  bool _ensureVisibleScheduled = false;
  bool _forceReveal = false;
  (LayoutNode, Rect, Size, EdgeInsets)? _lastVisibilityGeometry;
  double _lastMinimumHeightSurplus = 0.0;
  double? _lastLaidOutHeight;
  EdgeInsets _viewInsets = EdgeInsets.zero;
  AutofillGroupState? _autofillGroup;

  AutofillGroupState? get autofillGroup => _autofillGroup;

  @override
  String get autofillId => nativeId.value.toString();

  bool _routeActive = true;
  bool _autofocusAttempted = false;
  bool _editorAutomatic = false;

  bool get _localFocused => _focusIntent.value;

  set _localFocused(bool value) {
    // Preserve request identity even when a later observation returns to the
    // same value. A captured effect must not survive that native interaction.
    _focusIntent = NativeBoolValue(value);
  }

  @override
  bool Function()? captureFocusIntent(NativeValue value) {
    if (value != _focusIntent) return null;

    final intent = _focusIntent;
    final focusNode = effectiveFocusNode;
    return () =>
        mounted &&
        isActive &&
        !root.isTearingDown &&
        !focusNode.isDisposed &&
        identical(effectiveFocusNode, focusNode) &&
        identical(_focusIntent, intent) &&
        (!intent.value || isEligibleForFocusTraversal);
  }

  void _queueFocusIntent() {
    final intent = _focusIntent;
    root.queueMutation(
      SetPropertyMutation(id: nativeId, name: 'isFocused', value: intent),
      isCurrent: captureFocusIntent(intent),
    );
  }

  @override
  bool get autofillEnabled =>
      _routeActive &&
      NavigationActivity.acceptsNativeAction(this) &&
      textField.autofillHints != null;

  /// Whether the control is currently focused.
  bool get isFocused => _localFocused;

  @override
  bool get isEligibleForFocusTraversal =>
      mounted &&
      _routeActive &&
      isIndexedStackBranchVisible(this) &&
      NavigationActivity.acceptsNativeAction(this) &&
      (textField.enabled ?? true) &&
      textField.canRequestFocus &&
      effectiveFocusNode.canRequestFocus;

  /// The desired editing state is independent of the last native observation.
  /// ADR-0022 prevents accepted native ranges from becoming delayed commands.
  @override
  Map<String, NativeValue> get properties {
    final properties = Map<String, NativeValue>.of(
      textField.computeProperties(this),
    );
    properties['isFocused'] = _focusIntent;
    if (textField.decoration?.suffixIcon != null) {
      properties.removeWhere(
        (name, _) => _fieldDecorationProperties.contains(name),
      );
      TextField._encodeInputBorder(properties, InputBorder.none);
    }
    if (!_routeActive) {
      properties['autofillEnabled'] = const NativeBoolValue(false);
    }
    if (_editorAutomatic) {
      properties['contentScrollView'] = const NativeBoolValue(true);
    }
    final node = layoutNode;
    if (node is IntrinsicLeafLayoutNode &&
        node.hasSize &&
        (textField.maxLines != 1 || textField.tapTargetSize != null)) {
      final compact = textField.tapTargetSize != null;
      final halfSurplus = compact
          ? (node.size.height - node.fittedHeight) / 2
          : node.minimumHeightSurplus / 2;
      if (compact) {
        properties['editorVisualHeight'] = NativeDoubleValue(node.fittedHeight);
      }
      for (final name in const ['contentPaddingTop', 'contentPaddingBottom']) {
        final padding = properties[name] as NativeDoubleValue;
        properties[name] = NativeDoubleValue(padding.value + halfSurplus);
      }
    }
    return properties;
  }

  @override
  void performRebuild() {
    // Subscribe to environment changes so an already-focused editor is
    // revealed again when the software keyboard changes viewInsets. Do not
    // restart the reveal for unrelated parent rebuilds while focus/insets are
    // unchanged.
    final wasActive = _routeActive;
    _routeActive = NavigationActivity.of(this);
    if (wasActive != _routeActive) root.markPropertyChanged(nativeId);
    if (!_routeActive && _localFocused) resignNativeFocus();
    final editorAutomatic =
        textField.maxLines == null &&
        textField.decoration?.suffixIcon == null &&
        (dependOnInheritedWidgetOfExactType<NativelyPrimaryScrollScope>()
                ?.editorAutomatic ??
            false);
    if (_editorAutomatic != editorAutomatic) {
      _editorAutomatic = editorAutomatic;
      root.markPropertyChanged(nativeId);
    }
    final previousViewInsets = _viewInsets;
    _viewInsets = MediaQuery.maybeOf(this)?.viewInsets ?? EdgeInsets.zero;
    final nextAutofillGroup = AutofillGroup.maybeOf(this);
    if (!identical(_autofillGroup, nextAutofillGroup)) {
      _autofillGroup?.unregister(autofillId);
      _autofillGroup = nextAutofillGroup;
      if (autofillEnabled) _autofillGroup?.register(this);
    } else if (autofillEnabled) {
      _autofillGroup?.register(this);
    } else {
      _autofillGroup?.unregister(autofillId);
    }
    super.performRebuild();
    _syncLayoutGeometry();
    if (_routeActive && !_autofocusAttempted && textField.autofocus) {
      _autofocusAttempted = true;
      if (isEligibleForFocusTraversal &&
          root.claimFocus(this, autofocus: true)) {
        requestNativeFocus();
      }
    }
    if (_viewInsets != previousViewInsets) scheduleVisibilityCheck();
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    effectiveController.addListener(_handleControllerChange);
    effectiveFocusNode.addListener(_handleFocusNodeChange);
    effectiveFocusNode.attachClient(this);
    if (!textField.autofocus) _autofocusAttempted = true;

    if (editor.restoreFocusOnMount) {
      requestNativeFocus();
    } else if (_routeActive &&
        !_autofocusAttempted &&
        textField.autofocus &&
        textField.canRequestFocus &&
        effectiveFocusNode.canRequestFocus &&
        root.claimFocus(this, autofocus: true)) {
      _autofocusAttempted = true;
      requestNativeFocus();
    }
  }

  @override
  void update(NativeControl newWidget) {
    final oldEditor = editor;
    final oldTextField = oldEditor.textField;
    final oldController = effectiveController;
    final oldFocusNode = effectiveFocusNode;
    final wasFocused = _localFocused;
    super.update(newWidget);
    final newEditor = newWidget as _NativeTextEditor;
    final newTextField = newEditor.textField;

    if (!identical(oldEditor.controller, newEditor.controller)) {
      oldController.removeListener(_handleControllerChange);
      effectiveController.addListener(_handleControllerChange);
      root.markPropertyChanged(nativeId);
    }

    if (!identical(oldEditor.focusNode, newEditor.focusNode)) {
      oldFocusNode.removeListener(_handleFocusNodeChange);
      oldFocusNode.detachClient(this);
      if (wasFocused) {
        oldFocusNode.setHasFocus(false);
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
    _syncLayoutGeometry();
  }

  @override
  void unmount() {
    final controller = effectiveController;
    final focusNode = effectiveFocusNode;
    controller.removeListener(_handleControllerChange);
    focusNode.removeListener(_handleFocusNodeChange);
    if (_localFocused) {
      _localFocused = false;
      if (!focusNode.isDisposed) focusNode.setHasFocus(false);
    }
    root.releaseFocus(this);
    focusNode.detachClient(this);
    _autofillGroup?.unregister(autofillId);
    _autofillGroup = null;
    super.unmount();
  }

  void _handleControllerChange() {
    if (_isHandlingHostEdit) return;
    root.markPropertyChanged(nativeId);
    if (textField._growsWithContent && layoutNode is IntrinsicLeafLayoutNode) {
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
      _syncLayoutGeometry();
    }
  }

  void _syncLayoutGeometry() {
    _markSharedDecorationChanged();
    final node = layoutNode;
    if (node is! IntrinsicLeafLayoutNode) return;
    node.onLayout = () {
      root.markNativeGeometryChanged();
      _markSharedDecorationChanged();
      if (textField.tapTargetSize != null) root.markPropertyChanged(nativeId);
      final previousHeight = _lastLaidOutHeight;
      _lastLaidOutHeight = node.size.height;
      // A growing editor can extend behind an already-open keyboard without
      // a focus or inset change. Reveal only actual growth; capped edits and
      // native internal scrolling must not restart outer scrolling.
      if (previousHeight != null &&
          node.size.height > previousHeight &&
          textField._growsWithContent &&
          (_viewInsets.bottom > 0 || root.measurementContext?.platform == 1)) {
        _scheduleEnsureVisible();
      }
      if (_lastMinimumHeightSurplus != node.minimumHeightSurplus) {
        _lastMinimumHeightSurplus = node.minimumHeightSurplus;
        if (textField.maxLines != 1) root.markPropertyChanged(nativeId);
      }
    };
    final direction =
        textField.textDirection ??
        Directionality.maybeOf(this) ??
        TextDirection.ltr;
    textField._configureIntrinsicLayoutNode(
      node,
      root,
      direction: direction,
      focused: _localFocused,
      currentText: effectiveController.text,
    );
  }

  void _markSharedDecorationChanged() {
    if (textField.decoration?.suffixIcon == null) return;
    Element? ancestor = parent;
    while (ancestor != null && ancestor is! _TextFieldDecorationElement) {
      ancestor = ancestor.parent;
    }
    if (ancestor is _TextFieldDecorationElement) {
      root.markPropertyChanged(ancestor.nativeId);
    }
  }

  @override
  void scheduleVisibilityCheck() => _scheduleEnsureVisible(force: false);

  void _scheduleEnsureVisible({bool force = true}) {
    if (!_localFocused || !mounted) return;
    _forceReveal |= force;
    if (!_localFocused || _ensureVisibleScheduled || !mounted) return;
    _ensureVisibleScheduled = true;
    scheduleMicrotask(_runScheduledReveal);
  }

  @pragma('vm:notify-debugger-on-exception')
  void _runScheduledReveal() {
    _ensureVisibleScheduled = false;
    if (!mounted || !_localFocused) return;

    try {
      _ensureVisibleInScrollable();
    } catch (error, stack) {
      reportFrameworkError(
        'TextField reveal',
        error,
        stack,
        context: 'TextField native node ${nativeId.value}',
      );
    }
  }

  void _ensureVisibleInScrollable() {
    if (!_localFocused || !layoutNode.hasSize || layoutNode.needsLayout) return;
    final revealNode = layoutNode;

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
          _revealIfChanged(host, revealNode);
          return;
        }
      }
      ancestor = ancestor.parent;
    }

    if (fallback != null) _revealIfChanged(fallback, revealNode);
  }

  void _revealIfChanged(ScrollVisibilityHost host, LayoutNode revealNode) {
    final scroll = (host as LayoutElement).layoutNode;
    final boundary = visibilityBoundary(host as LayoutElement);
    if (scroll.needsLayout ||
        boundary.node.needsLayout ||
        !boundary.node.hasSize) {
      return;
    }
    final viewport = rectInVisibilityAncestor(scroll, boundary.node);
    if (viewport == null) return;
    final geometry = (
      boundary.node,
      viewport,
      boundary.node.size,
      boundary.insets,
    );
    final force = _forceReveal;
    _forceReveal = false;
    if (!force && geometry == _lastVisibilityGeometry) return;

    host.ensureDescendantVisible(
      revealNode,
      viewInsets: boundary.insets,
      scrollPadding: textField.scrollPadding,
    );
    _lastVisibilityGeometry = geometry;
  }

  @override
  void requestNativeFocus({bool restoreSelection = false}) {
    if (!isEligibleForFocusTraversal) return;
    if (!root.claimFocus(this)) return;
    if (_localFocused && !restoreSelection) return;
    _localFocused = true;
    effectiveFocusNode.setHasFocus(true);
    _queueFocusIntent();
    root.markPropertyChanged(nativeId);
    _syncLayoutGeometry();
    if (restoreSelection) {
      final value = effectiveController.value;
      root.queueMutation(
        SetPropertyMutation(
          id: nativeId,
          name: 'selectionBase',
          value: NativeIntValue(value.selection.baseOffset),
        ),
      );
      root.queueMutation(
        SetPropertyMutation(
          id: nativeId,
          name: 'selectionExtent',
          value: NativeIntValue(value.selection.extentOffset),
        ),
      );
    }
    _scheduleEnsureVisible();
  }

  @override
  void resignNativeFocus() {
    root.releaseFocus(this);
    if (!_localFocused) return;
    _localFocused = false;
    effectiveFocusNode.setHasFocus(false);
    _queueFocusIntent();
    root.markPropertyChanged(nativeId);
    _syncLayoutGeometry();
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
    if (!isIndexedStackBranchVisible(this) ||
        !NavigationActivity.acceptsNativeAction(this)) {
      return;
    }
    if (payload is! Uint8List) {
      throw const FormatException('edit payload must be binary bytes');
    }
    final editPayload = NativeTextEditingPayload.decode(payload);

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

      final oldValue = effectiveController.value;
      var accepted = newValue;
      // Selection motion belongs to the host. Composition commit must still
      // enforce a deferred limit even when the text itself did not change.
      if (oldValue.text != newValue.text ||
          (!oldValue.composing.isCollapsed && newValue.composing.isCollapsed)) {
        for (final formatter
            in textField.inputFormatters ?? const <TextInputFormatter>[]) {
          accepted = formatter.formatEditUpdate(oldValue, accepted);
        }
        if (textField.maxLength != null) {
          accepted = LengthLimitingTextInputFormatter(
            textField.maxLength,
            maxLengthEnforcement: textField.maxLengthEnforcement,
          ).formatEditUpdate(oldValue, accepted);
        }
      }
      root.adoptNativeProperties(
        nativeId,
        {
          'text': NativeStringValue(newValue.text),
          'selectionBase': NativeIntValue(newValue.selection.baseOffset),
          'selectionExtent': NativeIntValue(newValue.selection.extentOffset),
          'composingStart': NativeIntValue(newValue.composing.start),
          'composingEnd': NativeIntValue(newValue.composing.end),
        },
        () {
          effectiveController.value = accepted;
          if (oldValue.text != accepted.text) {
            textField.onChanged?.call(accepted.text);
          }
          final controllerValue = effectiveController.value;
          if (textField._growsWithContent &&
              layoutNode is IntrinsicLeafLayoutNode) {
            (layoutNode as IntrinsicLeafLayoutNode).content =
                controllerValue.text;
          }
        },
      );
    } finally {
      _isHandlingHostEdit = false;
    }
  }

  void _handleHostSubmit([Object? payload]) {
    if (!isIndexedStackBranchVisible(this) ||
        !NavigationActivity.acceptsNativeAction(this)) {
      return;
    }
    if (payload is! Uint8List) {
      throw const FormatException('submit payload must be binary bytes');
    }
    final text = NativeTextSubmitPayload.decode(payload).text;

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
      switch (action) {
        case TextInputAction.next:
          root.traverseFocus(this, forward: true);
        case TextInputAction.previous:
          root.traverseFocus(this, forward: false);
        default:
          if (_defaultSubmitShouldUnfocus(action)) {
            effectiveFocusNode.unfocus();
          }
      }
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
    if (hasFocus && !isIndexedStackBranchVisible(this)) {
      root.queueMutation(
        SetPropertyMutation(
          id: nativeId,
          name: 'isFocused',
          value: const NativeBoolValue(false),
        ),
        isCurrent: () => mounted && !isIndexedStackBranchVisible(this),
      );
      return;
    }
    if (hasFocus && !NavigationActivity.acceptsNativeAction(this)) {
      // Enforce committed route eligibility without granting the stale native
      // observation the application's logical focus slot. Ordinary active-route
      // observations still follow the native-authoritative path below.
      if (!_routeActive) {
        root.queueMutation(
          SetPropertyMutation(
            id: nativeId,
            name: 'isFocused',
            value: const NativeBoolValue(false),
          ),
          isCurrent: () => mounted && !_routeActive,
        );
      }
      return;
    }

    root.adoptNativeProperties(
      nativeId,
      {'isFocused': NativeBoolValue(hasFocus)},
      () {
        if (hasFocus) {
          root.claimFocus(this);
        } else {
          root.releaseFocus(this);
        }
        _localFocused = hasFocus;
        effectiveFocusNode.setHasFocus(hasFocus);
        _syncLayoutGeometry();
        if (hasFocus) _scheduleEnsureVisible();
      },
    );
  }
}
