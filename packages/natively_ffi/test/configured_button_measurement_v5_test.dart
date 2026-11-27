import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

// Independently assembled from ADR-0037 H4's offsets, not the encoder.
const _plain =
    '4e41544d0500000001000000da000000da00000001000000010001000300000007000000000000000100720200656e000000000000004004005361766500000000000000002c409001000100000000000000000000f03f0000000000000000000000000000f0bf0000000000000000000000000000f0bf01000000000000000000000000000000000000000000000000000000000000000000000000000000000101010000000061e10000000000000000384000000000000020402300000090010000000000005b6e756c6c2c224d6174657269616c49636f6e73222c3430302c226e6f726d616c225d';
const _rich =
    '4e41544d0500000001000000050100000501000001000000010001000300000007000000000000000100720200656e0000000000000040050041f09f90a600000000000000002c409001000100000000000000000000f03f0000000000000000000000000000f0bf0000000000000000000000000000f0bf01000000000000000000000000000000000000000000000000000000000000000000000000000000010101010200000061e100000000000000003840000000000000204023000000900100002a0000005b6e756c6c2c224d6174657269616c49636f6e73222c3430302c226e6f726d616c225d00000000010000000000000000002c40900100000001000000030000000000000000003240bc02000000';

Uint8List _hex(String value) => Uint8List.fromList([
  for (var offset = 0; offset < value.length; offset += 2)
    int.parse(value.substring(offset, offset + 2), radix: 16),
]);

const _context = NativeConfiguredButtonContext(
  platform: 1,
  mappingVersion: 3,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
);

NativeConfiguredButtonRequest _request({
  bool rich = false,
  double iconSize = 24,
}) => NativeConfiguredButtonRequest(
  context: _context,
  title: rich ? 'A🐦' : 'Save',
  titleMode: rich ? 1 : 0,
  spans: rich
      ? const [
          NativeMeasurementSpan(
            start: 0,
            end: 1,
            fontSize: 14,
            fontWeight: 400,
          ),
          NativeMeasurementSpan(
            start: 1,
            end: 3,
            fontSize: 18,
            fontWeight: 700,
          ),
        ]
      : const [],
  iconTag: 1,
  iconSelector: '[null,"MaterialIcons",400,"normal"]',
  iconCodePoint: 0xe161,
  iconFontWeight: 400,
  iconSize: iconSize,
  iconGap: 8,
  iconPlacement: 1,
  iconMirror: true,
);

void main() {
  const encoder = NativelyMeasurementEncoder();

  test('icon profiles use the existing v5 family fields without a title', () {
    for (var profile = 1; profile <= 4; profile++) {
      final bytes = encoder.encodeButtons([
        NativeConfiguredButtonRequest(
          context: _context,
          family: 2,
          style: profile,
          title: '',
          iconTag: 1,
          iconSelector: '[null,"MaterialIcons",400,"normal"]',
          iconCodePoint: 0xe161,
          iconFontWeight: 400,
          iconSize: 24,
        ),
      ]);
      final data = ByteData.sublistView(bytes);
      expect(data.getUint16(4, Endian.little), 5);
      expect(data.getUint16(24, Endian.little), 2);
      expect(data.getUint16(26, Endian.little), profile);
    }
    for (final profile in [0, 5]) {
      expect(
        () => encoder.encodeButtons([
          NativeConfiguredButtonRequest(
            context: _context,
            family: 2,
            style: profile,
            title: '',
          ),
        ]),
        throwsArgumentError,
      );
    }
    expect(
      () => encoder.encodeButtons([
        const NativeConfiguredButtonRequest(
          context: _context,
          family: 2,
          title: 'Not an icon-only title',
        ),
      ]),
      throwsArgumentError,
    );
  });

  test('v5 plain title and glyph exact independent bytes', () {
    expect(encoder.encodeButtons([_request()]), _hex(_plain));
  });

  test('label variants preserve the wire shape and require host support', () {
    NativeConfiguredButtonRequest label(int profile, int capability) =>
        NativeConfiguredButtonRequest(
          context: NativeConfiguredButtonContext(
            platform: 2,
            mappingVersion: 3,
            metricContextSerial: 7,
            density: 2,
            locale: 'en',
            resourceIdentity: 'r',
            labelButtonVariantsVersion: capability,
          ),
          title: 'Save',
          style: profile,
        );

    final legacy = encoder.encodeButtons([label(1, 0)]);
    expect(encoder.encodeButtons([label(1, 1)]), legacy);
    for (final profile in [2, 3, 4, 5]) {
      final expected = Uint8List.fromList(legacy);
      // Existing NATM v5 button profile field follows the family at byte 24.
      ByteData.sublistView(expected).setUint16(26, profile, Endian.little);
      expect(encoder.encodeButtons([label(profile, 1)]), expected);
      for (final capability in [0, 2]) {
        expect(
          () => encoder.encodeButtons([label(profile, capability)]),
          throwsArgumentError,
        );
      }
    }
    expect(() => encoder.encodeButtons([label(6, 1)]), throwsArgumentError);
  });

  test('v5 UTF-16 rich runs and glyph exact independent bytes', () {
    expect(encoder.encodeButtons([_request(rich: true)]), _hex(_rich));
  });

  test(
    'zero-size glyph preserves its validated face and exact wire fields',
    () {
      final expected = _hex(_plain);
      // Envelope 16 + v4 record prefix 143 + icon-size offset 12.
      ByteData.sublistView(expected).setFloat64(171, 0, Endian.little);
      expect(encoder.encodeButtons([_request(iconSize: 0)]), expected);
    },
  );

  test('v5 context has unchanged kind-zero shape', () {
    expect(
      encoder.encodeButtonContext(version: 5),
      _hex('4e41544d05000000010000000c0000000c0000000000000001000100'),
    );
  });

  test('legacy versions reject H4 content instead of losing it', () {
    expect(
      () => encoder.encodeButtons([_request()], version: 4),
      throwsArgumentError,
    );
    expect(
      () => encoder.encodeButtons([_request()], version: 3),
      throwsArgumentError,
    );
  });
}
