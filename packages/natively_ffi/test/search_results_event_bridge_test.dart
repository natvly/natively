import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart'
    show FrameworkErrorDetails, setFrameworkErrorObserver;
import 'package:test/test.dart';

// Exercise the existing binary event envelope, not a second lifecycle codec.
final _process = DynamicLibrary.process();
final _allocate = _process
    .lookupFunction<
      Pointer<Uint8> Function(IntPtr),
      Pointer<Uint8> Function(int)
    >('malloc');
final _free = _process
    .lookupFunction<Void Function(Pointer<Void>), void Function(Pointer<Void>)>(
      'free',
    );

class _Bindings implements NativelyFfiBindings {
  Pointer<NativeFunction<NativeEventCallback>> callback = nullptr;

  @override
  void Function(Pointer<NativeFunction<NativeEventCallback>>)
  get registerEventDispatcher =>
      (value) => callback = value;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test('native delivery uses the Zone that registered the bridge', () {
    final bindings = _Bindings();
    final registrationZone = Zone.current.fork();
    Zone? deliveredZone;
    final bridge = registrationZone.run(
      () => FfiEventBridge(
        bindings: bindings,
        onEvent: (descriptor, [payload]) => deliveredZone = Zone.current,
      ),
    );
    final invoke = bindings.callback
        .asFunction<void Function(int, Pointer<Char>, Pointer<Uint8>, int)>();
    final name = _allocate(2);
    try {
      name[0] = 120;
      name[1] = 0;
      invoke(42, name.cast<Char>(), nullptr, 0);
    } finally {
      _free(name.cast<Void>());
      bridge.close();
    }

    expect(deliveredZone, same(registrationZone));
  });

  test('malformed native event names report once and keep ingress alive', () {
    final bindings = _Bindings();
    final names = <String>[];
    final reports = <FrameworkErrorDetails>[];
    setFrameworkErrorObserver(reports.add);
    addTearDown(() => setFrameworkErrorObserver(null));
    final bridge = FfiEventBridge(
      bindings: bindings,
      onEvent: (descriptor, [payload]) => names.add(descriptor.eventType),
    );
    final invoke = bindings.callback
        .asFunction<void Function(int, Pointer<Char>, Pointer<Uint8>, int)>();
    final name = _allocate(2);
    try {
      name[0] = 255;
      name[1] = 0;
      invoke(42, name.cast<Char>(), nullptr, 0);
      name[0] = 120;
      invoke(42, name.cast<Char>(), nullptr, 0);
    } finally {
      _free(name.cast<Void>());
      bridge.close();
    }

    expect(names, ['x']);
    expect(bridge.dispatchCount, 1);
    expect(reports.single.exception, isA<FormatException>());
    expect(reports.single.stack.toString(), contains('_readCString'));
    expect(reports.single.operation, contains('node 42'));
  });

  test(
    'results lifecycle bytes retain order and outlive native payload memory',
    () {
      final bindings = _Bindings();
      final names = <String>[];
      final payloads = <Uint8List>[];
      final bridge = FfiEventBridge(
        bindings: bindings,
        onEvent: (descriptor, [payload]) {
          expect(descriptor.nodeId.value, 42);
          names.add(descriptor.eventType);
          payloads.add(payload as Uint8List);
        },
      );
      final invoke = bindings.callback
          .asFunction<void Function(int, Pointer<Char>, Pointer<Uint8>, int)>();
      final nativePayload = _allocate(1);
      try {
        for (final event in [
          ('searchResultsRequired', 1),
          ('searchActivity', 1),
          ('searchResultsRequired', 0),
          ('searchActivity', 0),
          ('searchResultsRequired', 1),
        ]) {
          final name = utf8.encode(event.$1);
          final nativeName = _allocate(name.length + 1);
          try {
            nativeName.asTypedList(name.length).setAll(0, name);
            nativeName[name.length] = 0;
            nativePayload.value = event.$2;
            invoke(42, nativeName.cast<Char>(), nativePayload, 1);
            nativePayload.value = 255;
          } finally {
            _free(nativeName.cast<Void>());
          }
        }
      } finally {
        _free(nativePayload.cast<Void>());
        bridge.close();
      }

      expect(names, [
        'searchResultsRequired',
        'searchActivity',
        'searchResultsRequired',
        'searchActivity',
        'searchResultsRequired',
      ]);
      expect(payloads.map((value) => value.single), [1, 1, 0, 0, 1]);
      expect(bindings.callback, nullptr);
      expect(bridge.dispatchCount, 5);
      bridge.close();
    },
  );

  test(
    'an exception escaping onEvent is reported, not lost at the callback',
    () {
      final bindings = _Bindings();
      final delivered = <String>[];
      final reported = <Object>[];
      final uncaught = <Object>[];
      setFrameworkErrorObserver((details) => reported.add(details.exception));
      addTearDown(() => setFrameworkErrorObserver(null));
      late FfiEventBridge bridge;
      runZonedGuarded(() {
        bridge = FfiEventBridge(
          bindings: bindings,
          onEvent: (descriptor, [payload]) {
            delivered.add(descriptor.eventType);
            if (descriptor.eventType == 'fails') {
              throw UnsupportedError('original build failure');
            }
          },
        );
        final invoke = bindings.callback
            .asFunction<
              void Function(int, Pointer<Char>, Pointer<Uint8>, int)
            >();
        for (final eventType in ['fails', 'next']) {
          final name = utf8.encode(eventType);
          final nativeName = _allocate(name.length + 1);
          try {
            for (var index = 0; index < name.length; index++) {
              nativeName[index] = name[index];
            }
            nativeName[name.length] = 0;
            invoke(1, nativeName.cast<Char>(), nullptr, 0);
          } finally {
            _free(nativeName.cast<Void>());
          }
        }
      }, (error, _) => uncaught.add(error));
      expect(delivered, ['fails', 'next']);
      expect(reported, hasLength(1));
      expect(reported.single.toString(), contains('original build failure'));
      expect(uncaught, isEmpty);
      bridge.close();
    },
  );
}
