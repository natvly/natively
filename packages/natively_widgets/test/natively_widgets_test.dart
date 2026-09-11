// ignore: unused_import
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('natively_widgets package shell', () {
    test('library imports successfully during Phase 0', () {
      // In Phase 0, natively_widgets is an architectural shell without
      // artificial public runtime types.
      expect(true, isTrue);
    });
  });
}
