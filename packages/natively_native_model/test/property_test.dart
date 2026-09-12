import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  group('NativeValue', () {
    test('value equality across types', () {
      expect(
        const NativeValue.bool(true),
        equals(const NativeValue.bool(true)),
      );
      expect(
        const NativeValue.bool(true),
        isNot(equals(const NativeValue.bool(false))),
      );

      expect(const NativeValue.int(10), equals(const NativeValue.int(10)));
      expect(
        const NativeValue.int(10),
        isNot(equals(const NativeValue.int(20))),
      );

      expect(
        const NativeValue.double(3.14),
        equals(const NativeValue.double(3.14)),
      );
      expect(
        const NativeValue.double(3.14),
        isNot(equals(const NativeValue.double(2.71))),
      );

      expect(
        const NativeValue.string('hello'),
        equals(const NativeValue.string('hello')),
      );
      expect(
        const NativeValue.string('hello'),
        isNot(equals(const NativeValue.string('world'))),
      );

      expect(
        const NativeValue.rect(Rect.fromLTWH(0, 0, 10, 20)),
        equals(const NativeValue.rect(Rect.fromLTWH(0, 0, 10, 20))),
      );

      expect(
        const NativeValue.size(Size(100, 50)),
        equals(const NativeValue.size(Size(100, 50))),
      );

      expect(
        const NativeValue.color(0xFF00FF00),
        equals(const NativeValue.color(0xFF00FF00)),
      );

      expect(
        const NativeValue.nullValue(),
        equals(const NativeValue.nullValue()),
      );
      expect(const NativeValue.nullValue().isNull, isTrue);
      expect(const NativeValue.string('test').isNull, isFalse);
    });

    test('different types are not equal even with equivalent values', () {
      expect(
        const NativeValue.int(1),
        isNot(equals(const NativeValue.double(1.0))),
      );
      expect(
        const NativeValue.string('true'),
        isNot(equals(const NativeValue.bool(true))),
      );
    });
  });

  group('NativeProperty', () {
    test('equality and hashing', () {
      const p1 = NativeProperty('text', NativeValue.string('hello'));
      const p2 = NativeProperty('text', NativeValue.string('hello'));
      const p3 = NativeProperty('text', NativeValue.string('world'));
      const p4 = NativeProperty('color', NativeValue.string('hello'));

      expect(p1, equals(p2));
      expect(p1.hashCode, equals(p2.hashCode));
      expect(p1, isNot(equals(p3)));
      expect(p1, isNot(equals(p4)));
    });

    test('sorting by name enforces deterministic ordering', () {
      const pAlpha = NativeProperty('alpha', NativeValue.double(1.0));
      const pBeta = NativeProperty('beta', NativeValue.int(2));
      const pZeta = NativeProperty('zeta', NativeValue.bool(true));

      final list = [pZeta, pAlpha, pBeta]..sort();
      expect(list, equals([pAlpha, pBeta, pZeta]));
    });
  });
}
