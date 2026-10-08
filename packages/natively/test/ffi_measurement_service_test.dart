import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively/natively.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

class _NoopBindings implements NativelyFfiBindings {
  @override
  int Function()? get supportsScopedRetirement =>
      () => 1;

  @override
  int Function()? get supportsZeroEditNavigation =>
      () => 1;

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
  int Function() get navigationEpoch =>
      () => 1;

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
  NativeMeasureTextFn? get measureText =>
      (request, requestLength, response, capacity, responseLength) {
        final requestBytes = request.asTypedList(requestLength);
        final requestData = ByteData.sublistView(requestBytes);
        final count = requestData.getUint32(8, Endian.little);
        final resultLength = 16 + count * 28;
        if (capacity < resultLength) return -2;
        final result = ByteData(resultLength)
          ..setUint32(0, 0x5254414E, Endian.little)
          ..setUint32(4, requestData.getUint32(4, Endian.little), Endian.little)
          ..setUint32(8, count, Endian.little)
          ..setUint32(12, count * 28, Endian.little);
        for (var index = 0; index < count; index++) {
          final offset = 16 + index * 28;
          result
            ..setFloat64(offset, 10, Endian.little)
            ..setFloat64(offset + 8, 20, Endian.little)
            ..setFloat64(offset + 16, 15, Endian.little)
            ..setInt32(offset + 24, 0, Endian.little);
        }
        response
            .asTypedList(resultLength)
            .setAll(0, result.buffer.asUint8List());
        responseLength.value = resultLength;
        return 0;
      };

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
        const MeasurementRequest(content: 'x', wrappingMode: 'ellipsis'),
        const MeasurementRequest(
          content: 'x',
          maxWidth: 100,
          maxLines: 1,
          wrappingMode: 'noWrap',
        ),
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

    test('rejects non-positive finite maxLines', () {
      for (final maxLines in const [0, -1]) {
        expect(
          () => service.measure(
            MeasurementRequest(content: 'x', maxLines: maxLines),
          ),
          throwsArgumentError,
        );
      }
    });

    test('admits native wrap and finite-line requests', () {
      expect(
        service
            .measure(
              const MeasurementRequest(
                content: 'single line',
                maxWidth: double.infinity,
                maxLines: 1,
                wrappingMode: 'noWrap',
              ),
            )
            .size,
        const Size(10, 20),
      );
      expect(
        service
            .measure(
              const MeasurementRequest(
                content: 'wrapping text',
                maxWidth: 100,
                wrappingMode: 'wrap',
              ),
            )
            .size,
        const Size(10, 20),
      );
      expect(
        service
            .measure(
              const MeasurementRequest(
                content: 'one\ntwo\nthree\nfour',
                maxWidth: 100,
                maxLines: 3,
                wrappingMode: 'wrap',
              ),
            )
            .size,
        const Size(10, 20),
      );
    });
  });
}
