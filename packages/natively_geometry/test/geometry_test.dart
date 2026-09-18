import 'dart:math' as math;

import 'package:natively_geometry/natively_geometry.dart';
import 'package:test/test.dart';

void main() {
  group('Size', () {
    test('construction and basic properties', () {
      const s = Size(100.0, 50.0);
      expect(s.width, 100.0);
      expect(s.height, 50.0);
      expect(s.aspectRatio, 2.0);
      expect(s.isEmpty, isFalse);
      expect(s.isFinite, isTrue);
      expect(s.isInfinite, isFalse);
      expect(s.shortestSide, 50.0);
      expect(s.longestSide, 100.0);
      const origin = Offset(10.0, 20.0);
      expect(s.topLeft(origin), origin);
      expect(s.topRight(origin), const Offset(110.0, 20.0));
      expect(s.bottomLeft(origin), const Offset(10.0, 70.0));
      expect(s.bottomRight(origin), const Offset(110.0, 70.0));
      expect(s.center(origin), const Offset(60.0, 45.0));
    });

    test('named constructors and constants', () {
      expect(const Size.square(40.0), const Size(40.0, 40.0));
      expect(const Size.fromWidth(60.0), const Size(60.0, double.infinity));
      expect(const Size.fromHeight(80.0), const Size(double.infinity, 80.0));
      expect(const Size.fromRadius(25.0), const Size(50.0, 50.0));
      expect(Size.zero, const Size(0.0, 0.0));
      expect(Size.infinite, const Size(double.infinity, double.infinity));
      expect(Size.zero.isEmpty, isTrue);
      expect(const Size(-5.0, 10.0).isEmpty, isTrue);
      expect(Size.infinite.isInfinite, isTrue);
      expect(Size.infinite.isFinite, isFalse);
      expect(Size.zero.aspectRatio, 0.0);
      expect(const Size(1.0, 0.0).aspectRatio, double.infinity);
      expect(const Size(-1.0, 0.0).aspectRatio, double.negativeInfinity);
      expect(const Size(double.negativeInfinity, 10.0).isInfinite, isFalse);
    });

    test('arithmetic operators', () {
      const s = Size(100.0, 50.0);
      const o = Offset(10.0, 20.0);

      expect(s + o, const Size(110.0, 70.0));
      expect(s - o, const Size(90.0, 30.0));
      expect(s - const Size(40.0, 10.0), const Offset(60.0, 40.0));
      expect(() => s - 42, throwsArgumentError);

      expect(s * 2.0, const Size(200.0, 100.0));
      expect(s / 2.0, const Size(50.0, 25.0));
      expect(s ~/ 3.0, const Size(33.0, 16.0));
      expect(s % 30.0, const Size(10.0, 20.0));
    });

    test('contains', () {
      const s = Size(100.0, 50.0);
      expect(s.contains(const Offset(0.0, 0.0)), isTrue);
      expect(s.contains(const Offset(99.9, 49.9)), isTrue);
      expect(s.contains(const Offset(100.0, 25.0)), isFalse);
      expect(s.contains(const Offset(50.0, 50.0)), isFalse);
      expect(s.contains(const Offset(-1.0, 25.0)), isFalse);
    });

    test('equality and hashCode', () {
      const s1 = Size(100.0, 50.0);
      const s2 = Size(100.0, 50.0);
      const s3 = Size(100.0, 51.0);

      expect(s1, equals(s2));
      expect(s1.hashCode, equals(s2.hashCode));
      expect(s1, isNot(equals(s3)));
      expect(s1.toString(), 'Size(100.0, 50.0)');
    });
  });

  group('Offset', () {
    test('construction and basic properties', () {
      const o = Offset(3.0, 4.0);
      expect(o.dx, 3.0);
      expect(o.dy, 4.0);
      expect(o.distance, 5.0);
      expect(o.distanceSquared, 25.0);
      expect(o.direction, closeTo(math.atan2(4.0, 3.0), 1e-9));
      expect(o.isFinite, isTrue);
      expect(o.isInfinite, isFalse);
    });

    test('constants', () {
      expect(Offset.zero, const Offset(0.0, 0.0));
      expect(Offset.infinite, const Offset(double.infinity, double.infinity));
      expect(Offset.infinite.isInfinite, isTrue);
      expect(Offset.infinite.isFinite, isFalse);
      expect(const Offset(double.negativeInfinity, 0.0).isInfinite, isFalse);
    });

    test('operators and methods', () {
      const o1 = Offset(10.0, 20.0);
      const o2 = Offset(4.0, 5.0);

      expect(-o1, const Offset(-10.0, -20.0));
      expect(o1 + o2, const Offset(14.0, 25.0));
      expect(o1 - o2, const Offset(6.0, 15.0));
      expect(o1 * 2.0, const Offset(20.0, 40.0));
      expect(o1 / 2.0, const Offset(5.0, 10.0));
      expect(o1 ~/ 3.0, const Offset(3.0, 6.0));
      expect(o1 % 6.0, const Offset(4.0, 2.0));

      expect(o1.scale(2.0, 3.0), const Offset(20.0, 60.0));
      expect(o1.translate(5.0, -5.0), const Offset(15.0, 15.0));

      final rect = o1 & const Size(100.0, 50.0);
      expect(rect, const Rect.fromLTWH(10.0, 20.0, 100.0, 50.0));
    });

    test('equality and hashCode', () {
      const o1 = Offset(10.0, 20.0);
      const o2 = Offset(10.0, 20.0);
      const o3 = Offset(10.0, 21.0);

      expect(o1, equals(o2));
      expect(o1.hashCode, equals(o2.hashCode));
      expect(o1, isNot(equals(o3)));
      expect(o1.toString(), 'Offset(10.0, 20.0)');
    });
  });

  group('Rect', () {
    test('constructors and properties', () {
      const r1 = Rect.fromLTRB(10.0, 20.0, 110.0, 70.0);
      expect(r1.left, 10.0);
      expect(r1.top, 20.0);
      expect(r1.right, 110.0);
      expect(r1.bottom, 70.0);
      expect(r1.width, 100.0);
      expect(r1.height, 50.0);
      expect(r1.size, const Size(100.0, 50.0));
      expect(r1.isEmpty, isFalse);
      expect(r1.isFinite, isTrue);
      expect(r1.isInfinite, isFalse);
      expect(r1.shortestSide, 50.0);
      expect(r1.longestSide, 100.0);

      const r2 = Rect.fromLTWH(10.0, 20.0, 100.0, 50.0);
      expect(r2, equals(r1));

      final rCircle = Rect.fromCircle(
        center: const Offset(50.0, 50.0),
        radius: 20.0,
      );
      expect(rCircle, const Rect.fromLTRB(30.0, 30.0, 70.0, 70.0));

      final rCenter = Rect.fromCenter(
        center: const Offset(50.0, 50.0),
        width: 60.0,
        height: 40.0,
      );
      expect(rCenter, const Rect.fromLTRB(20.0, 30.0, 80.0, 70.0));

      final rPoints = Rect.fromPoints(
        const Offset(100.0, 50.0),
        const Offset(10.0, 20.0),
      );
      expect(rPoints, const Rect.fromLTRB(10.0, 20.0, 100.0, 50.0));

      expect(Rect.zero, const Rect.fromLTRB(0.0, 0.0, 0.0, 0.0));
      expect(Rect.zero.isEmpty, isTrue);
      expect(
        const Rect.fromLTRB(
          double.negativeInfinity,
          -10.0,
          -1.0,
          10.0,
        ).isInfinite,
        isFalse,
      );
    });

    test('points along edges', () {
      const r = Rect.fromLTWH(10.0, 20.0, 100.0, 60.0);
      expect(r.topLeft, const Offset(10.0, 20.0));
      expect(r.topCenter, const Offset(60.0, 20.0));
      expect(r.topRight, const Offset(110.0, 20.0));
      expect(r.centerLeft, const Offset(10.0, 50.0));
      expect(r.center, const Offset(60.0, 50.0));
      expect(r.centerRight, const Offset(110.0, 50.0));
      expect(r.bottomLeft, const Offset(10.0, 80.0));
      expect(r.bottomCenter, const Offset(60.0, 80.0));
      expect(r.bottomRight, const Offset(110.0, 80.0));
    });

    test('geometry operations', () {
      const r = Rect.fromLTWH(10.0, 20.0, 100.0, 50.0);

      expect(r.contains(const Offset(50.0, 30.0)), isTrue);
      expect(r.contains(const Offset(10.0, 20.0)), isTrue);
      expect(r.contains(const Offset(110.0, 70.0)), isFalse);

      expect(
        r.shift(const Offset(5.0, -5.0)),
        const Rect.fromLTWH(15.0, 15.0, 100.0, 50.0),
      );
      expect(
        r.translate(5.0, -5.0),
        const Rect.fromLTWH(15.0, 15.0, 100.0, 50.0),
      );

      expect(r.inflate(10.0), const Rect.fromLTRB(0.0, 10.0, 120.0, 80.0));
      expect(r.deflate(10.0), const Rect.fromLTRB(20.0, 30.0, 100.0, 60.0));

      const other = Rect.fromLTWH(50.0, 40.0, 100.0, 50.0);
      expect(r.overlaps(other), isTrue);
      expect(r.intersect(other), const Rect.fromLTRB(50.0, 40.0, 110.0, 70.0));
      expect(
        r.expandToInclude(other),
        const Rect.fromLTRB(10.0, 20.0, 150.0, 90.0),
      );
    });

    test('equality and toString', () {
      const r1 = Rect.fromLTWH(10.0, 20.0, 100.0, 50.0);
      const r2 = Rect.fromLTRB(10.0, 20.0, 110.0, 70.0);
      expect(r1, equals(r2));
      expect(r1.hashCode, equals(r2.hashCode));
      expect(r1.toString(), 'Rect.fromLTRB(10.0, 20.0, 110.0, 70.0)');
    });
  });

  group('EdgeInsets', () {
    test('constructors and properties', () {
      const e1 = EdgeInsets.fromLTRB(5.0, 10.0, 15.0, 20.0);
      expect(e1.left, 5.0);
      expect(e1.top, 10.0);
      expect(e1.right, 15.0);
      expect(e1.bottom, 20.0);
      expect(e1.horizontal, 20.0);
      expect(e1.vertical, 30.0);
      expect(e1.isNonNegative, isTrue);
      expect(e1.topLeft, const Offset(5.0, 10.0));
      expect(e1.bottomRight, const Offset(15.0, 20.0));
      expect(e1.collapsedSize, const Size(20.0, 30.0));

      expect(
        const EdgeInsets.all(12.0),
        const EdgeInsets.fromLTRB(12.0, 12.0, 12.0, 12.0),
      );
      expect(
        const EdgeInsets.symmetric(horizontal: 10.0, vertical: 5.0),
        const EdgeInsets.fromLTRB(10.0, 5.0, 10.0, 5.0),
      );
      expect(
        const EdgeInsets.only(left: 8.0, bottom: 4.0),
        const EdgeInsets.fromLTRB(8.0, 0.0, 0.0, 4.0),
      );
      expect(EdgeInsets.zero, const EdgeInsets.fromLTRB(0.0, 0.0, 0.0, 0.0));
    });

    test('deflate and inflate', () {
      const e = EdgeInsets.fromLTRB(5.0, 10.0, 15.0, 20.0);
      const s = Size(100.0, 80.0);
      expect(e.deflateSize(s), const Size(80.0, 50.0));
      expect(e.inflateSize(s), const Size(120.0, 110.0));

      const r = Rect.fromLTWH(0.0, 0.0, 100.0, 80.0);
      expect(e.deflateRect(r), const Rect.fromLTRB(5.0, 10.0, 85.0, 60.0));
      expect(e.inflateRect(r), const Rect.fromLTRB(-5.0, -10.0, 115.0, 100.0));
    });

    test('arithmetic operators', () {
      const e1 = EdgeInsets.fromLTRB(2.0, 4.0, 6.0, 8.0);
      const e2 = EdgeInsets.fromLTRB(1.0, 2.0, 3.0, 4.0);

      expect(-e1, const EdgeInsets.fromLTRB(-2.0, -4.0, -6.0, -8.0));
      expect(e1 + e2, const EdgeInsets.fromLTRB(3.0, 6.0, 9.0, 12.0));
      expect(e1 - e2, const EdgeInsets.fromLTRB(1.0, 2.0, 3.0, 4.0));
      expect(e1 * 2.0, const EdgeInsets.fromLTRB(4.0, 8.0, 12.0, 16.0));
      expect(e1 / 2.0, const EdgeInsets.fromLTRB(1.0, 2.0, 3.0, 4.0));
      expect(e1 ~/ 3.0, const EdgeInsets.fromLTRB(0.0, 1.0, 2.0, 2.0));
      expect(e1 % 3.0, const EdgeInsets.fromLTRB(2.0, 1.0, 0.0, 2.0));
    });

    test('copyWith, equality, and toString', () {
      const e = EdgeInsets.fromLTRB(5.0, 10.0, 15.0, 20.0);
      expect(
        e.copyWith(left: 2.0, bottom: 8.0),
        const EdgeInsets.fromLTRB(2.0, 10.0, 15.0, 8.0),
      );
      expect(EdgeInsets.zero.toString(), 'EdgeInsets.zero');
      expect(const EdgeInsets.all(5.0).toString(), 'EdgeInsets.all(5.0)');
      expect(
        const EdgeInsets.symmetric(horizontal: 10.0, vertical: 20.0).toString(),
        'EdgeInsets.symmetric(horizontal: 10.0, vertical: 20.0)',
      );
      expect(e.toString(), 'EdgeInsets.fromLTRB(5.0, 10.0, 15.0, 20.0)');
    });
  });

  group('Alignment', () {
    test('constants and properties', () {
      expect(Alignment.topLeft, const Alignment(-1.0, -1.0));
      expect(Alignment.topCenter, const Alignment(0.0, -1.0));
      expect(Alignment.topRight, const Alignment(1.0, -1.0));
      expect(Alignment.centerLeft, const Alignment(-1.0, 0.0));
      expect(Alignment.center, const Alignment(0.0, 0.0));
      expect(Alignment.centerRight, const Alignment(1.0, 0.0));
      expect(Alignment.bottomLeft, const Alignment(-1.0, 1.0));
      expect(Alignment.bottomCenter, const Alignment(0.0, 1.0));
      expect(Alignment.bottomRight, const Alignment(1.0, 1.0));
    });

    test('alongOffset and alongSize', () {
      const diff = Offset(100.0, 60.0);
      expect(Alignment.center.alongOffset(diff), const Offset(50.0, 30.0));
      expect(Alignment.topLeft.alongOffset(diff), const Offset(0.0, 0.0));
      expect(
        Alignment.bottomRight.alongOffset(diff),
        const Offset(100.0, 60.0),
      );

      const size = Size(100.0, 60.0);
      expect(Alignment.center.alongSize(size), const Offset(50.0, 30.0));
      expect(Alignment.topLeft.alongSize(size), const Offset(0.0, 0.0));
      expect(Alignment.bottomRight.alongSize(size), const Offset(100.0, 60.0));
    });

    test('inscribe', () {
      const parentRect = Rect.fromLTWH(0.0, 0.0, 200.0, 100.0);
      const childSize = Size(50.0, 20.0);

      expect(
        Alignment.center.inscribe(childSize, parentRect),
        const Rect.fromLTWH(75.0, 40.0, 50.0, 20.0),
      );
      expect(
        Alignment.topLeft.inscribe(childSize, parentRect),
        const Rect.fromLTWH(0.0, 0.0, 50.0, 20.0),
      );
      expect(
        Alignment.bottomRight.inscribe(childSize, parentRect),
        const Rect.fromLTWH(150.0, 80.0, 50.0, 20.0),
      );
    });

    test('operators, equality, and toString', () {
      const a1 = Alignment(0.5, 0.25);
      const a2 = Alignment(0.25, 0.125);

      expect(-a1, const Alignment(-0.5, -0.25));
      expect(a1 + a2, const Alignment(0.75, 0.375));
      expect(a1 - a2, const Alignment(0.25, 0.125));
      expect(a1 * 2.0, const Alignment(1.0, 0.5));
      expect(a1 / 2.0, const Alignment(0.25, 0.125));

      expect(Alignment.center.toString(), 'Alignment.center');
      expect(Alignment.topLeft.toString(), 'Alignment.topLeft');
      expect(const Alignment(0.5, 0.2).toString(), 'Alignment(0.5, 0.2)');
    });
  });

  group('Radius', () {
    test('construction and properties', () {
      const r1 = Radius.circular(12.0);
      expect(r1.x, 12.0);
      expect(r1.y, 12.0);

      const r2 = Radius.elliptical(8.0, 16.0);
      expect(r2.x, 8.0);
      expect(r2.y, 16.0);

      expect(Radius.zero, const Radius.circular(0.0));
    });

    test('arithmetic and lerp', () {
      const r1 = Radius.elliptical(10.0, 20.0);
      const r2 = Radius.elliptical(4.0, 5.0);

      expect(-r1, const Radius.elliptical(-10.0, -20.0));
      expect(r1 + r2, const Radius.elliptical(14.0, 25.0));
      expect(r1 - r2, const Radius.elliptical(6.0, 15.0));
      expect(r1 * 2.0, const Radius.elliptical(20.0, 40.0));
      expect(r1 / 2.0, const Radius.elliptical(5.0, 10.0));
      expect(r1 ~/ 3.0, const Radius.elliptical(3.0, 6.0));
      expect(r1 % 7.0, const Radius.elliptical(3.0, 6.0));

      expect(Radius.lerp(null, null, 0.5), isNull);
      expect(
        Radius.lerp(null, const Radius.circular(10.0), 0.5),
        const Radius.circular(5.0),
      );
      expect(
        Radius.lerp(const Radius.circular(10.0), null, 0.5),
        const Radius.circular(5.0),
      );
      expect(
        Radius.lerp(
          const Radius.circular(10.0),
          const Radius.circular(20.0),
          0.5,
        ),
        const Radius.circular(15.0),
      );
    });

    test('equality and toString', () {
      expect(const Radius.circular(10.0), const Radius.elliptical(10.0, 10.0));
      expect(
        const Radius.circular(10.0).hashCode,
        const Radius.elliptical(10.0, 10.0).hashCode,
      );
      expect(const Radius.circular(10.0).toString(), 'Radius.circular(10.0)');
      expect(
        const Radius.elliptical(10.0, 20.0).toString(),
        'Radius.elliptical(10.0, 20.0)',
      );
    });
  });

  group('BorderRadius', () {
    test('constructors and properties', () {
      final brAll = BorderRadius.circular(16.0);
      expect(brAll.topLeft, const Radius.circular(16.0));
      expect(brAll.topRight, const Radius.circular(16.0));
      expect(brAll.bottomLeft, const Radius.circular(16.0));
      expect(brAll.bottomRight, const Radius.circular(16.0));
      expect(brAll.isUniform, isTrue);
      expect(brAll.isZero, isFalse);

      expect(BorderRadius.zero.isZero, isTrue);

      const brVert = BorderRadius.vertical(
        top: Radius.circular(8.0),
        bottom: Radius.circular(4.0),
      );
      expect(brVert.topLeft, const Radius.circular(8.0));
      expect(brVert.topRight, const Radius.circular(8.0));
      expect(brVert.bottomLeft, const Radius.circular(4.0));
      expect(brVert.bottomRight, const Radius.circular(4.0));

      const brHoriz = BorderRadius.horizontal(
        left: Radius.circular(10.0),
        right: Radius.circular(5.0),
      );
      expect(brHoriz.topLeft, const Radius.circular(10.0));
      expect(brHoriz.bottomLeft, const Radius.circular(10.0));
      expect(brHoriz.topRight, const Radius.circular(5.0));
      expect(brHoriz.bottomRight, const Radius.circular(5.0));
    });

    test('arithmetic and lerp', () {
      final b1 = BorderRadius.circular(10.0);
      final b2 = BorderRadius.circular(5.0);

      expect(-b1, BorderRadius.circular(-10.0));
      expect(b1 + b2, BorderRadius.circular(15.0));
      expect(b1 - b2, BorderRadius.circular(5.0));
      expect(b1 * 2.0, BorderRadius.circular(20.0));
      expect(b1 / 2.0, BorderRadius.circular(5.0));

      expect(BorderRadius.lerp(null, null, 0.5), isNull);
      expect(
        BorderRadius.lerp(null, BorderRadius.circular(10.0), 0.5),
        BorderRadius.circular(5.0),
      );
      expect(
        BorderRadius.lerp(BorderRadius.circular(10.0), null, 0.5),
        BorderRadius.circular(5.0),
      );
      expect(
        BorderRadius.lerp(
          BorderRadius.circular(10.0),
          BorderRadius.circular(20.0),
          0.5,
        ),
        BorderRadius.circular(15.0),
      );
    });
  });

  group('Matrix4', () {
    test('identity and constructors', () {
      final id = Matrix4.identity();
      expect(id.isIdentity(), isTrue);

      final trans = Matrix4.translationValues(10.0, 20.0, 30.0);
      expect(trans.isIdentity(), isFalse);
      expect(trans.storage[12], 10.0);
      expect(trans.storage[13], 20.0);
      expect(trans.storage[14], 30.0);

      final scale = Matrix4.diagonal3Values(2.0, 3.0, 4.0);
      expect(scale.storage[0], 2.0);
      expect(scale.storage[5], 3.0);
      expect(scale.storage[10], 4.0);
      expect(scale.storage[15], 1.0);
    });

    test('translate, scale, rotateZ, and map point', () {
      final m = Matrix4.identity();
      m.translate(10.0, 20.0);
      expect(m.map(const Offset(5.0, 5.0)), const Offset(15.0, 25.0));

      final scaleM = Matrix4.identity()..scale(2.0, 3.0);
      expect(scaleM.map(const Offset(4.0, 5.0)), const Offset(8.0, 15.0));

      final rotM = Matrix4.rotationZ(math.pi / 2.0);
      final mapped = rotM.map(const Offset(1.0, 0.0));
      expect(mapped.dx, closeTo(0.0, 1e-10));
      expect(mapped.dy, closeTo(1.0, 1e-10));
    });

    test('multiplication', () {
      final t = Matrix4.translationValues(10.0, 20.0, 0.0);
      final s = Matrix4.diagonal3Values(2.0, 2.0, 1.0);
      final combined = t * s; // translation applied, then scale
      final p = combined.map(const Offset(5.0, 5.0));
      // (5 * 2) + 10 = 20, (5 * 2) + 20 = 30
      expect(p, const Offset(20.0, 30.0));
    });
  });
}
