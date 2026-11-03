import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

Uint8List _hex(String value) => Uint8List.fromList([
  for (var i = 0; i < value.length; i += 2)
    int.parse(value.substring(i, i + 2), radix: 16),
]);

NativeConfiguredButtonContext _context({int passive = 1, int fitting = 5}) =>
    NativeConfiguredButtonContext(
      platform: 2,
      mappingVersion: 3,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'r',
      appBarSubtreeVersion: 1,
      passiveAppBarActionsVersion: passive,
      staticAppBarMeasurementVersion: fitting,
    );

NativeStaticAppBarRequest _request({
  int passive = 1,
  int fitting = 5,
  List<NativeAppBarSubtreeSize>? subtrees,
}) => NativeStaticAppBarRequest(
  context: _context(passive: passive, fitting: fitting),
  width: 260,
  presentation: 0,
  title: '',
  actions: const [null],
  actionPresentations: const [3],
  subtrees:
      subtrees ??
      const [NativeAppBarSubtreeSize(role: 2, mode: 0, width: 20, height: 20)],
);

void main() {
  const encoder = NativelyMeasurementEncoder();
  test('independent v21 passive action has zero nested button, format two', () {
    // v18 prefix, presentation 3 with zero nested length, format-2 subtree.
    final expected = _hex(
      '4e41544d15000000010000008d000000'
      '8d00000003000000070000000000000000000000000000400100020072656e'
      '000000000040704000010100000000000000f03f0000000000000000000000000000ff00'
      '00000000010000000300000000000000'
      '14000000000000000000000000000000000000000000ff00'
      '000000000000'
      '1800000002000100'
      '0200000000000000000034400000000000003440',
    );
    expect(encoder.encodeAppBars([_request()]), expected);
  });
  test('passive capability is independent and requires intrinsic five', () {
    for (final capability in [0, 2, 99]) {
      expect(
        () => encoder.encodeAppBars([_request(passive: capability)]),
        throwsUnsupportedError,
      );
    }
    expect(
      () => encoder.encodeAppBars([_request(fitting: 4)]),
      throwsUnsupportedError,
    );
  });
  test('passive descriptor and no-button action must be bijective', () {
    expect(
      () => encoder.encodeAppBars([_request(subtrees: [])]),
      throwsArgumentError,
    );
    expect(
      () => encoder.encodeAppBars([
        _request(
          subtrees: const [
            NativeAppBarSubtreeSize(role: 2, mode: 1, width: 20, height: 20),
          ],
        ),
      ]),
      throwsArgumentError,
    );
  });
}
