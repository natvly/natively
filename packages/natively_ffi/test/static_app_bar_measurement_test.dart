import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

// Independent packed fixtures from FFI_ABI's field table. Nested bytes are the
// independently recorded v5 Save/glyph fixture, not output from this encoder.
const _plain =
    '4e41544d0c000000010000004f0000004f00000003000000070000000000000000000000000000400100020072656e000000000040704002010100000000000000f03f04000000446f637300000000000000000000ff000000000000000000';
const _mixed =
    '4e41544d0c00000001000000070200000702000003000000070000000000000000000000000000400100020072656e000000000040704002010103000000000000f03f04000000446f637300000000000000000000ff00da000000da00000001000000010001000300000007000000000000000100720200656e000000000000004004005361766500000000000000002c409001000100000000000000000000f03f0000000000000000000000000000f0bf0000000000000000000000000000f0bf01000000000000000000000000000000000000000000000000000000000000000000000000000000000101010000000061e10000000000000000384000000000000020402300000090010000000000005b6e756c6c2c224d6174657269616c49636f6e73222c3430302c226e6f726d616c225d0100000001000000da00000001000000010001000300000007000000000000000100720200656e000000000000004004005361766500000000000000002c409001000100000000000000000000f03f0000000000000000000000000000f0bf0000000000000000000000000000f0bf01000000000000000000000000000000000000000000000000000000000000000000000000000000000101010000000061e10000000000000000384000000000000020402300000090010000000000005b6e756c6c2c224d6174657269616c49636f6e73222c3430302c226e6f726d616c225d';
const _response =
    '4e4154520c000000010000003400000034000000030000000000000000000000004070400000000000406340000000000000000000000000000000000700000000000000';
