import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

const _context = NativeConfiguredButtonContext(
  platform: 2,
  mappingVersion: 3,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'r',
  staticAppBarMeasurementVersion: 4,
  appBarSubtreeVersion: 1,
  appBarSearchVersion: 1,
);

Uint8List _hex(String value) => Uint8List.fromList([
  for (var i = 0; i < value.length; i += 2)
    int.parse(value.substring(i, i + 2), radix: 16),
]);

void main() {
  const encoder = NativelyMeasurementEncoder();
  NativeStaticAppBarRequest request(
    List<NativeAppBarSubtreeSize> subtrees, {
    NativeConfiguredButtonContext context = _context,
  }) => NativeStaticAppBarRequest(
    context: context,
    width: 260,
    presentation: 0,
    title: '',
    subtrees: subtrees,
  );

  test('v19 retains the v18 prefix and appends the independent sizing table', () {
    // Field table: one passive leading, 32x32; one title, 120x40. No buttons,
    // subtitle, search, placement or entry. No encoder-generated expectations.
    final expected = _hex(
      '4e41544d130000000100000099000000'
      '9900000003000000070000000000000000000000000000400100020072656e'
      '000000000040704000010100000000000000f03f0000000000000000000000000000ff00'
      '0000000000000000'
      '14000000000000000000000000000000000000000000ff00'
      '000000000000'
      '2c00000001000200'
      '0000000000000000000040400000000000004040'
      '010000000000000000005e400000000000004440',
    );
    final actual = encoder.encodeAppBars([
      request(const [
        NativeAppBarSubtreeSize(role: 0, mode: 0, width: 32, height: 32),
        NativeAppBarSubtreeSize(role: 1, mode: 0, width: 120, height: 40),
      ]),
    ]);
    expect(actual, expected);
  });

  test(
    'rejects malformed, duplicate, unordered and mismatched descriptors',
    () {
      const leading = NativeAppBarSubtreeSize(
        role: 0,
        mode: 0,
        width: 32,
        height: 32,
      );
      for (final entries in [
        [leading, leading],
        [
          const NativeAppBarSubtreeSize(role: 1, mode: 0, width: 1, height: 1),
          leading,
        ],
        [const NativeAppBarSubtreeSize(role: 3, mode: 0, width: 1, height: 1)],
        [const NativeAppBarSubtreeSize(role: 1, mode: 1, width: 1, height: 1)],
        [const NativeAppBarSubtreeSize(role: 2, mode: 0, width: 1, height: 1)],
        [const NativeAppBarSubtreeSize(role: 0, mode: 0, width: -1, height: 1)],
        [
          const NativeAppBarSubtreeSize(
            role: 0,
            mode: 0,
            width: double.infinity,
            height: 1,
          ),
        ],
        [const NativeAppBarSubtreeSize(role: 2, mode: 1, width: 1, height: 1)],
      ]) {
        expect(
          () => encoder.encodeAppBars([request(entries)]),
          throwsArgumentError,
        );
      }
    },
  );

  test('missing hosting capability fails before exchange', () {
    expect(
      () => encoder.encodeAppBars([
        request(
          const [
            NativeAppBarSubtreeSize(role: 0, mode: 0, width: 32, height: 32),
          ],
          context: const NativeConfiguredButtonContext(
            platform: 2,
            mappingVersion: 3,
            metricContextSerial: 7,
            density: 2,
            locale: 'en',
            resourceIdentity: 'r',
            staticAppBarMeasurementVersion: 4,
            appBarSearchVersion: 1,
          ),
        ),
      ]),
      throwsUnsupportedError,
    );
  });
}
