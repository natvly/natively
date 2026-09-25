import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'flex.dart';
import 'focus_node.dart';
import 'form.dart';
import 'input_decoration.dart';
import 'text.dart';
import 'text_editing_controller.dart';
import 'text_field.dart';
import 'text_input_configuration.dart';
import 'text_input_formatter.dart';
import 'text_style.dart';

class TextFormField extends FormField<String> {
  TextFormField({
    super.key,
    this.controller,
    String? initialValue,
    this.focusNode,
    this.decoration = const InputDecoration(),
    this.keyboardType,
    this.textCapitalization = TextCapitalization.none,
    this.textInputAction,
    this.style,
    this.textDirection,
    this.textAlign = TextAlign.start,
    this.autofocus = false,
    this.readOnly = false,
    this.obscureText = false,
    this.autocorrect = true,
    this.enableSuggestions = true,
    this.maxLines = 1,
    this.minLines,
    this.inputFormatters,
    this.maxLength,
    this.maxLengthEnforcement,
    this.onChanged,
    this.onTap,
    this.onEditingComplete,
    this.onFieldSubmitted,
    super.onSaved,
    super.forceErrorText,
    super.validator,
    super.errorBuilder,
    bool? enabled,
    this.scrollPadding = const EdgeInsets.all(20.0),
    this.selectAllOnFocus,
    this.autofillHints,
    super.autovalidateMode,
    this.canRequestFocus = true,
  }) : assert(
         controller == null || initialValue == null,
         'initialValue must be null when a controller is provided.',
       ),
       assert(maxLines == null || maxLines > 0),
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
       ),
       super(
         initialValue: controller?.text ?? initialValue ?? '',
         enabled: enabled ?? true,
         builder: _buildTextFormField,
       );

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final InputDecoration? decoration;
  final TextInputType? keyboardType;
  final TextCapitalization textCapitalization;
  final TextInputAction? textInputAction;
  final TextStyle? style;
  final TextDirection? textDirection;
  final TextAlign textAlign;
  final bool autofocus;
  final bool readOnly;
  final bool obscureText;
  final bool autocorrect;
  final bool enableSuggestions;
  final int? maxLines;
  final int? minLines;

  /// Ordered transformations of user edits; controller assignments bypass these.
  final List<TextInputFormatter>? inputFormatters;

  /// Maximum Unicode grapheme clusters, enforced after [inputFormatters].
  /// Null and [TextField.noMaxLength] disable limiting. Counter UI is not admitted.
  final int? maxLength;

  /// Composition policy for [maxLength]; null uses the native platform default.
  final MaxLengthEnforcement? maxLengthEnforcement;
  final ValueChanged<String>? onChanged;
  final GestureTapCallback? onTap;
  final VoidCallback? onEditingComplete;
  final ValueChanged<String>? onFieldSubmitted;
  final EdgeInsets scrollPadding;
  final bool? selectAllOnFocus;
  final Iterable<String>? autofillHints;
  final bool canRequestFocus;

  @override
  FormFieldState<String> createState() => _TextFormFieldState();

  static Widget _buildTextFormField(FormFieldState<String> field) =>
      (field as _TextFormFieldState)._build();
}

class _TextFormFieldState extends FormFieldState<String> {
  TextEditingController? _internalController;
  bool _updatingController = false;

  TextEditingController get _effectiveController =>
      widget.controller ??
      (_internalController ??= TextEditingController(text: value));

  @override
  TextFormField get widget => super.widget as TextFormField;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController = TextEditingController(text: widget.initialValue);
    }
    _effectiveController.addListener(_handleControllerChanged);
  }

  @override
  void didUpdateWidget(covariant TextFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      final oldController = oldWidget.controller ?? _internalController!;
      oldController.removeListener(_handleControllerChanged);
      if (widget.controller == null) {
        _internalController = TextEditingController.fromValue(
          oldController.value,
        );
      } else {
        _internalController?.dispose();
        _internalController = null;
      }
      _effectiveController.addListener(_handleControllerChanged);
      setValue(_effectiveController.text);
    }
  }

  void _handleControllerChanged() {
    if (!_updatingController && _effectiveController.text != value) {
      didChange(_effectiveController.text);
    }
  }

  @override
  void didChange(String? value) {
    final next = value ?? '';
    if (_effectiveController.text != next) {
      _updatingController = true;
      _effectiveController.text = next;
      _updatingController = false;
    }
    super.didChange(next);
  }

  @override
  void reset() {
    _updatingController = true;
    _effectiveController.text = widget.initialValue ?? '';
    _updatingController = false;
    super.reset();
    widget.onChanged?.call(_effectiveController.text);
  }

  Widget _build() {
    final error = errorText;
    final errorWidget = error == null
        ? null
        : widget.errorBuilder?.call(context, error) ??
              Text(
                error,
                style: const TextStyle(color: Colors.red),
                semanticsLabel: error,
              );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          controller: _effectiveController,
          focusNode: widget.focusNode,
          decoration: widget.decoration,
          keyboardType: widget.keyboardType,
          textCapitalization: widget.textCapitalization,
          textInputAction: widget.textInputAction,
          style: widget.style,
          textDirection: widget.textDirection,
          textAlign: widget.textAlign,
          autofocus: widget.autofocus,
          readOnly: widget.readOnly,
          obscureText: widget.obscureText,
          autocorrect: widget.autocorrect,
          enableSuggestions: widget.enableSuggestions,
          maxLines: widget.maxLines,
          minLines: widget.minLines,
          inputFormatters: widget.inputFormatters,
          maxLength: widget.maxLength,
          maxLengthEnforcement: widget.maxLengthEnforcement,
          onChanged: widget.onChanged,
          onTap: widget.onTap,
          onEditingComplete: widget.onEditingComplete,
          onSubmitted: widget.onFieldSubmitted,
          enabled: widget.enabled,
          scrollPadding: widget.scrollPadding,
          selectAllOnFocus: widget.selectAllOnFocus,
          autofillHints: widget.autofillHints,
          canRequestFocus: widget.canRequestFocus,
        ),
        ?errorWidget,
      ],
    );
  }

  @override
  void dispose() {
    _effectiveController.removeListener(_handleControllerChanged);
    _internalController?.dispose();
    super.dispose();
  }
}
