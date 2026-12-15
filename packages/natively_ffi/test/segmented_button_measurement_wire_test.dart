import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

void main() {
  test('encodes the v34 kind 10 header and UTF-8 payload length', () {
    final request = const NativelyMeasurementEncoder().encodeSegmentedButton([
      (serial: 42, titles: '["A","é"]'),
    ]);
    expect(request, [
      0x4e,
      0x41,
      0x54,
      0x4d,
      34,
      0,
      0,
      0,
      1,
      0,
      0,
      0,
      26,
      0,
      0,
      0,
      26,
      0,
      0,
      0,
      10,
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
      0x5b,
      0x22,
      0x41,
      0x22,
      0x2c,
      0x22,
      0xc3,
      0xa9,
      0x22,
      0x5d,
    ]);
    expect(
      () => const NativelyMeasurementEncoder().encodeSegmentedButton([
        (serial: 0, titles: '["A"]'),
      ]),
      throwsArgumentError,
    );
  });

  test(
    'decodes one preferred fit and rejects different version or trailing bytes',
    () {
      const endian = Endian.little;
      final data = ByteData(44)
        ..setUint32(0, 0x5254414e, endian)
        ..setUint32(4, 34, endian)
        ..setUint32(8, 1, endian)
        ..setUint32(12, 28, endian)
        ..setFloat64(16, 207, endian)
        ..setFloat64(24, 32, endian)
        ..setFloat64(32, -1, endian);
      final bytes = data.buffer.asUint8List();
      final decoder = const NativelyMeasurementDecoder();
      final result = decoder.decodeSegmentedButton(bytes, 1).single;
      expect((result.width, result.height), (207, 32));
      expect(
        () => decoder.decodeSegmentedButton(
          Uint8List(45)..setRange(0, 44, bytes),
          1,
        ),
        throwsFormatException,
      );
      data.setUint32(4, 33, endian);
      expect(
        () => decoder.decodeSegmentedButton(bytes, 1),
        throwsFormatException,
      );
    },
  );
}
