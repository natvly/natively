import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  group('BoxConstraints', () {
    test('default constructor produces unconstrained bounds', () {
      const c = BoxConstraints();
      expect(c.minWidth, 0.0);
      expect(c.maxWidth, double.infinity);
      expect(c.minHeight, 0.0);
      expect(c.maxHeight, double.infinity);
      expect(c.hasBoundedWidth, isFalse);
      expect(c.hasBoundedHeight, isFalse);
      expect(c.hasTightWidth, isFalse);
      expect(c.hasTightHeight, isFalse);
      expect(c.isTight, isFalse);
      expect(c.isZero, isFalse);
      expect(c.isNormalized, isTrue);
    });

    test('tight constructor creates identical min and max', () {
      final c = BoxConstraints.tight(const Size(150.0, 75.0));
      expect(c.minWidth, 150.0);
      expect(c.maxWidth, 150.0);
      expect(c.minHeight, 75.0);
      expect(c.maxHeight, 75.0);
      expect(c.hasBoundedWidth, isTrue);
      expect(c.hasBoundedHeight, isTrue);
      expect(c.hasTightWidth, isTrue);
      expect(c.hasTightHeight, isTrue);
      expect(c.isTight, isTrue);
      expect(c.biggest, const Size(150.0, 75.0));
      expect(c.smallest, const Size(150.0, 75.0));
    });

    test('tightFor constructor supports partial tightness', () {
      const c1 = BoxConstraints.tightFor(width: 120.0);
      expect(c1.minWidth, 120.0);
      expect(c1.maxWidth, 120.0);
      expect(c1.minHeight, 0.0);
      expect(c1.maxHeight, double.infinity);
      expect(c1.hasTightWidth, isTrue);
      expect(c1.hasTightHeight, isFalse);
      expect(c1.isTight, isFalse);

      const c2 = BoxConstraints.tightFor(height: 80.0);
      expect(c2.minWidth, 0.0);
      expect(c2.maxWidth, double.infinity);
      expect(c2.minHeight, 80.0);
      expect(c2.maxHeight, 80.0);
      expect(c2.hasTightWidth, isFalse);
      expect(c2.hasTightHeight, isTrue);
      expect(c2.isTight, isFalse);

      const c3 = BoxConstraints.tightFor(width: 120.0, height: 80.0);
      expect(c3.isTight, isTrue);
    });

    test('loose constructor creates 0.0 min with bounded max', () {
      final c = BoxConstraints.loose(const Size(200.0, 100.0));
      expect(c.minWidth, 0.0);
      expect(c.maxWidth, 200.0);
      expect(c.minHeight, 0.0);
      expect(c.maxHeight, 100.0);
      expect(c.hasBoundedWidth, isTrue);
      expect(c.hasBoundedHeight, isTrue);
      expect(c.hasTightWidth, isFalse);
      expect(c.hasTightHeight, isFalse);
      expect(c.isTight, isFalse);
      expect(c.smallest, const Size(0.0, 0.0));
      expect(c.biggest, const Size(200.0, 100.0));
    });

    test('expand constructor', () {
      const c1 = BoxConstraints.expand();
      expect(c1.minWidth, double.infinity);
      expect(c1.maxWidth, double.infinity);
      expect(c1.minHeight, double.infinity);
      expect(c1.maxHeight, double.infinity);

      const c2 = BoxConstraints.expand(width: 300.0);
      expect(c2.minWidth, 300.0);
      expect(c2.maxWidth, 300.0);
      expect(c2.minHeight, double.infinity);
      expect(c2.maxHeight, double.infinity);
    });

    test('constrainWidth, constrainHeight, constrain(Size)', () {
      const c = BoxConstraints(
        minWidth: 50.0,
        maxWidth: 200.0,
        minHeight: 30.0,
        maxHeight: 150.0,
      );

      // Within range
      expect(c.constrainWidth(100.0), 100.0);
      expect(c.constrainHeight(80.0), 80.0);
      expect(c.constrain(const Size(100.0, 80.0)), const Size(100.0, 80.0));

      // Below min
      expect(c.constrainWidth(10.0), 50.0);
      expect(c.constrainHeight(5.0), 30.0);
      expect(c.constrain(const Size(10.0, 5.0)), const Size(50.0, 30.0));

      // Above max
      expect(c.constrainWidth(500.0), 200.0);
      expect(c.constrainHeight(400.0), 150.0);
      expect(c.constrain(const Size(500.0, 400.0)), const Size(200.0, 150.0));
    });

    test('loosen removes minima while preserving maxima', () {
      const c = BoxConstraints(
        minWidth: 50.0,
        maxWidth: 200.0,
        minHeight: 30.0,
        maxHeight: 150.0,
      );
      final loosened = c.loosen();
      expect(loosened.minWidth, 0.0);
      expect(loosened.maxWidth, 200.0);
      expect(loosened.minHeight, 0.0);
      expect(loosened.maxHeight, 150.0);
    });

    test('deflate applies insets correctly', () {
      const c = BoxConstraints(
        minWidth: 50.0,
        maxWidth: 200.0,
        minHeight: 40.0,
        maxHeight: 100.0,
      );
      const insets = EdgeInsets.fromLTRB(10.0, 5.0, 10.0, 15.0);
      // horizontal = 20, vertical = 20
      final deflated = c.deflate(insets);
      expect(deflated.minWidth, 30.0);
      expect(deflated.maxWidth, 180.0);
      expect(deflated.minHeight, 20.0);
      expect(deflated.maxHeight, 80.0);
    });

    test('deflate clamps minima to zero and preserves min <= max', () {
      const c = BoxConstraints(
        minWidth: 10.0,
        maxWidth: 20.0,
        minHeight: 10.0,
        maxHeight: 20.0,
      );
      const insets = EdgeInsets.all(30.0); // horizontal = 60, vertical = 60
      final deflated = c.deflate(insets);
      expect(deflated.minWidth, 0.0);
      expect(deflated.maxWidth, 0.0);
      expect(deflated.minHeight, 0.0);
      expect(deflated.maxHeight, 0.0);
      expect(deflated.isNormalized, isTrue);
    });

    test('enforce clamps within bounds', () {
      const outer = BoxConstraints(
        minWidth: 100.0,
        maxWidth: 300.0,
        minHeight: 50.0,
        maxHeight: 200.0,
      );
      const inner = BoxConstraints(
        minWidth: 20.0,
        maxWidth: 500.0,
        minHeight: 10.0,
        maxHeight: 400.0,
      );
      final enforced = inner.enforce(outer);
      expect(enforced.minWidth, 100.0);
      expect(enforced.maxWidth, 300.0);
      expect(enforced.minHeight, 50.0);
      expect(enforced.maxHeight, 200.0);
    });

    test('isZero correctly identifies 0x0 tight constraint', () {
      expect(BoxConstraints.tight(Size.zero).isZero, isTrue);
      expect(
        const BoxConstraints(
          minWidth: 0.0,
          maxWidth: 0.0,
          minHeight: 0.0,
          maxHeight: 0.0,
        ).isZero,
        isTrue,
      );
      expect(BoxConstraints.loose(Size.zero).isZero, isTrue);
      expect(const BoxConstraints().isZero, isFalse);
    });

    test('assertion failures on invalid constraints', () {
      expect(
        () => BoxConstraints(minWidth: -1.0),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BoxConstraints(minWidth: 50.0, maxWidth: 30.0),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BoxConstraints(minHeight: -5.0),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BoxConstraints(minHeight: 50.0, maxHeight: 40.0),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BoxConstraints(minWidth: double.nan),
        throwsA(isA<AssertionError>()),
      );
    });

    test('equality, hashCode, and toString', () {
      const c1 = BoxConstraints(minWidth: 10.0, maxWidth: 100.0);
      const c2 = BoxConstraints(minWidth: 10.0, maxWidth: 100.0);
      const c3 = BoxConstraints(minWidth: 20.0, maxWidth: 100.0);

      expect(c1, equals(c2));
      expect(c1.hashCode, equals(c2.hashCode));
      expect(c1, isNot(equals(c3)));
      expect(const BoxConstraints().toString(), 'BoxConstraints()');
      expect(
        BoxConstraints.tight(const Size(50.0, 50.0)).toString(),
        'BoxConstraints.tight(Size(50.0, 50.0))',
      );
    });
  });
}
