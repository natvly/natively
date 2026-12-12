import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

void main() {
  group('TextRange', () {
    test('constructors and basic getters', () {
      const range = TextRange(start: 2, end: 5);
      expect(range.start, 2);
      expect(range.end, 5);
      expect(range.isValid, isTrue);
      expect(range.isCollapsed, isFalse);
      expect(range.isNormalized, isTrue);

      const collapsed = TextRange.collapsed(4);
      expect(collapsed.start, 4);
      expect(collapsed.end, 4);
      expect(collapsed.isValid, isTrue);
      expect(collapsed.isCollapsed, isTrue);
      expect(collapsed.isNormalized, isTrue);

      expect(TextRange.empty.isValid, isFalse);
      expect(TextRange.empty.isCollapsed, isTrue);
    });

    test('text slicing helpers', () {
      const range = TextRange(start: 2, end: 7);
      const text = '0123456789';
      expect(range.textBefore(text), '01');
      expect(range.textInside(text), '23456');
      expect(range.textAfter(text), '789');
    });

    test('equality and hash code', () {
      const r1 = TextRange(start: 1, end: 3);
      const r2 = TextRange(start: 1, end: 3);
      const r3 = TextRange(start: 1, end: 4);
      expect(r1, equals(r2));
      expect(r1.hashCode, equals(r2.hashCode));
      expect(r1, isNot(equals(r3)));
    });
  });

  group('TextSelection', () {
    test('collapsed selection and caret representation', () {
      const sel = TextSelection.collapsed(offset: 5);
      expect(sel.baseOffset, 5);
      expect(sel.extentOffset, 5);
      expect(sel.isCollapsed, isTrue);
      expect(sel.start, 5);
      expect(sel.end, 5);
      expect(sel.base.offset, 5);
      expect(sel.extent.offset, 5);
    });

    test('TextPosition accepts Flutter invalid-selection sentinel offset', () {
      const position = TextPosition(offset: -1);
      expect(position.offset, -1);
      expect(position.affinity, TextAffinity.downstream);
    });

    test('directional selection', () {
      const forward = TextSelection(baseOffset: 2, extentOffset: 8);
      expect(forward.start, 2);
      expect(forward.end, 8);
      expect(forward.base.affinity, TextAffinity.downstream);
      expect(forward.extent.affinity, TextAffinity.upstream);

      const reverse = TextSelection(baseOffset: 8, extentOffset: 2);
      expect(reverse.start, 2);
      expect(reverse.end, 8);
      expect(reverse.base.affinity, TextAffinity.upstream);
      expect(reverse.extent.affinity, TextAffinity.downstream);
    });

    test('expandTo and extendTo', () {
      const sel = TextSelection(baseOffset: 3, extentOffset: 6);
      final expanded = sel.expandTo(const TextPosition(offset: 8));
      expect(expanded.baseOffset, 3);
      expect(expanded.extentOffset, 8);

      final extended = sel.extendTo(const TextPosition(offset: 1));
      expect(extended.baseOffset, 3);
      expect(extended.extentOffset, 1);
    });
  });

  group('TextEditingValue', () {
    test('default and empty value', () {
      const value = TextEditingValue();
      expect(value.text, '');
      expect(value.selection.isValid, isFalse);
      expect(value.composing.isValid, isFalse);
      expect(value.isComposingRangeValid, isFalse);
      expect(TextEditingValue.empty, equals(value));
    });

    test('valid composing range query', () {
      const valid = TextEditingValue(
        text: 'hello',
        composing: TextRange(start: 1, end: 4),
      );
      expect(valid.isComposingRangeValid, isTrue);

      const outOfBounds = TextEditingValue(
        text: 'hello',
        composing: TextRange(start: 1, end: 10),
      );
      expect(outOfBounds.isComposingRangeValid, isFalse);
    });

    test('replaced updates text and offsets', () {
      const val = TextEditingValue(
        text: 'Hello World',
        selection: TextSelection(baseOffset: 6, extentOffset: 11),
        composing: TextRange(start: 6, end: 11),
      );

      final replaced = val.replaced(const TextRange(start: 0, end: 5), 'Hi');
      expect(replaced.text, 'Hi World');
      expect(replaced.selection.baseOffset, 3);
      expect(replaced.selection.extentOffset, 8);
      expect(replaced.composing.start, 3);
      expect(replaced.composing.end, 8);
    });

    test('replaced matches Flutter selection metadata reset semantics', () {
      const value = TextEditingValue(
        text: 'abcdef',
        selection: TextSelection(
          baseOffset: 4,
          extentOffset: 6,
          affinity: TextAffinity.upstream,
          isDirectional: true,
        ),
      );

      final replaced = value.replaced(const TextRange(start: 0, end: 1), 'XYZ');

      expect(replaced.selection.baseOffset, 6);
      expect(replaced.selection.extentOffset, 8);
      expect(replaced.selection.affinity, TextAffinity.downstream);
      expect(replaced.selection.isDirectional, isFalse);
    });
  });

  group('ChangeNotifier and ValueNotifier', () {
    test(
      'a failed listener reports its cause and later listeners still run',
      () {
        final notifier = ValueNotifier<int>(0);
        final error = StateError('reject this notification');
        final stack = StackTrace.current;
        final reports = <FrameworkErrorDetails>[];
        final values = <int>[];
        setFrameworkErrorObserver(reports.add);
        addTearDown(() => setFrameworkErrorObserver(null));
        notifier.addListener(() => Error.throwWithStackTrace(error, stack));
        notifier.addListener(() => values.add(notifier.value));

        notifier.value = 1;

        expect(values, [1]);
        expect(reports.single.exception, same(error));
        expect(reports.single.stack, same(stack));
        expect(reports.single.context, contains('ValueNotifier<int>'));
      },
    );

    test('duplicate listener registrations require matching removals', () {
      final notifier = ChangeNotifier();
      var count = 0;
      void listener() => count++;

      notifier.addListener(listener);
      notifier.addListener(listener);
      notifier.notifyListeners();
      expect(count, 2);

      notifier.removeListener(listener);
      notifier.notifyListeners();
      expect(count, 3);

      notifier.removeListener(listener);
      notifier.notifyListeners();
      expect(count, 3);
    });

    test('notifies listeners on value change', () {
      final notifier = ValueNotifier<int>(0);
      var count = 0;
      notifier.addListener(() => count++);

      notifier.value = 1;
      expect(count, 1);

      // Same value does not notify
      notifier.value = 1;
      expect(count, 1);

      notifier.value = 2;
      expect(count, 2);

      notifier.dispose();
      expect(notifier.isDisposed, isTrue);
      expect(() => notifier.addListener(() {}), throwsStateError);
      expect(() => notifier.value = 3, throwsStateError);
    });
  });
}
