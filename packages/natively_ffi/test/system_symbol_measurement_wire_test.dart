import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const context = NativeConfiguredButtonContext(
  platform: 1,
  mappingVersion: 4,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
);

Uint8List hex(String value) => Uint8List.fromList([
  for (var i = 0; i < value.length; i += 2)
    int.parse(value.substring(i, i + 2), radix: 16),
]);

void main() {
  const encoder = NativelyMeasurementEncoder();
  const decoder = NativelyMeasurementDecoder();
  const request = NativeSystemSymbolRequest(
    context: context,
    name: 'checkmark',
    pointSize: 24,
    weight: 400,
  );
  // Handwritten ADR-0038 kind-2 record: 46 + 1 + 2 + 9 = 58 bytes.
  const golden =
      '4e41544d06000000010000003a000000'
      '3a00000002000000040000000700000000000000'
      '0100720200656e00000000000000400900636865636b6d61726b'
      '000000000000384090010000';
  // Independent 22 x 27 intrinsic result; no baseline, context 7.
  const response =
      '4e415452060000000100000034000000'
      '34000000020000000000000000000000000036400000000000003b40'
      '000000000000000000000000000000000700000000000000';

  test('standalone symbols have distinct v6 wire kind and natural bounds', () {
    expect(encoder.encodeSymbols([request]), hex(golden));
    final result = decoder.decodeSymbols(hex(response), [7]).single;
    expect(result.width, 22);
    expect(result.height, 27);
    expect(
      () => decoder.decodeButtons(hex(response), [7], version: 6),
      throwsA(isA<Exception>()),
    );
  });

  test('v7 preserves standalone symbol geometry and carries mapping 5', () {
    const current = NativeConfiguredButtonContext(
      platform: 1,
      mappingVersion: 5,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'r',
    );
    final expected = hex(golden)
      ..[4] = 7
      ..[24] = 5;
    expect(
      encoder.encodeSymbols([
        const NativeSystemSymbolRequest(
          context: current,
          name: 'checkmark',
          pointSize: 24,
          weight: 400,
        ),
      ]),
      expected,
    );
    final reply = hex(response)..[4] = 7;
    expect(decoder.decodeSymbols(reply, [7], version: 7).single.height, 27);
  });

  test(
    'rejects wrong kind, stale context, reserved fields and invalid dimensions',
    () {
      for (final offset in [4, 20, 22, 44, 52, 60]) {
        final bytes = hex(response);
        bytes[offset] ^= 1;
        expect(
          () => decoder.decodeSymbols(bytes, [7]),
          throwsA(isA<Exception>()),
          reason: 'offset $offset',
        );
      }
      final bytes = hex(response);
      ByteData.sublistView(bytes).setFloat64(28, double.nan, Endian.little);
      expect(
        () => decoder.decodeSymbols(bytes, [7]),
        throwsA(isA<Exception>()),
      );
    },
  );

  test('invalid symbol inputs never cross the wire', () {
    for (final size in [0.0, -1.0, double.infinity, double.nan, 4097.0]) {
      expect(
        () => encoder.encodeSymbols([
          NativeSystemSymbolRequest(
            context: context,
            name: 'checkmark',
            pointSize: size,
            weight: 400,
          ),
        ]),
        throwsArgumentError,
      );
    }
    for (final weight in [0, 450, 1000]) {
      expect(
        () => encoder.encodeSymbols([
          NativeSystemSymbolRequest(
            context: context,
            name: 'checkmark',
            pointSize: 24,
            weight: weight,
          ),
        ]),
        throwsArgumentError,
      );
    }
  });
}
