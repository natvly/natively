import 'dart:io' show Platform;

import 'package:characters/characters.dart';
import 'package:natively_foundation/natively_foundation.dart';

/// Controls whether a user edit may exceed a grapheme length limit.
enum MaxLengthEnforcement { none, enforced, truncateAfterCompositionEnds }

/// Transforms a proposed user editing value, including its UTF-16 ranges.
///
/// Programmatic controller updates do not run input formatters. Custom
/// formatters should respect active IME composition unless their contract
/// deliberately transforms it.
abstract class TextInputFormatter {
  const TextInputFormatter();

  const factory TextInputFormatter.withFunction(
    TextInputFormatFunction formatFunction,
  ) = _FunctionTextInputFormatter;

  /// [oldValue] is the value before the entire formatter chain began.
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  );
}

/// Returns the proposed editing value to accept or correct.
///
/// The old value is the snapshot before the entire chain. The new value
/// includes the output of any earlier formatter in that chain.
typedef TextInputFormatFunction =
    TextEditingValue Function(
      TextEditingValue oldValue,
      TextEditingValue newValue,
    );

class _FunctionTextInputFormatter extends TextInputFormatter {
  const _FunctionTextInputFormatter(this.formatFunction);
  final TextInputFormatFunction formatFunction;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => formatFunction(oldValue, newValue);
}

/// Replaces disallowed spans and adjusts selection and composing offsets.
///
/// Allow patterns retain matches and replace each intervening span once. Deny
/// patterns replace each match once. Empty spans never insert replacement text.
class FilteringTextInputFormatter extends TextInputFormatter {
  FilteringTextInputFormatter(
    this.filterPattern, {
    required this.allow,
    this.replacementString = '',
  });

  FilteringTextInputFormatter.allow(
    Pattern filterPattern, {
    String replacementString = '',
  }) : this(filterPattern, allow: true, replacementString: replacementString);

  FilteringTextInputFormatter.deny(
    Pattern filterPattern, {
    String replacementString = '',
  }) : this(filterPattern, allow: false, replacementString: replacementString);

  final Pattern filterPattern;
  final bool allow;
  final String replacementString;

  static final TextInputFormatter digitsOnly =
      FilteringTextInputFormatter.allow(RegExp(r'[0-9]'));
  static final TextInputFormatter singleLineFormatter =
      FilteringTextInputFormatter.deny('\n');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final banned = <TextRange>[];
    var end = 0;
    for (final match in filterPattern.allMatches(newValue.text)) {
      final start = allow ? end : match.start;
      final stop = allow ? match.start : match.end;
      if (stop > start) banned.add(TextRange(start: start, end: stop));
      end = match.end;
    }
    if (allow && end < newValue.text.length) {
      banned.add(TextRange(start: end, end: newValue.text.length));
    }

    // Work backwards so the original pattern ranges remain valid after each
    // replacement. Reuse the editing-value range transformation contract.
    var result = newValue;
    for (final range in banned.reversed) {
      result = result.replaced(range, replacementString);
    }
    return result.copyWith(
      selection: newValue.selection.isValid
          ? newValue.selection.copyWith(
              baseOffset: result.selection.baseOffset,
              extentOffset: result.selection.extentOffset,
            )
          : const TextSelection.collapsed(offset: -1),
      composing: result.composing.isValid && !result.composing.isCollapsed
          ? result.composing
          : TextRange.empty,
    );
  }
}

/// Limits user input using Unicode extended grapheme clusters.
///
/// Selection and composing positions remain UTF-16 offsets. Null and -1 disable
/// the limit. The platform editor continues to own the keyboard and selection UI.
class LengthLimitingTextInputFormatter extends TextInputFormatter {
  LengthLimitingTextInputFormatter(
    this.maxLength, {
    this.maxLengthEnforcement,
  }) {
    if (maxLength != null && maxLength != -1 && maxLength! <= 0) {
      throw ArgumentError.value(
        maxLength,
        'maxLength',
        'Must be null, -1, or positive',
      );
    }
  }

  final int? maxLength;
  final MaxLengthEnforcement? maxLengthEnforcement;

  /// The native platform default. Natively does not yet expose TargetPlatform
  /// overrides; pass an explicit [maxLengthEnforcement] for portable behavior.
  static MaxLengthEnforcement getDefaultMaxLengthEnforcement() =>
      Platform.isAndroid || Platform.isWindows
      ? MaxLengthEnforcement.enforced
      : MaxLengthEnforcement.truncateAfterCompositionEnds;

  /// Truncates an overflowing value at a grapheme boundary.
  ///
  /// This baseline helper is intended for values longer than [maxLength]. Like
  /// Flutter 3.47.2's helper, a non-overflowing value produces an empty prefix;
  /// [formatEditUpdate] checks the length before invoking it.
  static TextEditingValue truncate(TextEditingValue value, int maxLength) {
    if (maxLength < 0) throw ArgumentError.value(maxLength, 'maxLength');
    final clusters = value.text.characters;
    final prefix = clusters.length > maxLength
        ? clusters.take(maxLength).toString()
        : '';
    final boundary = prefix.length;
    final composing = value.composing;
    return value.copyWith(
      text: prefix,
      selection: value.selection.copyWith(
        baseOffset: value.selection.start > boundary
            ? boundary
            : value.selection.start,
        extentOffset: value.selection.end > boundary
            ? boundary
            : value.selection.end,
      ),
      composing: !composing.isCollapsed && boundary > composing.start
          ? TextRange(
              start: composing.start,
              end: composing.end > boundary ? boundary : composing.end,
            )
          : TextRange.empty,
    );
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final limit = maxLength;
    if (limit == null ||
        limit == -1 ||
        newValue.text.characters.length <= limit) {
      return newValue;
    }
    final enforcement =
        maxLengthEnforcement ?? getDefaultMaxLengthEnforcement();
    if (enforcement == MaxLengthEnforcement.none) return newValue;
    final wasFull = oldValue.text.characters.length == limit;
    if (enforcement == MaxLengthEnforcement.enforced) {
      if (wasFull && oldValue.selection.isCollapsed) return oldValue;
    } else {
      if (wasFull && !oldValue.composing.isValid) return oldValue;
      if (newValue.composing.isValid) return newValue;
    }
    return truncate(newValue, limit);
  }
}
