import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

void main() {
  test('v33 encodes one native mode byte and seven reserved zero bytes', () {
    final request = const NativelyMeasurementEncoder().encodeLinearProgress([
      (serial: 42, width: 250.0, indeterminate: true),
    ]);
    expect(request, [
      0x4e,
      0x41,
      0x54,
      0x4d,
      33,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      32,
      0,
      0,
      0,
      32,
      0,
      0,
      0,
      9,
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
      0x40,
      0x6f,
      0x40,
      1,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
    ]);
  });

  test('v33 decodes only its exact response framing', () {
    final result = ByteData(44)
      ..setUint32(0, 0x5254414e, Endian.little)
      ..setUint32(4, 33, Endian.little)
      ..setUint32(8, 1, Endian.little)
      ..setUint32(12, 28, Endian.little)
      ..setFloat64(16, 250, Endian.little)
      ..setFloat64(24, 20, Endian.little)
      ..setFloat64(32, -1, Endian.little);
    const decoder = NativelyMeasurementDecoder();
    final bytes = result.buffer.asUint8List();
    final fit = decoder.decodeLinearProgress(bytes, 1).single;
    expect((fit.width, fit.height, fit.baseline), (250.0, 20.0, null));
    result.setUint32(4, 32, Endian.little);
    expect(() => decoder.decodeLinearProgress(bytes, 1), throwsFormatException);
  });
}
