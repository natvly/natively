// TextEditingController for Natively.
//
// Conforms to docs/API_FIDELITY.md, docs/TEXT_INPUT.md, and the Flutter 3.47.2 baseline.

import 'package:natively_foundation/natively_foundation.dart';

/// A controller for an editable text field.
///
/// Whenever the user modifies a text field with an associated
/// [TextEditingController], the text field updates [value] and the controller
/// notifies its listeners. Listeners can then read the [text] and [selection]
/// properties to learn what the user has typed or how the selection has been
/// updated.
///
/// Similarly, if you modify the [text] or [selection] properties, the text
/// field will be notified and will update the underlying native platform view.
class TextEditingController extends ValueNotifier<TextEditingValue> {
  /// Creates a controller for an editable text field with no initial selection.
  TextEditingController({String? text})
    : super(
        text == null ? TextEditingValue.empty : TextEditingValue(text: text),
      );

  /// Creates a controller for an editable text field from an initial [TextEditingValue].
  TextEditingController.fromValue(TextEditingValue? value)
    : assert(
        value == null ||
            !value.composing.isValid ||
            value.isComposingRangeValid,
      ),
      super(value ?? TextEditingValue.empty);

  /// The current string the user is editing.
  String get text => value.text;

  /// Updates the current [text] to [newText], clearing selection and composing.
  set text(String newText) {
    value = value.copyWith(
      text: newText,
      selection: const TextSelection.collapsed(offset: -1),
      composing: TextRange.empty,
    );
  }

  /// Updates text, selection and composing range together. Use a valid
  /// composing range within the new text or an empty range. A programmatic
  /// assignment notifies controller listeners when the value changes.
  @override
  set value(TextEditingValue newValue) {
    assert(
      !newValue.composing.isValid || newValue.isComposingRangeValid,
      'New TextEditingValue $newValue has an invalid non-empty composing range '
      '${newValue.composing}. It is recommended to use a valid composing range, '
      'even for readonly text fields.',
    );
    super.value = newValue;
  }

  /// The currently selected range within [text].
  TextSelection get selection => value.selection;

  /// Updates the selection.
  set selection(TextSelection newSelection) {
    if (text.length < newSelection.end || text.length < newSelection.start) {
      throw ArgumentError.value(
        newSelection,
        'newSelection',
        'Selection out of text bounds',
      );
    }
    final composing = value.composing;
    final selectionInsideComposing =
        composing.isValid &&
        composing.start <= newSelection.start &&
        composing.end >= newSelection.end;
    value = value.copyWith(
      selection: newSelection,
      composing: selectionInsideComposing ? composing : TextRange.empty,
    );
  }

  /// Sets the [value] to empty with cursor at 0.
  void clear() {
    value = const TextEditingValue(
      text: '',
      selection: TextSelection.collapsed(offset: 0),
    );
  }

  /// Clears the active IME composing range.
  void clearComposing() {
    value = value.copyWith(composing: TextRange.empty);
  }
}
