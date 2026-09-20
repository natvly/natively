import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Curve and Cubic', () {
    test('Curve.transform boundary guarantees', () {
      final curve = Curves.ease;
      expect(curve.transform(0.0), equals(0.0));
      expect(curve.transform(1.0), equals(1.0));
      expect(curve.transform(0.5), inInclusiveRange(0.0, 1.0));
    });

    test('Linear curve', () {
      const linear = Curves.linear;
      expect(linear.transform(0.0), equals(0.0));
      expect(linear.transform(0.25), equals(0.25));
      expect(linear.transform(0.5), equals(0.5));
      expect(linear.transform(1.0), equals(1.0));
      expect(linear.toString(), equals('_LinearCurve'));
    });

    test('Cubic properties and toString', () {
      const cubic = Cubic(0.25, 0.1, 0.25, 1.0);
      expect(cubic.a, equals(0.25));
      expect(cubic.b, equals(0.1));
      expect(cubic.c, equals(0.25));
      expect(cubic.d, equals(1.0));
      expect(cubic.toString(), equals('Cubic(0.25, 0.1, 0.25, 1.0)'));
    });

    test('Cubic equality and hashCode', () {
      const c1 = Cubic(0.25, 0.1, 0.25, 1.0);
      const c2 = Cubic(0.25, 0.1, 0.25, 1.0);
      const c3 = Cubic(0.42, 0.0, 1.0, 1.0);

      expect(c1, equals(c2));
      expect(c1.hashCode, equals(c2.hashCode));
      expect(c1, isNot(equals(c3)));
    });

    test('Curves constants match Cubic definitions', () {
      expect(Curves.linear, isA<Curve>());
      expect(Curves.ease, isA<Cubic>());
      expect(Curves.easeIn, isA<Cubic>());
      expect(Curves.easeOut, isA<Cubic>());
      expect(Curves.easeInOut, isA<Cubic>());

      expect(Curves.ease, equals(const Cubic(0.25, 0.1, 0.25, 1.0)));
      expect(Curves.easeIn, equals(const Cubic(0.42, 0.0, 1.0, 1.0)));
      expect(Curves.easeOut, equals(const Cubic(0.0, 0.0, 0.58, 1.0)));
      expect(Curves.easeInOut, equals(const Cubic(0.42, 0.0, 0.58, 1.0)));
    });

    test('curveToWireId maps supported curves to canonical wire IDs', () {
      expect(curveToWireId(Curves.linear), equals(0));
      expect(curveToWireId(Curves.ease), equals(1));
      expect(curveToWireId(Curves.easeIn), equals(2));
      expect(curveToWireId(Curves.easeOut), equals(3));
      expect(curveToWireId(Curves.easeInOut), equals(4));

      // Matches by value equality for equivalent Cubic instance
      expect(curveToWireId(const Cubic(0.25, 0.1, 0.25, 1.0)), equals(1));
    });

    test('curveToWireId rejects unsupported curves with ArgumentError', () {
      const customCubic = Cubic(0.1, 0.2, 0.3, 0.4);
      expect(() => curveToWireId(customCubic), throwsA(isA<ArgumentError>()));
    });

    test('curveFromWireId maps valid IDs to Curves instances', () {
      expect(curveFromWireId(0), equals(Curves.linear));
      expect(curveFromWireId(1), equals(Curves.ease));
      expect(curveFromWireId(2), equals(Curves.easeIn));
      expect(curveFromWireId(3), equals(Curves.easeOut));
      expect(curveFromWireId(4), equals(Curves.easeInOut));

      expect(() => curveFromWireId(5), throwsA(isA<ArgumentError>()));
      expect(() => curveFromWireId(-1), throwsA(isA<ArgumentError>()));
    });
  });
}
