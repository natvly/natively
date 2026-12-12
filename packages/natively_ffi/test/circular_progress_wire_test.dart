import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const context = NativeConfiguredButtonContext(
  platform: 2,
  mappingVersion: 3,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
  circularProgressVersion: 1,
);

Uint8List hex(String value) => Uint8List.fromList([
  for (var i = 0; i < value.length; i += 2)
    int.parse(value.substring(i, i + 2), radix: 16),
]);

const optionsContext = NativeConfiguredButtonContext(
  platform: 2,
  mappingVersion: 3,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
  circularProgressVersion: 2,
);

void main() {
  test(
    'shared UIKit metrics normalize to canonical activity bytes after validation',
    () {
      const ios = NativeConfiguredButtonContext(
        platform: 1,
        mappingVersion: 1,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'r',
        circularProgressVersion: 2,
      );
      const encoder = NativelyMeasurementEncoder();
      expect(
        encoder.encodeProgress([
          const NativeProgressIndicatorRequest(
            context: ios,
            determinate: true,
            strokeWidth: 3,
            trackGap: 2,
          ),
        ]),
        encoder.encodeProgress([
          const NativeProgressIndicatorRequest(context: ios),
        ]),
      );
      for (final stroke in [0.0, -1.0, double.nan, double.infinity]) {
        expect(
          () => encoder.encodeProgress([
            NativeProgressIndicatorRequest(context: ios, strokeWidth: stroke),
          ]),
          throwsArgumentError,
        );
      }
    },
  );

  test('v22 independent fixed wavy record and response', () {
    const encoder = NativelyMeasurementEncoder();
    final expected = hex(
      '4e41544d16000000010000005f000000'
      '5f00000004000000020000000700000000000000'
      '0100720200656e00000000000000400101000000000000'
      '00000000000000000000000000000000'
      '0000000000000000000000000000f0bf'
      '0000000000000000000000000000f0bf02000000',
    );
    expect(
      encoder.encodeProgress([
        const NativeProgressIndicatorRequest(
          context: optionsContext,
          androidVariant: 2,
        ),
      ]),
      expected,
    );
    final response = hex(
      '4e415452160000000100000034000000'
      '34000000040000000000000000000000000048400000000000004840'
      '000000000000000000000000000000000700000000000000',
    );
    const decoder = NativelyMeasurementDecoder();
    expect(decoder.decodeProgress(response, [7], version: 22).single.width, 48);
    expect(() => decoder.decodeProgress(response, [7]), throwsA(anything));
    for (final offset in [0, 4, 8, 12, 20, 22, 44, 52, 60]) {
      final bad = Uint8List.fromList(response)..[offset] ^= 1;
      expect(
        () => decoder.decodeProgress(bad, [7], version: 22),
        throwsA(anything),
      );
    }
    for (final r in [
      const NativeProgressIndicatorRequest(context: context, androidVariant: 2),
      const NativeProgressIndicatorRequest(
        context: optionsContext,
        androidVariant: 3,
      ),
      const NativeProgressIndicatorRequest(
        context: optionsContext,
        iosStyle: 2,
      ),
      const NativeProgressIndicatorRequest(
        context: optionsContext,
        androidVariant: 2,
        iosStyle: 2,
      ),
    ]) {
      expect(() => encoder.encodeProgress([r]), throwsA(anything));
    }
    expect(
      () => encoder.encodeProgress([
        const NativeProgressIndicatorRequest(context: optionsContext),
        const NativeProgressIndicatorRequest(
          context: optionsContext,
          androidVariant: 2,
        ),
      ]),
      throwsArgumentError,
    );
  });
  const encoder = NativelyMeasurementEncoder();
  const decoder = NativelyMeasurementDecoder();

  test('v20 independent indeterminate record, no optional geometry', () {
    // Fixed 88 bytes plus resource r and locale en. Unbounded maxima are -1.
    expect(
      encoder.encodeProgress([
        const NativeProgressIndicatorRequest(context: context),
      ]),
      hex(
        '4e41544d14000000010000005b000000'
        '5b00000004000000010000000700000000000000'
        '0100720200656e00000000000000400101000000000000'
        '00000000000000000000000000000000'
        '0000000000000000000000000000f0bf'
        '0000000000000000000000000000f0bf',
      ),
    );
  });

  test('v20 result reserved bytes, kind, serial and envelope are checked', () {
    final valid = hex(
      '4e415452140000000100000034000000'
      '34000000040000000000000000000000000034400000000000003440'
      '000000000000000000000000000000000700000000000000',
    );
    expect(decoder.decodeProgress(valid, [7]).single.width, 20);
    for (final offset in [0, 4, 8, 12, 20, 22, 44, 52, 60]) {
      final malformed = Uint8List.fromList(valid)..[offset] ^= 1;
      expect(() => decoder.decodeProgress(malformed, [7]), throwsA(anything));
    }
  });

  test('unknown capability and invalid geometry reject before encoding', () {
    for (final stroke in [0.0, -1.0, double.nan, double.infinity]) {
      expect(
        () => encoder.encodeProgress([
          NativeProgressIndicatorRequest(context: context, strokeWidth: stroke),
        ]),
        throwsArgumentError,
      );
    }
  });
}
