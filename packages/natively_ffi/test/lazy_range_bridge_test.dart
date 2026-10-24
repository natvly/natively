import 'dart:ffi';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

class _Bindings implements NativelyFfiBindings {
  int? version = 1;
  Pointer<NativeFunction<NativePrepareVisibleRange>> callback = nullptr;
  int registrations = 0;

  @override
  int Function()? get lazyRangePreparationAbiVersion =>
      version == null ? null : () => version!;

  @override
  NativeSetLazyRangePreparer? get setLazyRangePreparer => (value) {
    registrations++;
    callback = value;
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('only capability v1 registers; missing and newer hosts fall back', () {
    for (final version in <int?>[null, 0, 2]) {
      final bindings = _Bindings()..version = version;
      final bridge = FfiLazyRangeBridge(
        bindings: bindings,
        onPrepare: (_, _, _, _, _, _) => fail('must not call'),
      );
      expect(bridge.available, isFalse);
      expect(bindings.registrations, 0);
      bridge.close();
    }
  });

  test(
    'native scalar request and all results equal direct handler results',
    () {
      final bindings = _Bindings();
      var expected = 0;
      final requests = <List<num>>[];
      int handler(
        int id,
        double offset,
        double width,
        double height,
        double start,
        double end,
      ) {
        requests.add([id, offset, width, height, start, end]);
        return expected;
      }

      final bridge = FfiLazyRangeBridge(bindings: bindings, onPrepare: handler);
      final invoke = bindings.callback
          .asFunction<
            int Function(int, double, double, double, double, double)
          >();
      for (expected = 0; expected <= 6; expected++) {
        expect(
          invoke(42, 500000, 440, 900, 499894, 500794),
          handler(42, 500000, 440, 900, 499894, 500794),
        );
        expect(requests[requests.length - 2], requests.last);
      }
      expect(bridge.available, isTrue);
      bridge.close();
      expect(bindings.callback, nullptr);
      expect(bridge.available, isFalse);
      bridge.close();
      expect(bindings.registrations, 2);
    },
  );

  test('teardown unregisters before replacement and restart can register', () {
    final bindings = _Bindings();
    for (var generation = 0; generation < 3; generation++) {
      final bridge = FfiLazyRangeBridge(
        bindings: bindings,
        onPrepare: (_, _, _, _, _, _) => generation,
      );
      expect(bindings.callback, isNot(nullptr));
      bridge.close();
      expect(bindings.callback, nullptr);
    }
    expect(bindings.registrations, 6);
  });
}
