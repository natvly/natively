import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

void main() {
  const request = (serial: 42, width: 240.0);

  test('v32 has a typed serial and finite width', () {
    final host = _SliderHost();
    final transport = FfiMeasurementTransport(bindings: host);
    final result = transport.measureSliderBatch([request]).single;

    expect(host.request, [
      0x4e,
      0x41,
      0x54,
      0x4d,
      32,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      24,
      0,
      0,
      0,
      24,
      0,
      0,
      0,
      8,
      0,
      0,
      0,
      42,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0x6e,
      0x40,
    ]);
    expect((result.width, result.height, result.baseline), (240.0, 48.0, null));
  });

  test('capability, bounds and mismatched response widths fail clearly', () {
    final old = FfiMeasurementTransport(bindings: _SliderHost(version: 2));
    expect(() => old.measureSliderBatch([request]), throwsUnsupportedError);
    expect(old.nativeCrossingCount, 0);

    final invalid = FfiMeasurementTransport(bindings: _SliderHost());
    expect(
      () => invalid.measureSliderBatch([(serial: 42, width: double.infinity)]),
      throwsArgumentError,
    );
    expect(invalid.nativeCrossingCount, 0);

    final mismatch = FfiMeasurementTransport(
      bindings: _SliderHost(returnedWidth: 200),
    );
    expect(() => mismatch.measureSliderBatch([request]), throwsFormatException);
  });
}

class _SliderHost implements NativelyFfiBindings {
  _SliderHost({this.version = 1, this.returnedWidth = 240});

  final int version;
  final double returnedWidth;
  late Uint8List request;

  @override
  int Function() get sliderVersion =>
      () => version;

  @override
  NativeMeasureTextWithDiagnosticsFn? get measureTextWithDiagnostics => null;

  @override
  NativeMeasureTextFn get measureText =>
      (input, length, output, capacity, written) {
        request = Uint8List.fromList(input.asTypedList(length));
        final result = ByteData(44)
          ..setUint32(0, 0x5254414e, Endian.little)
          ..setUint32(4, 32, Endian.little)
          ..setUint32(8, 1, Endian.little)
          ..setUint32(12, 28, Endian.little)
          ..setFloat64(16, returnedWidth, Endian.little)
          ..setFloat64(24, 48, Endian.little)
          ..setFloat64(32, -1, Endian.little);
        output.asTypedList(capacity).setAll(0, result.buffer.asUint8List());
        written.value = 44;
        return 0;
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
