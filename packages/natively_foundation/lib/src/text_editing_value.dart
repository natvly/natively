// The current text, selection, and composing state for editing text in Natively.
//
// Conforms to docs/API_FIDELITY.md, docs/TEXT_INPUT.md, and the Flutter 3.47.2 baseline.

import 'text_range.dart';
import 'text_selection.dart';

/// The current text, selection, and composing state for editing a run of text.
class TextEditingValue {
  /// Creates information for editing a run of text.
  const TextEditingValue({
    this.text = '',
    this.selection = const TextSelection.collapsed(offset: -1),
    this.composing = TextRange.empty,
  });

  /// The current text being edited.
  final String text;

  /// The range of text that is currently selected.
  ///
  /// When [selection] has non-negative [TextSelection.baseOffset] and
  /// [TextSelection.extentOffset], this property represents the caret position.
  final TextSelection selection;

  /// The range of text that is currently being composed by the IME.
  ///
  /// Composing regions are created by native IMEs to indicate provisional text.
  final TextRange composing;

  /// Empty string with no selection and no composing range.
  static const TextEditingValue empty = TextEditingValue();

  /// Whether the [composing] range is a valid range within [text].
  bool get isComposingRangeValid =>
      composing.isValid &&
      composing.isNormalized &&
      composing.end <= text.length;

  /// Creates a copy of this value but with the given fields replaced.
  TextEditingValue copyWith({
    String? text,
    TextSelection? selection,
    TextRange? composing,
  }) {
    return TextEditingValue(
      text: text ?? this.text,
      selection: selection ?? this.selection,
      composing: composing ?? this.composing,
    );
  }

  /// Returns a new [TextEditingValue] with [replacementRange] replaced by
  /// [replacementString], adjusting selection and composing offsets.
  TextEditingValue replaced(
    TextRange replacementRange,
    String replacementString,
  ) {
    if (!replacementRange.isValid) return this;

    final newText = text.replaceRange(
      replacementRange.start,
      replacementRange.end,
      replacementString,
    );

    if (replacementRange.end - replacementRange.start ==
        replacementString.length) {
      return copyWith(text: newText);
    }

    int adjustIndex(int originalIndex) {
      final int replacedLength =
          originalIndex <= replacementRange.start &&
              originalIndex < replacementRange.end
          ? 0
          : replacementString.length;
      final int removedLength =
          originalIndex.clamp(replacementRange.start, replacementRange.end) -
          replacementRange.start;
      return originalIndex + replacedLength - removedLength;
    }

    final adjustedSelection = TextSelection(
      baseOffset: adjustIndex(selection.baseOffset),
      extentOffset: adjustIndex(selection.extentOffset),
    );
    final adjustedComposing = TextRange(
      start: adjustIndex(composing.start),
      end: adjustIndex(composing.end),
    );

    return TextEditingValue(
      text: newText,
      selection: adjustedSelection,
      composing: adjustedComposing,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TextEditingValue &&
        other.text == text &&
        other.selection == selection &&
        other.composing == composing;
  }

  @override
  int get hashCode => Object.hash(text, selection, composing);

  @override
  String toString() =>
      'TextEditingValue(text: "$text", selection: $selection, composing: $composing)';
}
