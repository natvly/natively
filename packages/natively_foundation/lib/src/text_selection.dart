// TextSelection and TextPosition for Natively.
//
// Conforms to docs/API_FIDELITY.md, docs/TEXT_INPUT.md, and the Flutter 3.47.2 baseline.

import 'text_range.dart';

/// Whether a [TextPosition] is visually upstream or downstream of its offset.
enum TextAffinity {
  /// The position has affinity for the upstream side of the text position.
  upstream,

  /// The position has affinity for the downstream side of the text position.
  downstream,
}

/// A position in a string of text.
class TextPosition {
  /// Creates an object representing a position in text.
  const TextPosition({
    required this.offset,
    this.affinity = TextAffinity.downstream,
  }) : assert(offset >= -1);

  /// The index of the character that immediately follows the position in the
  /// text string.
  final int offset;

  /// Disambiguates cases where text has multiple visual locations.
  final TextAffinity affinity;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TextPosition &&
        other.offset == offset &&
        other.affinity == affinity;
  }

  @override
  int get hashCode => Object.hash(offset, affinity);

  @override
  String toString() => 'TextPosition(offset: $offset, affinity: $affinity)';
}

/// A range of text that represents a selection.
class TextSelection extends TextRange {
  /// Creates a text selection.
  const TextSelection({
    required this.baseOffset,
    required this.extentOffset,
    this.affinity = TextAffinity.downstream,
    this.isDirectional = false,
  }) : super(
         start: baseOffset < extentOffset ? baseOffset : extentOffset,
         end: baseOffset < extentOffset ? extentOffset : baseOffset,
       );

  /// Creates a collapsed selection at the given [offset].
  const TextSelection.collapsed({
    required int offset,
    this.affinity = TextAffinity.downstream,
  }) : baseOffset = offset,
       extentOffset = offset,
       isDirectional = false,
       super.collapsed(offset);

  /// Creates a collapsed selection at the given [position].
  TextSelection.fromPosition(TextPosition position)
    : baseOffset = position.offset,
      extentOffset = position.offset,
      affinity = position.affinity,
      isDirectional = false,
      super.collapsed(position.offset);

  /// The offset at which the selection originates.
  final int baseOffset;

  /// The offset at which the selection terminates.
  final int extentOffset;

  /// If the text range is collapsed, which side of a line break to place the
  /// caret on.
  final TextAffinity affinity;

  /// Whether this selection has disambiguated its base and extent.
  final bool isDirectional;

  /// The position at which the selection originates.
  TextPosition get base {
    final TextAffinity affinity;
    if (!isValid || baseOffset == extentOffset) {
      affinity = this.affinity;
    } else if (baseOffset < extentOffset) {
      affinity = TextAffinity.downstream;
    } else {
      affinity = TextAffinity.upstream;
    }
    return TextPosition(offset: baseOffset, affinity: affinity);
  }

  /// The position at which the selection terminates.
  TextPosition get extent {
    final TextAffinity affinity;
    if (!isValid || baseOffset == extentOffset) {
      affinity = this.affinity;
    } else if (baseOffset < extentOffset) {
      affinity = TextAffinity.upstream;
    } else {
      affinity = TextAffinity.downstream;
    }
    return TextPosition(offset: extentOffset, affinity: affinity);
  }

  /// Creates a copy of this selection with given fields replaced.
  TextSelection copyWith({
    int? baseOffset,
    int? extentOffset,
    TextAffinity? affinity,
    bool? isDirectional,
  }) {
    return TextSelection(
      baseOffset: baseOffset ?? this.baseOffset,
      extentOffset: extentOffset ?? this.extentOffset,
      affinity: affinity ?? this.affinity,
      isDirectional: isDirectional ?? this.isDirectional,
    );
  }

  /// Returns the smallest [TextSelection] that expands to include [position].
  TextSelection expandTo(TextPosition position, [bool extentAtIndex = false]) {
    if (position.offset >= start && position.offset <= end) {
      return this;
    }
    final bool normalized = baseOffset <= extentOffset;
    if (position.offset <= start) {
      if (extentAtIndex) {
        return copyWith(
          baseOffset: end,
          extentOffset: position.offset,
          affinity: position.affinity,
        );
      }
      return copyWith(
        baseOffset: normalized ? position.offset : baseOffset,
        extentOffset: normalized ? extentOffset : position.offset,
      );
    }
    if (extentAtIndex) {
      return copyWith(
        baseOffset: start,
        extentOffset: position.offset,
        affinity: position.affinity,
      );
    }
    return copyWith(
      baseOffset: normalized ? baseOffset : position.offset,
      extentOffset: normalized ? position.offset : extentOffset,
    );
  }

  /// Pivots [extentOffset] to [position] while keeping [baseOffset] fixed.
  TextSelection extendTo(TextPosition position) {
    if (extent == position) return this;
    return copyWith(extentOffset: position.offset, affinity: position.affinity);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    if (other is! TextSelection) return false;
    if (!isValid) return !other.isValid;
    return other.baseOffset == baseOffset &&
        other.extentOffset == extentOffset &&
        (!isCollapsed || other.affinity == affinity) &&
        other.isDirectional == isDirectional;
  }

  @override
  int get hashCode {
    if (!isValid) {
      return Object.hash(-1, -1, TextAffinity.downstream);
    }
    final affinityHash = isCollapsed
        ? affinity.hashCode
        : TextAffinity.downstream.hashCode;
    return Object.hash(baseOffset, extentOffset, affinityHash, isDirectional);
  }

  @override
  String toString() {
    if (!isValid) return 'TextSelection.invalid';
    return isCollapsed
        ? 'TextSelection.collapsed(offset: $baseOffset, affinity: $affinity, isDirectional: $isDirectional)'
        : 'TextSelection(baseOffset: $baseOffset, extentOffset: $extentOffset, isDirectional: $isDirectional)';
  }
}
