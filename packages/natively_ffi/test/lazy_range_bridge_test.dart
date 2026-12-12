import 'dart:async';
import 'dart:ffi';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart'
    show setFrameworkErrorObserver;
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
  test('synchronous range preparation runs in its registration Zone', () {
    final bindings = _Bindings();
    final registrationZone = Zone.current.fork();
    Zone? deliveredZone;
    final bridge = registrationZone.run(
      () => FfiLazyRangeBridge(
        bindings: bindings,
        onPrepare: (_, _, _, _, _, _) {
          deliveredZone = Zone.current;
          return 0;
        },
      ),
    );
    try {
      final invoke = bindings.callback
          .asFunction<
            int Function(int, double, double, double, double, double)
          >();
      expect(invoke(42, 1000, 440, 900, 950, 1850), 0);
    } finally {
      bridge.close();
    }

    expect(deliveredZone, same(registrationZone));
  });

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

  test('a throwing range callback reports the cause and returns Failed', () {
    final bindings = _Bindings();
    final failure = StateError('invalid requested range');
    final stack = StackTrace.current;
    final errors = <(Object, StackTrace)>[];
    final output = <String>[];
    final uncaught = <Object>[];
    setFrameworkErrorObserver(
      (details) => errors.add((details.exception, details.stack)),
    );
    addTearDown(() => setFrameworkErrorObserver(null));

    runZonedGuarded(
      () {
        final bridge = FfiLazyRangeBridge(
          bindings: bindings,
          onPrepare: (_, _, _, _, _, _) =>
              Error.throwWithStackTrace(failure, stack),
        );
        try {
          final invoke = bindings.callback
              .asFunction<
                int Function(int, double, double, double, double, double)
              >();
          expect(invoke(42, 1000, 440, 900, 950, 1850), 6);
        } finally {
          bridge.close();
        }
      },
      (error, _) => uncaught.add(error),
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => output.add(line),
      ),
    );

    expect(errors.single.$1, same(failure));
    expect(errors.single.$2.toString(), stack.toString());
    expect(uncaught, isEmpty);
    expect(output.single, contains('visible range callback for node 42'));
  });
}
