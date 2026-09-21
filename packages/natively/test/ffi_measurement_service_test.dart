import 'dart:ffi';

import 'package:natively/natively.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

class _NoopBindings implements NativelyFfiBindings {
  @override
  int Function() get abiVersion =>
      () => 1;

  @override
  int Function(Pointer<Uint8> bytes, int length) get applyMutations =>
      (_, _) => 0;

  @override
  void Function(Pointer<NativeFunction<NativeEventCallback>> callback)
  get registerEventDispatcher => (_) {};

  @override
  void Function(Pointer<Void> hostView) get setRootView => (_) {};

  @override
  int Function(int nodeId) get mountContentRoot =>
      (_) => 0;

  @override
  void Function() get reset => () {};

  @override
  Pointer<Void> Function(int nodeId) get getView =>
      (_) => nullptr;

  @override
  int Function() get viewCount =>
      () => 0;

  @override
  int Function(int nodeId, Pointer<Char> eventType) get triggerEvent =>
      (_, _) => 0;

  @override
  int Function()? get isHostReady =>
      () => 1;

  @override
  bool Function()? get isMainThread =>
      () => true;

  @override
  NativeMeasureTextFn? get measureText => null;

  @override
  NativeGetEnvironmentFn? get getEnvironment => null;

  @override
  NativeEnvironmentSnapshot? queryEnvironment() => null;

  @override
  void Function(int commits, int materialized)? get reportMetrics => null;

  @override
  NativeClipboardSetTextFn? get clipboardSetText => null;

  @override
  NativeClipboardGetTextFn? get clipboardGetText => null;

  @override
  NativeClipboardHasTextFn? get clipboardHasText => null;
}

void main() {
  group('FfiMeasurementService admitted measurement contract', () {
    late FfiMeasurementService service;

    setUp(() {
      service = FfiMeasurementService(bindings: _NoopBindings());
    });

    test('fails loudly for unadmitted production measurement inputs', () {
      final unsupported = <MeasurementRequest>[
        const MeasurementRequest(content: 'x', lineHeight: 1.2),
        const MeasurementRequest(content: 'x', maxLines: 2),
        const MeasurementRequest(content: 'x', wrappingMode: 'noWrap'),
        const MeasurementRequest(content: 'x', locale: 'en-NG'),
        const MeasurementRequest(
          content: 'x',
          properties: {'letterSpacing': 1.0},
        ),
      ];

      for (final request in unsupported) {
        expect(
          () => service.measure(request),
          throwsA(isA<UnsupportedError>()),
          reason:
              '$request must not be silently accepted by the admitted measurement surface',
        );
      }
    });
  });
}
