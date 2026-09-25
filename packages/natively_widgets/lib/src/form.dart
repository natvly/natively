import 'package:natively_framework/natively_framework.dart';

/// Controls when a [FormField] runs its synchronous validator.
enum AutovalidateMode {
  disabled,
  always,
  onUserInteraction,
  onUnfocus,
  onUserInteractionIfError,
}

typedef FormFieldValidator<T> = String? Function(T? value);
typedef FormFieldSetter<T> = void Function(T? newValue);
typedef FormFieldBuilder<T> = Widget Function(FormFieldState<T> field);
typedef FormFieldErrorBuilder =
    Widget Function(BuildContext context, String errorText);

AutovalidateMode _normalizeAutovalidateMode(AutovalidateMode? mode) {
  final effective = mode ?? AutovalidateMode.disabled;
  if (effective == AutovalidateMode.onUnfocus) {
    throw UnsupportedError(
      'AutovalidateMode.onUnfocus is deferred until Natively has an admitted '
      'generic Focus widget and focus-tree notification contract.',
    );
  }
  return effective;
}

/// Groups form fields and coordinates validation, saving, and reset.
class Form extends StatefulWidget {
  const Form({
    super.key,
    required this.child,
    this.onChanged,
    this.autovalidateMode,
  });

  final Widget child;
  final void Function()? onChanged;
  final AutovalidateMode? autovalidateMode;

  static FormState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FormScope>()?.formState;

  static FormState of(BuildContext context) {
    final state = maybeOf(context);
    if (state == null) {
      throw StateError(
        'Form.of() called with a context that has no Form ancestor.',
      );
    }
    return state;
  }

  @override
  FormState createState() => FormState();
}

class FormState extends State<Form> {
  final Set<FormFieldState<dynamic>> _fields = <FormFieldState<dynamic>>{};
  int _generation = 0;
  bool _hasInteractedByUser = false;
  bool _autovalidatePassHadError = false;

  Iterable<FormFieldState<dynamic>> get fields => _fields;

  void _register(FormFieldState<dynamic> field) => _fields.add(field);
  void _unregister(FormFieldState<dynamic> field) => _fields.remove(field);

  void _fieldDidChange() {
    widget.onChanged?.call();
    setState(() {
      _hasInteractedByUser = _fields.any((field) => field.hasInteractedByUser);
      _generation += 1;
    });
  }

  void save() {
    for (final field in List<FormFieldState<dynamic>>.of(_fields)) {
      field.save();
    }
  }

  void reset() {
    for (final field in List<FormFieldState<dynamic>>.of(_fields)) {
      field.reset();
    }
    _hasInteractedByUser = false;
    _fieldDidChange();
  }

  void clearError() {
    for (final field in List<FormFieldState<dynamic>>.of(_fields)) {
      field._clearErrorFromForm();
    }
    _fieldDidChange();
  }

  bool validate() {
    setState(() {
      _hasInteractedByUser = true;
      _generation += 1;
    });
    var valid = true;
    for (final field in List<FormFieldState<dynamic>>.of(_fields)) {
      valid = field.validate() && valid;
    }
    return valid;
  }

  Set<FormFieldState<Object?>> validateGranularly() {
    setState(() {
      _hasInteractedByUser = true;
      _generation += 1;
    });
    final invalid = <FormFieldState<Object?>>{};
    for (final field in List<FormFieldState<dynamic>>.of(_fields)) {
      if (!field.validate()) invalid.add(field as FormFieldState<Object?>);
    }
    return invalid;
  }

  @override
  Widget build(BuildContext context) {
    _normalizeAutovalidateMode(widget.autovalidateMode);
    // Capture this once for the whole descendant build pass. Validators run
    // in field build order and may clear an earlier error; later fields must
    // still observe the error state that triggered this pass.
    _autovalidatePassHadError = _fields.any((field) => field.hasError);
    return _FormScope(
      formState: this,
      generation: _generation,
      child: widget.child,
    );
  }
}

class _FormScope extends InheritedWidget {
  const _FormScope({
    required this.formState,
    required this.generation,
    required super.child,
  });

  final FormState formState;
  final int generation;

  @override
  bool updateShouldNotify(_FormScope oldWidget) =>
      generation != oldWidget.generation || formState != oldWidget.formState;
}

