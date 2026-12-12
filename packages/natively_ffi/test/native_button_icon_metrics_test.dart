import 'dart:typed_data';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const context = NativeConfiguredButtonContext(
  platform: 2,
  mappingVersion: 3,
  nativeButtonTypographyVersion: 1,
  nativeButtonIconMetricsVersion: 1,
  staticAppBarMeasurementVersion: 2,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
);
NativeConfiguredButtonRequest request({
  double? size,
  double scale = 1,
  NativeConfiguredButtonContext on = context,
}) => NativeConfiguredButtonRequest(
  context: on,
  title: 'Save',
  typographyVersion: 1,
  iconMetricsVersion: 1,
  fontSize: 0,
  fontWeight: 0,
  fontStyle: 255,
  iconTag: 2,
  iconSize: size,
  iconGap: null,
  iconSizeScale: scale,
);

const _golden =
    '4e41544d0e00000001000000bf000000bf00000001000000010001000300000007000000000000000100720200656e0000000000000040040053617665000000000000000000000000ff0100000000000000000000f03f0000000000000000000000000000f0bf0000000000000000000000000000f0bf01000000000000000000000000000000000000000000000000000000000000000000000000000000000200000000000000000000000000000000f0bf000000000000f0bf000000000000000000000000000000000000f83f';
Uint8List _hex(String s) => Uint8List.fromList([
  for (var i = 0; i < s.length; i += 2)
    int.parse(s.substring(i, i + 2), radix: 16),
]);

void main() {
  const encoder = NativelyMeasurementEncoder();
  test('v14 independent field-table metrics and trailer', () {
    final bytes = encoder.encodeButtons([request(scale: 1.5)]);
    expect(bytes, _hex(_golden));
    final d = ByteData.sublistView(bytes);
    expect(d.getUint32(4, Endian.little), 14);
    // Fixed record 184 + resource r, locale en and title Save = 191.
    expect(bytes.length, 207);
    expect(d.getUint32(16, Endian.little), 191);
    expect(d.getUint32(28, Endian.little), 3);
    expect(d.getUint8(160), 2);
    expect(d.getFloat64(171, Endian.little), -1);
    expect(d.getFloat64(179, Endian.little), -1);
    expect(d.getFloat64(bytes.length - 8, Endian.little), 1.5);
    final explicit = ByteData.sublistView(
      encoder.encodeButtons([request(size: 30)]),
    );
    expect(explicit.getFloat64(171, Endian.little), 30);
    expect(explicit.getFloat64(explicit.lengthInBytes - 8, Endian.little), 1);
  });
  test(
    'absence requires exact independent capability and cannot leak to v13',
    () {
      for (final cap in [0, 2]) {
        final old = NativeConfiguredButtonContext(
          platform: 2,
          mappingVersion: 3,
          nativeButtonTypographyVersion: 1,
          nativeButtonIconMetricsVersion: cap,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'r',
        );
        expect(
          () => encoder.encodeButtons([request(on: old)]),
          throwsArgumentError,
        );
      }
      expect(
        () => encoder.encodeButtons([request()], version: 13),
        throwsArgumentError,
      );
      for (final input in [
        request(size: 30, scale: 2),
        request(scale: double.nan),
        request(size: -2),
      ]) {
        expect(() => encoder.encodeButtons([input]), throwsArgumentError);
      }
    },
  );
  test('v14 AppBar nests complete v14 records with exact bounds', () {
    final nested = _hex(_golden).sublist(16);
    final expected = BytesBuilder()
      ..add(_hex('4e41544d0e0000000100000000000000'))
      ..add(
        _hex(
          '0000000003000000070000000000000000000000000000400100020072656e000000000040704002010103000000000000f03f04000000446f637300000000000000000000ff00',
        ),
      );
    final length = ByteData(4)..setUint32(0, nested.length, Endian.little);
    expected
      ..add(length.buffer.asUint8List())
      ..add(nested)
      ..add([1, 0, 0, 0, 1, 0, 0, 0])
      ..add(nested);
    final bytes = expected.takeBytes();
    ByteData.sublistView(bytes)
      ..setUint32(12, bytes.length - 16, Endian.little)
      ..setUint32(16, bytes.length - 16, Endian.little);
    expect(
      encoder.encodeAppBars([
        NativeStaticAppBarRequest(
          context: context,
          width: 260,
          presentation: 2,
          title: 'Docs',
          leading: request(scale: 1.5),
          actions: [request(scale: 1.5)],
          actionPresentations: [1],
        ),
      ]),
      bytes,
    );
  });

  test(
    'v14 responses reject stale, malformed and mixed success/error batches',
    () {
      const decoder = NativelyMeasurementDecoder();
      final response = _hex(
        '4e4154520e00000001000000340000003400000001000000000000000000000000a054400000000000003f40000000000000000000000000000000000700000000000000',
      );
      expect(
        decoder.decodeButtons(response, [7], version: 14).single.height,
        31,
      );
      for (final mutate in <void Function(ByteData)>[
        (d) => d.setUint32(4, 13, Endian.little),
        (d) => d.setUint64(60, 8, Endian.little),
        (d) => d.setUint16(22, 1, Endian.little),
        (d) => d.setFloat64(36, double.nan, Endian.little),
        (d) => d.setUint32(16, 51, Endian.little),
      ]) {
        final bad = Uint8List.fromList(response);
        mutate(ByteData.sublistView(bad));
        expect(
          () => decoder.decodeButtons(bad, [7], version: 14),
          throwsA(isA<NativelyWireFormatException>()),
        );
      }
      final mixed = BytesBuilder()
        ..add(response)
        ..add(_hex('0c0000000100000098ffffff'));
      final bytes = mixed.takeBytes();
      ByteData.sublistView(bytes)
        ..setUint32(8, 2, Endian.little)
        ..setUint32(12, 64, Endian.little);
      expect(
        () => decoder.decodeButtons(bytes, [7, 7], version: 14),
        throwsA(isA<NativelyHostException>()),
      );
    },
  );
}
