// Directional geometry tests for Natively geometry.

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_geometry/natively_geometry.dart';
import 'package:test/test.dart';

void main() {
  group('EdgeInsetsDirectional', () {
    test('construction and basic properties', () {
      const insets = EdgeInsetsDirectional.fromSTEB(10.0, 20.0, 30.0, 40.0);
      expect(insets.start, equals(10.0));
      expect(insets.top, equals(20.0));
      expect(insets.end, equals(30.0));
      expect(insets.bottom, equals(40.0));
      expect(insets.horizontal, equals(40.0));
      expect(insets.vertical, equals(60.0));
      expect(insets.isNonNegative, isTrue);

      const all = EdgeInsetsDirectional.all(15.0);
      expect(all.start, equals(15.0));
      expect(all.top, equals(15.0));
      expect(all.end, equals(15.0));
      expect(all.bottom, equals(15.0));

      const sym = EdgeInsetsDirectional.symmetric(
        horizontal: 12.0,
        vertical: 8.0,
      );
      expect(sym.start, equals(12.0));
      expect(sym.end, equals(12.0));
      expect(sym.top, equals(8.0));
      expect(sym.bottom, equals(8.0));

      expect(EdgeInsetsDirectional.zero.horizontal, equals(0.0));
      expect(EdgeInsetsDirectional.zero.vertical, equals(0.0));
    });

    test('resolves correctly in LTR and RTL', () {
      const insets = EdgeInsetsDirectional.only(
        start: 16.0,
        top: 8.0,
        end: 24.0,
        bottom: 12.0,
      );

      final ltr = insets.resolve(TextDirection.ltr);
      expect(ltr.left, equals(16.0));
      expect(ltr.top, equals(8.0));
      expect(ltr.right, equals(24.0));
      expect(ltr.bottom, equals(12.0));

      final rtl = insets.resolve(TextDirection.rtl);
      expect(rtl.left, equals(24.0));
      expect(rtl.top, equals(8.0));
      expect(rtl.right, equals(16.0));
      expect(rtl.bottom, equals(12.0));
    });

    test('resolve(null) throws AssertionError without defaulting to LTR', () {
      const insets = EdgeInsetsDirectional.only(start: 10.0, end: 20.0);
      expect(() => insets.resolve(null), throwsA(isA<AssertionError>()));
    });

    test('operators and copyWith', () {
      const a = EdgeInsetsDirectional.fromSTEB(1.0, 2.0, 3.0, 4.0);
      const b = EdgeInsetsDirectional.fromSTEB(5.0, 6.0, 7.0, 8.0);

      expect(
        a + b,
        equals(const EdgeInsetsDirectional.fromSTEB(6.0, 8.0, 10.0, 12.0)),
      );
      expect(
        b - a,
        equals(const EdgeInsetsDirectional.fromSTEB(4.0, 4.0, 4.0, 4.0)),
      );
      expect(
        -a,
        equals(const EdgeInsetsDirectional.fromSTEB(-1.0, -2.0, -3.0, -4.0)),
      );
      expect(
        a * 2.0,
        equals(const EdgeInsetsDirectional.fromSTEB(2.0, 4.0, 6.0, 8.0)),
      );
      expect(
        a.copyWith(start: 10.0),
        equals(const EdgeInsetsDirectional.fromSTEB(10.0, 2.0, 3.0, 4.0)),
      );
    });

    test('mixed physical and directional resolution', () {
      const physical = EdgeInsets.only(left: 10.0, right: 5.0);
      const directional = EdgeInsetsDirectional.only(start: 20.0, end: 30.0);

      final combined = physical + directional;
      expect(combined.horizontal, equals(65.0));

      final resolvedLtr = combined.resolve(TextDirection.ltr);
      expect(resolvedLtr.left, equals(30.0)); // 10 + 20
      expect(resolvedLtr.right, equals(35.0)); // 5 + 30

      final resolvedRtl = combined.resolve(TextDirection.rtl);
      expect(resolvedRtl.left, equals(40.0)); // 10 + 30 (end)
      expect(resolvedRtl.right, equals(25.0)); // 5 + 20 (start)
    });
  });

  group('AlignmentDirectional', () {
    test('named constants and coordinates', () {
      expect(AlignmentDirectional.topStart.start, equals(-1.0));
      expect(AlignmentDirectional.topStart.y, equals(-1.0));
      expect(AlignmentDirectional.topEnd.start, equals(1.0));
      expect(AlignmentDirectional.topEnd.y, equals(-1.0));
      expect(AlignmentDirectional.centerStart.start, equals(-1.0));
      expect(AlignmentDirectional.centerStart.y, equals(0.0));
      expect(AlignmentDirectional.centerEnd.start, equals(1.0));
      expect(AlignmentDirectional.centerEnd.y, equals(0.0));
      expect(AlignmentDirectional.bottomStart.start, equals(-1.0));
      expect(AlignmentDirectional.bottomStart.y, equals(1.0));
      expect(AlignmentDirectional.bottomEnd.start, equals(1.0));
      expect(AlignmentDirectional.bottomEnd.y, equals(1.0));
    });

    test('resolves correctly in LTR and RTL', () {
      const align = AlignmentDirectional.topStart;

      final ltr = align.resolve(TextDirection.ltr);
      expect(ltr.x, equals(-1.0));
      expect(ltr.y, equals(-1.0));
      expect(ltr, equals(Alignment.topLeft));

      final rtl = align.resolve(TextDirection.rtl);
      expect(rtl.x, equals(1.0));
      expect(rtl.y, equals(-1.0));
      expect(rtl, equals(Alignment.topRight));
    });

    test('resolve(null) throws AssertionError without defaulting to LTR', () {
      const align = AlignmentDirectional.centerStart;
      expect(() => align.resolve(null), throwsA(isA<AssertionError>()));
    });

    test('operators and mixed alignment resolution', () {
      const a = AlignmentDirectional(0.5, 0.5);
      const b = Alignment(0.2, 0.2);

      final mixed = a + b;
      final resolvedLtr = mixed.resolve(TextDirection.ltr);
      expect(resolvedLtr.x, closeTo(0.7, 0.0001));
      expect(resolvedLtr.y, closeTo(0.7, 0.0001));

      final resolvedRtl = mixed.resolve(TextDirection.rtl);
      expect(resolvedRtl.x, closeTo(-0.3, 0.0001)); // -0.5 + 0.2
      expect(resolvedRtl.y, closeTo(0.7, 0.0001));
    });
  });
}
