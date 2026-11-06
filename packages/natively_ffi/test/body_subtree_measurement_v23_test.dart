import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

NativeConfiguredButtonRequest _request({
  int platform = 2,
  double? width = 32,
  double? height = 24,
  int family = 2,
  int typography = 0,
  double fontSize = 14,
  int fontWeight = 400,
  int fontStyle = 0,
  bool mirror = false,
}) => NativeConfiguredButtonRequest(
  context: NativeConfiguredButtonContext(
    platform: platform,
    mappingVersion: platform == 1 ? 9 : 3,
    metricContextSerial: 7,
    density: 2,
    locale: 'en',
    resourceIdentity: 'r',
    appBarSubtreeVersion: 2,
  ),
  title: '',
  family: family,
  typographyVersion: typography,
  fontSize: fontSize,
  fontWeight: fontWeight,
  fontStyle: fontStyle,
  iconMirror: mirror,
  preferredContentWidth: width,
  preferredContentHeight: height,
);

void main() {
  const encoder = NativelyMeasurementEncoder();

  test(
    'v23 field table has concrete typography, empty content and preferred extent',
    () {
      for (final platform in [1, 2]) {
        final bytes = encoder.encodeButtons([_request(platform: platform)]);
        final data = ByteData.sublistView(bytes);
        // E2: envelope 16; record 136 + r/en strings 3 + empty content 40 + extent 16.
        expect(bytes.length, 211);
        expect(bytes.take(4), [0x4e, 0x41, 0x54, 0x4d]);
        expect(data.getUint32(4, Endian.little), 23);
        expect(data.getUint32(8, Endian.little), 1);
        expect(data.getUint32(12, Endian.little), 195);
        expect(data.getUint32(16, Endian.little), 195);
        expect(bytes.sublist(155, 195), List.filled(40, 0));
        expect(data.getFloat64(195, Endian.little), 32);
        expect(data.getFloat64(203, Endian.little), 24);
        expect(
          () => encoder.encodeButtons([
            _request(platform: platform),
          ], version: platform == 1 ? 11 : 5),
          throwsArgumentError,
        );
      }
    },
  );

  test(
    'v23 rejects unpaired, nonfinite, noncanonical or optional typography inputs',
    () {
      for (final request in [
        _request(height: null),
        _request(width: null),
        _request(width: -1),
        _request(height: double.nan),
        _request(width: double.infinity),
        _request(width: 0x40000000.toDouble()),
        _request(family: 1),
        _request(typography: 1),
        _request(fontSize: 0),
        _request(fontWeight: 0),
        _request(fontStyle: 255),
        _request(mirror: true),
      ]) {
        expect(
          () => encoder.encodeButtons([request], version: 23),
          throwsArgumentError,
        );
      }
      expect(
        () => encoder.encodeButtons([_request(width: 0, height: 0)]),
        returnsNormally,
      );
    },
  );
}
