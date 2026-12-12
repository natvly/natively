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

/// A retained native TextField participating in Form validation and save/reset.
///
/// Supply a controller or initialValue, never both. Without an external
/// controller this widget owns one. Validation composes ordinary error text
/// without replacing the native editor. Editor options follow TextField;
/// form validation and onFieldSubmitted are the additional form-facing contract.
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

  /// Application-owned editor controller. Do not also pass initialValue. Null creates an internal controller.
  final TextEditingController? controller;

  /// Forwarded focus owner; retain and dispose external nodes as described by [TextField.focusNode].
  final FocusNode? focusNode;

  /// Editor decoration, defaulting to an empty InputDecoration; validation adds the field error.
  final InputDecoration? decoration;

  /// Native keyboard intent; see [TextField.keyboardType] for defaults and platform behavior.
  final TextInputType? keyboardType;

  /// Native capitalization policy; defaults none. See [TextField.textCapitalization].
  final TextCapitalization textCapitalization;

  /// Native action key policy; see [TextField.textInputAction].
  final TextInputAction? textInputAction;

  /// Editor typography in the admitted native subset; see [TextField.style].
  final TextStyle? style;

  /// Editor direction override; see [TextField.textDirection] for ambient fallback.
  final TextDirection? textDirection;

  /// Editor paragraph alignment; defaults start, resolved against text direction.
  final TextAlign textAlign;

  /// Initial focus request; defaults false. See [TextField.autofocus].
  final bool autofocus;

  /// Prevents editing while retaining admitted native selection; defaults false.
  final bool readOnly;

  /// Secure-entry request; defaults false and requires maxLines 1.
  final bool obscureText;

  /// Native autocorrection intent; defaults true and remains keyboard-dependent.
  final bool autocorrect;

  /// Native suggestion intent; defaults true, subject to platform/secure-entry policy.
  final bool enableSuggestions;

  /// Maximum editor lines, initially 1; null admits unbounded multiline. See [TextField.maxLines].
  final int? maxLines;

  /// Optional minimum editor lines; must be positive and no greater than non-null maxLines.
  final int? minLines;

  /// Ordered transformations of user edits; controller assignments bypass these.
  final List<TextInputFormatter>? inputFormatters;

  /// Maximum Unicode grapheme clusters, enforced after [inputFormatters].
  /// Null and [TextField.noMaxLength] disable limiting. Counter UI is not admitted.
  final int? maxLength;

  /// Composition policy for [maxLength]; null uses the native platform default.
  final MaxLengthEnforcement? maxLengthEnforcement;

  /// Reports user edits after updating form state; programmatic controller changes do not synthesize it.
  final ValueChanged<String>? onChanged;

  /// Native tap observation forwarded to [TextField.onTap].
  final GestureTapCallback? onTap;

  /// Overrides default completion behavior; runs before onFieldSubmitted. See [TextField.onEditingComplete].
  final VoidCallback? onEditingComplete;

  /// Receives native submission after editing completion; corresponds to TextField.onSubmitted.
  final ValueChanged<String>? onFieldSubmitted;

  /// Focused-editor reveal margin, default 20 on every side. See [TextField.scrollPadding].
  final EdgeInsets scrollPadding;

  /// Native select-all intent on focus; null uses [TextField.selectAllOnFocus] defaults.
  final bool? selectAllOnFocus;

  /// Null disables autofill; empty enables inference. See [TextField.autofillHints] for platform mappings.
  final Iterable<String>? autofillHints;

  /// Allows focus requests/traversal when true, initially true; see [TextField.canRequestFocus].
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