/// A single value participating in the nearest [Form].
class FormField<T> extends StatefulWidget {
  const FormField({
    super.key,
    required this.builder,
    this.onSaved,
    this.onReset,
    this.forceErrorText,
    this.validator,
    this.errorBuilder,
    this.initialValue,
    this.enabled = true,
    this.autovalidateMode,
  });

  final FormFieldBuilder<T> builder;
  final FormFieldSetter<T>? onSaved;
  final void Function()? onReset;
  final String? forceErrorText;
  final FormFieldValidator<T>? validator;
  final FormFieldErrorBuilder? errorBuilder;
  final T? initialValue;
  final bool enabled;
  final AutovalidateMode? autovalidateMode;

  @override
  FormFieldState<T> createState() => FormFieldState<T>();
}

class FormFieldState<T> extends State<FormField<T>> {
  T? _value;
  String? _errorText;
  bool _hasInteractedByUser = false;
  FormState? _form;

  T? get value => _value;
  String? get errorText => _errorText;
  bool get hasError => _errorText != null;
  bool get hasInteractedByUser => _hasInteractedByUser;
  bool get isValid =>
      widget.forceErrorText == null &&
      (widget.validator == null || widget.validator!(_value) == null);

  @override
  void initState() {
    super.initState();
    _normalizeAutovalidateMode(widget.autovalidateMode);
    _value = widget.initialValue;
    _errorText = widget.forceErrorText;
  }

  @override
  void didUpdateWidget(covariant FormField<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    _normalizeAutovalidateMode(widget.autovalidateMode);
    if (widget.forceErrorText != oldWidget.forceErrorText) {
      _errorText = widget.forceErrorText;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextForm = Form.maybeOf(context);
    if (!identical(_form, nextForm)) {
      _form?._unregister(this);
      _form = nextForm;
      _form?._register(this);
    }
  }

  @override
  void activate() {
    super.activate();
    _form?._register(this);
  }

  @override
  void deactivate() {
    _form?._unregister(this);
    super.deactivate();
  }

  @override
  void dispose() {
    _form?._unregister(this);
    super.dispose();
  }

  void save() => widget.onSaved?.call(_value);

  void reset() {
    setState(() {
      _value = widget.initialValue;
      _hasInteractedByUser = false;
      _errorText = null;
    });
    widget.onReset?.call();
    _form?._fieldDidChange();
  }

  void clearError() {
    _clearErrorFromForm();
    _form?._fieldDidChange();
  }

  void _clearErrorFromForm() {
    setState(() {
      _errorText = null;
      _hasInteractedByUser = false;
    });
  }

  bool validate() {
    setState(_validate);
    return !hasError;
  }

  void _validate() {
    if (widget.forceErrorText case final forced?) {
      _errorText = forced;
    } else if (widget.validator case final validator?) {
      _errorText = validator(_value);
    } else {
      _errorText = null;
    }
  }

  void didChange(T? value) {
    setState(() {
      _value = value;
      _hasInteractedByUser = true;
    });
    _form?._fieldDidChange();
  }

  void setValue(T? value) {
    _value = value;
  }

  bool _shouldAutovalidate(AutovalidateMode mode, {required bool formLevel}) {
    switch (mode) {
      case AutovalidateMode.disabled:
      case AutovalidateMode.onUnfocus:
        return false;
      case AutovalidateMode.always:
        return true;
      case AutovalidateMode.onUserInteraction:
        return formLevel
            ? (_form?._hasInteractedByUser ?? false)
            : _hasInteractedByUser;
      case AutovalidateMode.onUserInteractionIfError:
        if (formLevel) {
          final form = _form;
          return (form?._hasInteractedByUser ?? false) &&
              (form?._autovalidatePassHadError ?? false);
        }
        return hasError && _hasInteractedByUser;
    }
  }

  @override
  Widget build(BuildContext context) {
    final form = Form.maybeOf(context);
    final formMode = _normalizeAutovalidateMode(form?.widget.autovalidateMode);
    final fieldMode = _normalizeAutovalidateMode(widget.autovalidateMode);
    if (widget.enabled &&
        (_shouldAutovalidate(formMode, formLevel: true) ||
            _shouldAutovalidate(fieldMode, formLevel: false))) {
      _validate();
    }
    return widget.builder(this);
  }
}
