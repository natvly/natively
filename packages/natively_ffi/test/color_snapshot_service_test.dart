import 'dart:convert';
import 'dart:ffi';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

class _ColorBindings implements NativelyFfiBindings {
  int capability = 1;
  NativeResolveColorFn? read;

  @override
  int Function()? get colorVersion =>
      () => capability;

  @override
  NativeResolveColorFn? get resolveColor => read;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const source = Color.iosSystem(
    IOSSystemColor.label,
    fallback: Color(0xff102030),
  );

  test(
    'snapshot uses caller-owned typed buffers and preserves returned space',
    () {
      final bindings = _ColorBindings();
      bindings.read = (id, bytes, length, rgba, space) {
        expect(id, 73);
        expect(jsonDecode(utf8.decode(bytes.asTypedList(length))), [
          1,
          1,
          'label',
          0xff102030,
        ]);
        rgba.asTypedList(4).setAll(0, [.7, 1.1, -.2, .3]);
        space.value = 1;
        return 0;
      };
      final result = FfiColorSnapshotService(
        bindings: bindings,
      ).resolve(73, source);
      expect(result.a, .7);
      expect(result.r, 1.1);
      expect(result.g, -.2);
      expect(result.colorSpace, ColorSpace.extendedSRGB);
    },
  );

  test('missing capability never invokes a host or supplies fake numbers', () {
    final bindings = _ColorBindings()..capability = 0;
    bindings.read = (_, _, _, _, _) => throw StateError('Must not be called');
    expect(
      () => FfiColorSnapshotService(bindings: bindings).resolve(73, source),
      throwsUnsupportedError,
    );
  });

  test(
    'native retirement/thread errors propagate; malformed output rejects',
    () {
      final bindings = _ColorBindings();
      final service = FfiColorSnapshotService(bindings: bindings);
      for (final code in [-7, -14]) {
        bindings.read = (_, _, _, _, _) => code;
        expect(
          () => service.resolve(73, source),
          throwsA(
            isA<NativelyHostException>().having(
              (e) => e.errorCode,
              'code',
              code,
            ),
          ),
        );
      }
      bindings.read = (_, _, _, rgba, space) {
        rgba.asTypedList(4).setAll(0, [1, double.nan, 0, 0]);
        space.value = 0;
        return 0;
      };
      expect(() => service.resolve(73, source), throwsFormatException);
    },
  );
}