Uint8List _hex(String v) => Uint8List.fromList([
  for (var i = 0; i < v.length; i += 2)
    int.parse(v.substring(i, i + 2), radix: 16),
]);
const _context = NativeConfiguredButtonContext(
  platform: 2,
  mappingVersion: 3,
  staticAppBarMeasurementVersion: 1,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
);
const _button = NativeConfiguredButtonRequest(
  context: _context,
  title: 'Save',
  iconTag: 1,
  iconSelector: '[null,"MaterialIcons",400,"normal"]',
  iconCodePoint: 0xe161,
  iconFontWeight: 400,
  iconSize: 24,
  iconGap: 8,
  iconPlacement: 1,
  iconMirror: true,
);
void main() {
  const encoder = NativelyMeasurementEncoder();
  const decoder = NativelyMeasurementDecoder();
  test(
    'v15 fixed extension golden needs no nested button capabilities when empty',
    () {
      const context = NativeConfiguredButtonContext(
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 3,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
      );
      // v12 prefix, followed by the independently packed 23-byte extension:
      // center/start, present, RTL, text length 3, family length 0, "Sub",
      // native size/weight/style and reserved zero.
      final prefix = _hex(_plain);
      final expected = Uint8List.fromList([
        ...prefix,
        ..._hex('17000000020101020300000053756200000000000000000000ff00'),
      ]);
      final data = ByteData.sublistView(expected);
      data.setUint32(4, 15, Endian.little);
      data.setUint32(12, expected.length - 16, Endian.little);
      data.setUint32(16, expected.length - 16, Endian.little);
      expect(
        encoder.encodeAppBars([
          const NativeStaticAppBarRequest(
            context: context,
            width: 260,
            presentation: 2,
            title: 'Docs',
            compactAlignment: 2,
            expandedAlignment: 1,
            subtitlePresent: true,
            subtitle: 'Sub',
            subtitleDirection: 2,
          ),
        ]),
        expected,
      );
      expect(
        () => encoder.encodeAppBars([
          const NativeStaticAppBarRequest(
            context: context,
            width: 260,
            presentation: 2,
            title: 'Title',
            subtitlePresent: true,
            actions: [
              NativeConfiguredButtonRequest(context: context, title: 'Save'),
            ],
          ),
        ]),
        throwsArgumentError,
      );
      final response = _hex(_response)..[4] = 15;
      expect(
        decoder
            .decodeAppBars(response, [7], [260], [2], version: 15)
            .single
            .height,
        154,
      );
      expect(
        () => decoder.decodeAppBars(response, [7], [260], [2]),
        throwsA(isA<NativelyWireFormatException>()),
      );
    },
  );

  test(
    'v15 nested framing is exactly v14 even for concrete legacy button metrics',
    () {
      const context = NativeConfiguredButtonContext(
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 3,
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
      );
      const button = NativeConfiguredButtonRequest(
        context: context,
        title: 'Save',
        iconTag: 1,
        iconSelector: '[null,"MaterialIcons",400,"normal"]',
        iconCodePoint: 0xe161,
        iconFontWeight: 400,
        iconSize: 24,
        iconGap: 8,
        iconPlacement: 1,
        iconMirror: true,
      );
      // Independent v5 concrete fields already express presence in v13.
      // v14 appends only the icon-size scale 1.0 after the content descriptor.
      final old = _hex(_mixed);
      final concrete = Uint8List.fromList([
        ...old.sublist(91, 91 + 218),
        ..._hex('000000000000f03f'),
      ]);
      ByteData.sublistView(concrete).setUint32(0, 226, Endian.little);
      final expected = Uint8List.fromList([
        ...old.sublist(0, 87),
        226,
        0,
        0,
        0,
        ...concrete,
        1,
        0,
        0,
        0,
        1,
        0,
        0,
        0,
        ...concrete,
        ..._hex('17000000000001000300000053756200000000000000000000ff00'),
      ]);
      final d = ByteData.sublistView(expected);
      d.setUint32(4, 15, Endian.little);
      d.setUint32(12, expected.length - 16, Endian.little);
      d.setUint32(16, expected.length - 16, Endian.little);
      expect(
        encoder.encodeAppBars([
          const NativeStaticAppBarRequest(
            context: context,
            width: 260,
            presentation: 2,
            title: 'Docs',
            leading: button,
            actions: [button],
            actionPresentations: [1],
            subtitlePresent: true,
            subtitle: 'Sub',
          ),
        ]),
        expected,
      );
    },
  );

  test('v12 independent plain and nested configured-button golden records', () {
    expect(
      encoder.encodeAppBars([
        const NativeStaticAppBarRequest(
          context: _context,
          width: 260,
          presentation: 2,
          title: 'Docs',
        ),
      ]),
      _hex(_plain),
    );
    expect(
      encoder.encodeAppBars([
        const NativeStaticAppBarRequest(
          context: _context,
          width: 260,
          presentation: 2,
          title: 'Docs',
          leading: _button,
          actions: [_button],
          actionPresentations: [1],
        ),
      ]),
      _hex(_mixed),
    );
    final fit = decoder.decodeAppBars(_hex(_response), [7], [260], [2]).single;
    expect(fit.width, 260);
    expect(fit.height, 154);
  });
  test(
    'capability 2 admits native standard and pinned rows without upgrading buttons',
    () {
      for (final presentation in [0, 3]) {
        const current = NativeConfiguredButtonContext(
          platform: 2,
          mappingVersion: 3,
          staticAppBarMeasurementVersion: 2,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'r',
        );
        final expected = _hex(_plain);
        // The field table places presentation immediately after the width at 55.
        expected[55] = presentation;
        expect(
          encoder.encodeAppBars([
            NativeStaticAppBarRequest(
              context: current,
              width: 260,
              presentation: presentation,
              title: 'Docs',
            ),
          ]),
          expected,
        );
        expect(
          () => encoder.encodeAppBars([
            NativeStaticAppBarRequest(
              context: _context,
              width: 260,
              presentation: presentation,
              title: 'Docs',
            ),
          ]),
          throwsArgumentError,
        );
      }
    },
  );
  test(
    'v12 response rejects version, kind, serial, reserved and invalid dimensions',
    () {
      for (final mutation in <void Function(ByteData)>[
        (d) => d.setUint32(4, 5, Endian.little),
        (d) => d.setUint16(20, 1, Endian.little),
        (d) => d.setUint16(22, 1, Endian.little),
        (d) => d.setUint64(60, 8, Endian.little),
        (d) => d.setUint64(44, 1, Endian.little),
        (d) => d.setFloat64(28, 258, Endian.little),
        (d) => d.setFloat64(36, 0, Endian.little),
        (d) => d.setFloat64(36, double.nan, Endian.little),
        (d) => d.setUint32(16, 53, Endian.little),
      ]) {
        final bytes = _hex(_response);
        mutation(ByteData.sublistView(bytes));
        expect(
          () => decoder.decodeAppBars(bytes, [7], [260], [2]),
          throwsA(isA<NativelyWireFormatException>()),
        );
      }
      expect(
        () => decoder.decodeAppBars(
          _hex(_response).sublist(0, 67),
          [7],
          [260],
          [2],
        ),
        throwsA(isA<NativelyWireFormatException>()),
      );
    },
  );
  test(
    'independent capability is required and nested iOS fields are not admitted',
    () {
      for (final version in [0, 4]) {
        expect(
          () => encoder.encodeAppBars([
            NativeStaticAppBarRequest(
              context: NativeConfiguredButtonContext(
                platform: 2,
                mappingVersion: 3,
                staticAppBarMeasurementVersion: version,
                metricContextSerial: 7,
                density: 2,
                locale: 'en',
                resourceIdentity: 'r',
              ),
              width: 260,
              presentation: 2,
              title: 'Docs',
            ),
          ]),
          throwsArgumentError,
        );
      }
      expect(
        () => encoder.encodeAppBars([
          const NativeStaticAppBarRequest(
            context: _context,
            width: 260,
            presentation: 2,
            title: 'Docs',
            leading: NativeConfiguredButtonRequest(
              context: _context,
              title: 'Save',
              iosAppearance: 10,
            ),
          ),
        ]),
        throwsArgumentError,
      );
      expect(
        () => encoder.encodeButtons([_button], version: 12),
        throwsArgumentError,
      );
      expect(
        () => encoder.encodeAppBars([
          const NativeStaticAppBarRequest(
            context: _context,
            width: double.maxFinite,
            presentation: 2,
            title: 'Docs',
          ),
        ]),
        throwsArgumentError,
      );
    },
  );
}
