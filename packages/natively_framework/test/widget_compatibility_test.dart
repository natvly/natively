// Tests for Widget and Key compatibility semantics in Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:test/test.dart';

import 'test_fixtures.dart';

class WidgetA extends Widget {
  const WidgetA({super.key});

  @override
  Element createElement() => TestLeafElement(this);
}

class WidgetB extends Widget {
  const WidgetB({super.key});

  @override
  Element createElement() => TestLeafElement(this);
}

class _CustomKey<T> extends ValueKey<T> {
  const _CustomKey(super.value);
}

void main() {
  group('Key semantics', () {
    test('ValueKey equality with same value and type', () {
      const key1 = ValueKey<int>(42);
      const key2 = ValueKey<int>(42);
      expect(key1, equals(key2));
      expect(key1.hashCode, equals(key2.hashCode));
    });

    test('ValueKey inequality with different values', () {
      const key1 = ValueKey<int>(42);
      const key2 = ValueKey<int>(43);
      expect(key1, isNot(equals(key2)));
    });

    test('ValueKey inequality with different value types', () {
      const key1 = ValueKey<int>(42);
      const key2 = ValueKey<String>('42');
      expect(key1, isNot(equals(key2)));
    });

    test('Key factory constructor creates ValueKey<String>', () {
      const key1 = Key('test_key');
      const key2 = ValueKey<String>('test_key');
      expect(key1, equals(key2));
      expect(key1.runtimeType, equals(key2.runtimeType));
    });

    test('ValueKey toString matches Flutter format', () {
      expect(const ValueKey<String>('abc').toString(), equals("[<'abc'>]"));
      expect(const ValueKey<int>(123).toString(), equals('[<123>]'));

      const customKey = _CustomKey<int>(123);
      expect(customKey.toString(), equals('[int <123>]'));
    });
  });

  group('Widget.canUpdate compatibility', () {
    test('same runtime type and same key are compatible', () {
      const key = Key('shared_key');
      const w1 = WidgetA(key: key);
      const w2 = WidgetA(key: key);
      expect(Widget.canUpdate(w1, w2), isTrue);
    });

    test('same runtime type and equivalent ValueKeys are compatible', () {
      const w1 = WidgetA(key: ValueKey<int>(1));
      const w2 = WidgetA(key: ValueKey<int>(1));
      expect(Widget.canUpdate(w1, w2), isTrue);
    });

    test('same runtime type with different keys are incompatible', () {
      const w1 = WidgetA(key: ValueKey<int>(1));
      const w2 = WidgetA(key: ValueKey<int>(2));
      expect(Widget.canUpdate(w1, w2), isFalse);
    });

    test('different runtime types with same key are incompatible', () {
      const key = Key('shared_key');
      const w1 = WidgetA(key: key);
      const w2 = WidgetB(key: key);
      expect(Widget.canUpdate(w1, w2), isFalse);
    });

    test('unkeyed widgets with same runtime type are compatible', () {
      const w1 = WidgetA();
      const w2 = WidgetA();
      expect(Widget.canUpdate(w1, w2), isTrue);
    });

    test('unkeyed widgets with different runtime types are incompatible', () {
      const w1 = WidgetA();
      const w2 = WidgetB();
      expect(Widget.canUpdate(w1, w2), isFalse);
    });

    test('keyed widget and unkeyed widget of same type are incompatible', () {
      const w1 = WidgetA(key: ValueKey<int>(1));
      const w2 = WidgetA();
      expect(Widget.canUpdate(w1, w2), isFalse);
      expect(Widget.canUpdate(w2, w1), isFalse);
    });
  });
}
