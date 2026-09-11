// ignore: unused_import
import 'package:natively_runtime/natively_runtime.dart';
import 'package:test/test.dart';

void main() {
  group('natively_runtime package shell', () {
    test('library imports successfully during Phase 0', () {
      // In Phase 0, natively_runtime is an architectural shell without
      // artificial public runtime types. Runtime adapter is introduced in Phase 4.
      expect(true, isTrue);
    });
  });
}
