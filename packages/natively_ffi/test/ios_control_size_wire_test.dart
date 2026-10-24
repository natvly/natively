import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

void main() {
  const encoder = NativelyMeasurementEncoder();
  NativeConfiguredButtonRequest request(
    int size, {
    int mapping = 6,
    int platform = 1,
    int family = 2,
    int appearance = 0,
    int cornerStyle = 0,
  }) => NativeConfiguredButtonRequest(
    context: NativeConfiguredButtonContext(
      platform: platform,
      mappingVersion: mapping,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'r',
    ),
    title: '',
    family: family,
    iosControlSize: size,
    iosAppearance: appearance,
    iosCornerStyle: cornerStyle,
  );

  test('v9 assigns appearance and corner bytes and validates platform', () {
    final bytes = encoder.encodeButtons([
      request(4, mapping: 7, appearance: 12, cornerStyle: 6),
    ]);
    expect(bytes[4], 9);
    expect(bytes.sublist(116, 119), [4, 12, 6]);
    for (final invalid in [
      request(0, appearance: 1),
      request(0, mapping: 7, platform: 2, appearance: 1),
      request(0, mapping: 7, family: 1, cornerStyle: 1),
      request(0, mapping: 7, appearance: 13),
      request(0, mapping: 7, cornerStyle: 7),
    ]) {
      expect(() => encoder.encodeButtons([invalid]), throwsArgumentError);
    }
  });

  test(
    'v8 uses only the assigned reserved byte; old Android bytes stay zero',
    () {
      final omitted = encoder.encodeButtons([request(0)]);
      for (var size = 1; size <= 4; size++) {
        final explicit = encoder.encodeButtons([request(size)]);
        final differences = <int>[
          for (var i = 0; i < omitted.length; i++)
            if (omitted[i] != explicit[i]) i,
        ];
        // Header 16 + pre-brightness fields 96 + resource/locale 3 + brightness 1.
        expect(differences, [116]);
        expect(explicit[116], size);
        expect(explicit[4], 8);
      }
      final android = encoder.encodeButtons([
        request(0, mapping: 3, platform: 2),
      ]);
      expect(android[4], 5);
      expect(android.sublist(116, 119), [0, 0, 0]);
    },
  );

  test(
    'rejects unavailable versions, Android, wrong family and invalid size',
    () {
      for (final invalid in [
        request(1, mapping: 5),
        request(1, platform: 2),
        request(1, family: 1),
        request(-1),
        request(5),
      ]) {
        expect(() => encoder.encodeButtons([invalid]), throwsArgumentError);
      }
    },
  );
}
