import 'package:natively_framework/natively_framework.dart';

/// Controls when a [FormField] runs its synchronous validator.
enum AutovalidateMode {
  /// Runs validation only when explicitly requested.
  disabled,

  /// Revalidates enabled fields during each build.
  always,

  /// Enables automatic validation after user interaction.
  onUserInteraction,

  /// Deferred: using this mode throws until a generic focus-tree contract exists.
  onUnfocus,

  /// Automatically revalidates after interaction only when an error already exists.
  onUserInteractionIfError,
}

/// Synchronously returns an error message, or null when the value is valid.
typedef FormFieldValidator<T> = String? Function(T? value);

/// Receives the current value when the field or containing form is saved.
typedef FormFieldSetter<T> = void Function(T? newValue);

/// Builds field content from retained value/error state; report edits with didChange.
typedef FormFieldBuilder<T> = Widget Function(FormFieldState<T> field);

/// Builds application error content for the supplied validation message.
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

  /// Descendant field content; fields register dynamically with the nearest Form.
  final Widget child;

  /// Notifies application code after a field changes or the form resets/clears errors.
  final void Function()? onChanged;

  /// Automatic validation policy; null means disabled. onUnfocus is not admitted.
  final AutovalidateMode? autovalidateMode;

  /// Reads and subscribes to the nearest form scope; null when none exists.
  static FormState? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_FormScope>()?.formState;

  /// Reads and subscribes to the nearest form scope; throws StateError when absent.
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

/// Coordinates currently registered fields; removed fields leave the form.
/// Saving and validating are separate: save does not implicitly validate.
class FormState extends State<Form> {
  final Set<FormFieldState<dynamic>> _fields = <FormFieldState<dynamic>>{};
  int _generation = 0;
  bool _hasInteractedByUser = false;
  bool _autovalidatePassHadError = false;

  /// Currently registered field states, in registration order. Treat as read-only.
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

  /// Invokes each registered field's save callback with its current value.
  void save() {
    for (final field in List<FormFieldState<dynamic>>.of(_fields)) {
      field.save();
    }
  }

  /// Restores field initial values, clears errors/interaction and notifies onChanged.
  void reset() {
    for (final field in List<FormFieldState<dynamic>>.of(_fields)) {
      field.reset();
    }
    _hasInteractedByUser = false;
    _fieldDidChange();
  }

  /// Clears field errors and interaction flags without changing their values.
  void clearError() {
    for (final field in List<FormFieldState<dynamic>>.of(_fields)) {
      field._clearErrorFromForm();
    }
    _fieldDidChange();
  }

  /// Validates every registered field and rebuilds error state; true means all valid.
  /// Explicit validation is separate from disabled-field autovalidation gating.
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

  /// Runs explicit validation and returns the set of invalid registered fields.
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

  /// Builds the field UI from retained state; use field.didChange to report user edits.
  final FormFieldBuilder<T> builder;

  /// Receives the current value on save; null is a no-op and save does not validate.
  final FormFieldSetter<T>? onSaved;

  /// Runs after the field restores initialValue and clears local errors/interaction.
  final void Function()? onReset;

  /// Non-null error overrides the validator during validation; null allows normal validation.
  final String? forceErrorText;

  /// Synchronous validation; return null for success. Null means no validator error.
  final FormFieldValidator<T>? validator;

  /// Optional error presentation for consumers such as TextFormField; does not change validity.
  final FormFieldErrorBuilder? errorBuilder;

  /// Value used on first mount and reset, not an instruction to overwrite edits on every build.
  final T? initialValue;

  /// Enables automatic validation; defaults true. Explicit validate remains a separate request.
  final bool enabled;

  /// Local automatic validation policy; null means disabled. onUnfocus throws.
  final AutovalidateMode? autovalidateMode;

  @override
  FormFieldState<T> createState() => FormFieldState<T>();
}

/// Retained field value, validation and interaction state within the nearest Form.
/// Use didChange for edits that should notify/rebuild; setValue only assigns storage.
class FormFieldState<T> extends State<FormField<T>> {
  T? _value;
  String? _errorText;
  bool _hasInteractedByUser = false;
  FormState? _form;

  /// Current field value, initialized from FormField.initialValue.
  T? get value => _value;

  /// Current displayed validation/forced error; null means no displayed error.
  String? get errorText => _errorText;

  /// Whether errorText is non-null.
  bool get hasError => _errorText != null;

  /// Whether didChange has marked interaction since reset/clearError.
  bool get hasInteractedByUser => _hasInteractedByUser;

  /// Calls the validator without updating displayed error state; forced errors fail.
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

  /// Assigns an edited value, marks interaction, rebuilds and notifies the form.
  void didChange(T? value) {
    setState(() {
      _value = value;
      _hasInteractedByUser = true;
    });
    _form?._fieldDidChange();
  }

  /// Assigns storage only, without setState, interaction marking or form notification.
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
