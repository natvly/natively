import 'dart:typed_data';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

// Independent field-table fixture: v13 kind 1, mapping 3, native root font.
const _golden =
    '4e41544d0d00000001000000b7000000b700000001000000010001000300000007000000000000000100720200656e0000000000000040040053617665000000000000000000000000ff0100000000000000000000f03f0000000000000000000000000000f0bf0000000000000000000000000000f0bf0100000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000000';
const _context = NativeConfiguredButtonContext(
  platform: 2,
  mappingVersion: 3,
  nativeButtonTypographyVersion: 1,
  staticAppBarMeasurementVersion: 2,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
);
Uint8List _hex(String s) => Uint8List.fromList([
  for (var i = 0; i < s.length; i += 2)
    int.parse(s.substring(i, i + 2), radix: 16),
]);
NativeConfiguredButtonRequest _request({
  int marker = 1,
  int weight = 0,
  double size = 0,
  int style = 255,
  NativeConfiguredButtonContext context = _context,
}) => NativeConfiguredButtonRequest(
  context: context,
  title: 'Save',
  typographyVersion: marker,
  fontWeight: weight,
  fontSize: size,
  fontStyle: style,
);

void main() {
  const encoder = NativelyMeasurementEncoder();
  const decoder = NativelyMeasurementDecoder();
  test(
    'v13 independent native-default golden and explicit typography offsets',
    () {
      expect(encoder.encodeButtons([_request()]), _hex(_golden));
      // Header 16 + root font offset 47 (resource r, locale en, title Save).
      final expected = _hex(_golden);
      ByteData.sublistView(expected).setUint16(71, 400, Endian.little);
      expect(encoder.encodeButtons([_request(weight: 400)]), expected);
      expect(ByteData.sublistView(expected).getUint32(28, Endian.little), 3);
      for (final input in [
        _request(weight: 450),
        _request(size: -1),
        _request(style: 2),
        _request(marker: 2),
      ]) {
        expect(() => encoder.encodeButtons([input]), throwsArgumentError);
      }
    },
  );
  test(
    'optional semantics require independent capability and cannot leak to v5',
    () {
      for (final capability in [0, 2]) {
        final context = NativeConfiguredButtonContext(
          platform: 2,
          mappingVersion: 3,
          nativeButtonTypographyVersion: capability,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'r',
        );
        expect(
          () => encoder.encodeButtons([_request(context: context)]),
          throwsArgumentError,
        );
      }
      expect(
        () => encoder.encodeButtons([_request()], version: 5),
        throwsArgumentError,
      );
      expect(
        ByteData.sublistView(
          encoder.encodeButtons([
            _request(marker: 0, size: 14, weight: 400, style: 0),
          ]),
        ).getUint32(4, Endian.little),
        5,
      );
    },
  );
  test('v13 AppBar nests the independent button record with exact bounds', () {
    // Independent v12 outer field table; replace the nested records with the
    // independently packed v13 native-default record above. No codec oracle.
    final nested = _hex(_golden).sublist(16);
    final header = _hex('4e41544d0d0000000100000000000000');
    final outer = _hex(
      '0000000003000000070000000000000000000000000000400100020072656e000000000040704002010103000000000000f03f04000000446f637300000000000000000000ff00',
    );
    final expected = BytesBuilder()
      ..add(header)
      ..add(outer);
    final length = ByteData(4)..setUint32(0, nested.length, Endian.little);
    expected
      ..add(length.buffer.asUint8List())
      ..add(nested)
      ..add([1, 0, 0, 0, 1, 0, 0, 0])
      ..add(nested);
    final bytes = expected.takeBytes();
    final data = ByteData.sublistView(bytes);
    data.setUint32(12, bytes.length - 16, Endian.little);
    data.setUint32(16, bytes.length - 16, Endian.little);
    expect(
      encoder.encodeAppBars([
        NativeStaticAppBarRequest(
          context: _context,
          width: 260,
          presentation: 2,
          title: 'Docs',
          leading: _request(),
          actions: [_request()],
          actionPresentations: [1],
        ),
      ]),
      bytes,
    );
  });

  test('v13 response validates version, serial, flags and finite dimensions', () {
    final response = _hex(
      '4e4154520d00000001000000340000003400000001000000000000000000000000a054400000000000003f40000000000000000000000000000000000700000000000000',
    );
    expect(decoder.decodeButtons(response, [7], version: 13).single.height, 31);
    for (final mutate in <void Function(ByteData)>[
      (d) => d.setUint32(4, 5, Endian.little),
      (d) => d.setUint64(60, 8, Endian.little),
      (d) => d.setUint16(22, 1, Endian.little),
      (d) => d.setFloat64(36, double.nan, Endian.little),
    ]) {
      final bad = Uint8List.fromList(response);
      mutate(ByteData.sublistView(bad));
      expect(
        () => decoder.decodeButtons(bad, [7], version: 13),
        throwsA(isA<NativelyWireFormatException>()),
      );
    }
  });
}
