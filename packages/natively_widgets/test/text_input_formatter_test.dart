import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

TextEditingValue edit(String text, {int? caret, TextRange? composing}) =>
    TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: caret ?? text.length),
      composing: composing ?? TextRange.empty,
    );

void main() {
  group('FilteringTextInputFormatter', () {
    for (final (input, expected) in [
      ('123', '123'),
      ('abc', ''),
      ('1a2b3', '123'),
      ('abc12def34', '1234'),
      ('12a34', '1234'),
      ('12x5y4', '1254'),
    ]) {
      test('digitsOnly $input', () {
        expect(
          FilteringTextInputFormatter.digitsOnly.formatEditUpdate(
            edit('1234'),
            edit(input),
          ),
          edit(expected),
        );
      });
    }
    test('middle insertion keeps caret in the middle', () {
      expect(
        FilteringTextInputFormatter.digitsOnly.formatEditUpdate(
          edit('1234', caret: 2),
          edit('12a34', caret: 3),
        ),
        edit('1234', caret: 2),
      );
    });
    test('replaces each banned span and adjusts reversed selection', () {
      final proposed = const TextEditingValue(
        text: '12abc34',
        selection: TextSelection(
          baseOffset: 7,
          extentOffset: 3,
          affinity: TextAffinity.upstream,
          isDirectional: true,
        ),
        composing: TextRange(start: 2, end: 5),
      );
      final result = FilteringTextInputFormatter.deny(
        RegExp('[a-z]+'),
        replacementString: '*',
      ).formatEditUpdate(edit(''), proposed);
      expect(result.text, '12*34');
      expect(
        result.selection,
        const TextSelection(
          baseOffset: 5,
          extentOffset: 3,
          affinity: TextAffinity.upstream,
          isDirectional: true,
        ),
      );
      expect(result.composing, const TextRange(start: 2, end: 3));
    });
    test(
      'allow replaces gaps once; empty matches do not insert replacements',
      () {
        expect(
          FilteringTextInputFormatter.allow(
            'o',
            replacementString: '*',
          ).formatEditUpdate(edit(''), edit('Into The Woods')).text,
          '*o*oo*',
        );
        expect(
          FilteringTextInputFormatter.deny(
            RegExp(''),
            replacementString: '*',
          ).formatEditUpdate(edit(''), edit('abc')).text,
          'abc',
        );
      },
    );
    test('removed composition becomes empty; unset selection stays unset', () {
      final result = FilteringTextInputFormatter.digitsOnly.formatEditUpdate(
        edit(''),
        const TextEditingValue(
          text: 'abc12',
          composing: TextRange(start: 0, end: 3),
        ),
      );
      expect(result, const TextEditingValue(text: '12'));
    });
    test('singleLineFormatter removes LF', () {
      expect(
        FilteringTextInputFormatter.singleLineFormatter
            .formatEditUpdate(edit(''), edit('ab\ncd'))
            .text,
        'abcd',
      );
    });
    test('function factory forwards complete values', () {
      final old = edit('old');
      final next = edit('new', composing: const TextRange(start: 0, end: 3));
      final formatter = TextInputFormatter.withFunction((a, b) {
        expect(identical(a, old), isTrue);
        expect(identical(b, next), isTrue);
        return b;
      });
      expect(formatter.formatEditUpdate(old, next), next);
    });
  });

  group('LengthLimitingTextInputFormatter', () {
    final enforced = LengthLimitingTextInputFormatter(
      5,
      maxLengthEnforcement: MaxLengthEnforcement.enforced,
    );
    test('accepts limit and truncates paste', () {
      expect(enforced.formatEditUpdate(edit(''), edit('12345')), edit('12345'));
      expect(
        enforced.formatEditUpdate(edit(''), edit('123456')),
        edit('12345'),
      );
    });
    test('at limit rejects middle insertion with original caret', () {
      final old = edit('12345', caret: 2);
      expect(enforced.formatEditUpdate(old, edit('129345', caret: 3)), old);
    });
    test('selection replacement is truncated instead of rejecting', () {
      final old = const TextEditingValue(
        text: '12345',
        selection: TextSelection(baseOffset: 1, extentOffset: 4),
      );
      expect(
        enforced.formatEditUpdate(old, edit('1abcd5', caret: 5)),
        edit('1abcd'),
      );
    });
    test('counts extended graphemes and keeps UTF-16 caret offsets', () {
      const prefix = '😀🇳🇬👨‍👩‍👧‍👦e\u0301é';
      final result = enforced.formatEditUpdate(edit(''), edit('${prefix}x'));
      expect(result.text, prefix);
      expect(result.selection.extentOffset, prefix.length);
    });
    test('none and no-limit values accept overflow and composition', () {
      final proposed = edit(
        '123456',
        composing: const TextRange(start: 0, end: 6),
      );
      for (final formatter in [
        LengthLimitingTextInputFormatter(null),
        LengthLimitingTextInputFormatter(-1),
        LengthLimitingTextInputFormatter(
          5,
          maxLengthEnforcement: MaxLengthEnforcement.none,
        ),
      ]) {
        expect(formatter.formatEditUpdate(edit('12345'), proposed), proposed);
      }
    });
    test('enforced clips composing range to retained text', () {
      expect(
        enforced.formatEditUpdate(
          edit('1'),
          edit('123456', composing: const TextRange(start: 1, end: 6)),
        ),
        edit('12345', composing: const TextRange(start: 1, end: 5)),
      );
    });
    test('defers overflow until composition ends', () {
      final formatter = LengthLimitingTextInputFormatter(
        5,
        maxLengthEnforcement: MaxLengthEnforcement.truncateAfterCompositionEnds,
      );
      final composing = edit(
        '123456',
        composing: const TextRange(start: 1, end: 6),
      );
      expect(formatter.formatEditUpdate(edit('1'), composing), composing);
      expect(
        formatter.formatEditUpdate(composing, edit('123456')),
        edit('12345'),
      );
      final full = edit('12345');
      expect(formatter.formatEditUpdate(full, composing), full);
    });
    test('invalid limits fail loudly', () {
      expect(() => LengthLimitingTextInputFormatter(0), throwsArgumentError);
      expect(() => LengthLimitingTextInputFormatter(-2), throwsArgumentError);
    });
  });
}
