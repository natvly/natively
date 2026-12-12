// Tests for NativeEnvironmentCodec binary wire format.
//
// Conforms to docs/FFI_ABI.md and Phase 10 specifications.

import 'dart:io';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:test/test.dart';

void main() {
  group('NATE root v3', () {
    Uint8List fixture() {
      final candidates = [
        File('test/fixtures/environment_root_v3.hex'),
        File('packages/natively_ffi/test/fixtures/environment_root_v3.hex'),
      ];
      final hex = candidates
          .firstWhere((file) => file.existsSync())
          .readAsStringSync()
          .replaceAll(RegExp(r'\s'), '');
      return Uint8List.fromList([
        for (var i = 0; i < hex.length; i += 2)
          int.parse(hex.substring(i, i + 2), radix: 16),
      ]);
    }

    test('independent 192-byte fixture and route v2 separation', () {
      final bytes = fixture();
      final snapshot = NativeEnvironmentCodec.decodeRoot(bytes);
      expect(snapshot.logicalWidth, 400);
      expect(snapshot.logicalHeight, 800);
      expect(snapshot.textScaleFactor, 1.25);
      expect(snapshot.platformBrightness, 1);
      expect(snapshot.highContrast, isTrue);
      expect(snapshot.disableAnimations, isTrue);
      expect(snapshot.appearanceAvailability, 7);
      expect(snapshot.hasAppearanceObservations, isTrue);
      expect(NativeEnvironmentCodec.encodeRoot(snapshot), bytes);
      final route = NativeEnvironmentCodec.encode(snapshot);
      expect(route.length, 176);
      expect(ByteData.sublistView(route).getUint32(4, Endian.little), 2);
      expect(
        NativeEnvironmentCodec.decode(route).hasAppearanceObservations,
        isFalse,
      );
      expect(
        () => NativeEnvironmentCodec.decodeRoot(route),
        throwsFormatException,
      );
      expect(() => NativeEnvironmentCodec.decode(bytes), throwsFormatException);
    });

    test('rejects unknown bits, reserved data and unavailable values', () {
      for (final change in <(int, int)>[
        (4, 2),
        (176, 2),
        (180, 4),
        (184, 8),
        (188, 1),
        (184, 6),
        (184, 5),
        (184, 3),
      ]) {
        final bytes = fixture();
        ByteData.sublistView(
          bytes,
        ).setUint32(change.$1, change.$2, Endian.little);
        expect(
          () => NativeEnvironmentCodec.decodeRoot(bytes),
          throwsFormatException,
          reason: '$change',
        );
      }
      expect(
        () => NativeEnvironmentCodec.decodeRoot(fixture().sublist(0, 191)),
        throwsFormatException,
      );
      expect(
        () => NativeEnvironmentCodec.decodeRoot(Uint8List(193)),
        throwsFormatException,
      );
    });

    test('unavailable observations have canonical zero wire values', () {
      final bytes = fixture();
      for (final offset in [176, 180, 184]) {
        ByteData.sublistView(bytes).setUint32(offset, 0, Endian.little);
      }
      final snapshot = NativeEnvironmentCodec.decodeRoot(bytes);
      expect(snapshot.hasAppearanceObservations, isTrue);
      expect(snapshot.appearanceAvailability, 0);
      expect(snapshot.highContrast, isFalse);
      expect(snapshot.disableAnimations, isFalse);
      expect(NativeEnvironmentCodec.encodeRoot(snapshot), bytes);
    });

    test('encoder rejects appearance integers before uint32 truncation', () {
      for (final fields in [
        (-1, 7),
        (0x100000001, 7),
        (1, -1),
        (1, 0x100000007),
      ]) {
        final snapshot = NativeEnvironmentSnapshot(
          logicalWidth: 400,
          logicalHeight: 800,
          devicePixelRatio: 2,
          paddingLeft: 0,
          paddingTop: 0,
          paddingRight: 0,
          paddingBottom: 0,
          viewPaddingLeft: 0,
          viewPaddingTop: 0,
          viewPaddingRight: 0,
          viewPaddingBottom: 0,
          viewInsetsLeft: 0,
          viewInsetsTop: 0,
          viewInsetsRight: 0,
          viewInsetsBottom: 0,
          orientation: 0,
          textDirection: 1,
          platformBrightness: fields.$1,
          appearanceAvailability: fields.$2,
        );
        expect(
          () => NativeEnvironmentCodec.encodeRoot(snapshot),
          throwsFormatException,
          reason: '$fields',
        );
      }
    });
  });

  group('NativeEnvironmentCodec', () {
    test('round-trips full environment snapshot with exact field values', () {
      const original = NativeEnvironmentSnapshot(
        logicalWidth: 393.0,
        logicalHeight: 852.0,
        devicePixelRatio: 3.0,
        paddingLeft: 0.0,
        paddingTop: 59.0,
        paddingRight: 0.0,
        paddingBottom: 0.0,
        viewPaddingLeft: 0.0,
        viewPaddingTop: 59.0,
        viewPaddingRight: 0.0,
        viewPaddingBottom: 34.0,
        viewInsetsLeft: 0.0,
        viewInsetsTop: 0.0,
        viewInsetsRight: 0.0,
        viewInsetsBottom: 280.0,
        systemGestureInsetsLeft: 12.0,
        systemGestureInsetsTop: 0.0,
        systemGestureInsetsRight: 12.0,
        systemGestureInsetsBottom: 24.0,
        textScaleFactor: 1.25,
        orientation: 0, // portrait
        textDirection: 1, // ltr
      );

      final encoded = NativeEnvironmentCodec.encode(original);
      expect(encoded.lengthInBytes, equals(NativeEnvironmentCodec.packetSize));

      final decoded = NativeEnvironmentCodec.decode(encoded);
      expect(decoded, equals(original));
      expect(decoded.logicalWidth, equals(393.0));
      expect(decoded.logicalHeight, equals(852.0));
      expect(decoded.devicePixelRatio, equals(3.0));
      expect(decoded.paddingTop, equals(59.0));
      expect(decoded.paddingBottom, equals(0.0));
      expect(decoded.viewInsetsBottom, equals(280.0));
      expect(decoded.systemGestureInsetsLeft, equals(12.0));
      expect(decoded.systemGestureInsetsRight, equals(12.0));
      expect(decoded.systemGestureInsetsBottom, equals(24.0));
      expect(decoded.textScaleFactor, equals(1.25));
      expect(decoded.orientation, equals(0));
      expect(decoded.textDirection, equals(1));
    });

    test('rejects any packet whose length is not exactly the NATE v2 size', () {
      final truncated = Uint8List(NativeEnvironmentCodec.packetSize - 1);
      expect(
        () => NativeEnvironmentCodec.decode(truncated),
        throwsA(isA<FormatException>()),
      );

      final oversized = Uint8List(NativeEnvironmentCodec.packetSize + 1);
      expect(
        () => NativeEnvironmentCodec.decode(oversized),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects invalid wire magic', () {
      final bytes = Uint8List(NativeEnvironmentCodec.packetSize);
      final byteData = ByteData.sublistView(bytes);
      byteData.setUint32(0, 0x12345678, Endian.little); // Wrong magic
      byteData.setUint32(4, NativeEnvironmentCodec.version, Endian.little);

      expect(
        () => NativeEnvironmentCodec.decode(bytes),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects unsupported wire version', () {
      final bytes = Uint8List(NativeEnvironmentCodec.packetSize);
      final byteData = ByteData.sublistView(bytes);
      byteData.setUint32(0, NativeEnvironmentCodec.magic, Endian.little);
      byteData.setUint32(4, 999, Endian.little); // Unsupported version

      expect(
        () => NativeEnvironmentCodec.decode(bytes),
        throwsA(isA<FormatException>()),
      );
    });

    test('equality and hashCode', () {
      const a = NativeEnvironmentSnapshot(
        logicalWidth: 400,
        logicalHeight: 800,
        devicePixelRatio: 2,
        paddingLeft: 0,
        paddingTop: 40,
        paddingRight: 0,
        paddingBottom: 20,
        viewPaddingLeft: 0,
        viewPaddingTop: 40,
        viewPaddingRight: 0,
        viewPaddingBottom: 20,
        viewInsetsLeft: 0,
        viewInsetsTop: 0,
        viewInsetsRight: 0,
        viewInsetsBottom: 0,
        orientation: 0,
        textDirection: 1,
      );

      const b = NativeEnvironmentSnapshot(
        logicalWidth: 400,
        logicalHeight: 800,
        devicePixelRatio: 2,
        paddingLeft: 0,
        paddingTop: 40,
        paddingRight: 0,
        paddingBottom: 20,
        viewPaddingLeft: 0,
        viewPaddingTop: 40,
        viewPaddingRight: 0,
        viewPaddingBottom: 20,
        viewInsetsLeft: 0,
        viewInsetsTop: 0,
        viewInsetsRight: 0,
        viewInsetsBottom: 0,
        orientation: 0,
        textDirection: 1,
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('rejects NaN or infinity in float fields', () {
      final valid = NativeEnvironmentCodec.encode(
        const NativeEnvironmentSnapshot(
          logicalWidth: 393,
          logicalHeight: 852,
          devicePixelRatio: 3,
          paddingLeft: 0,
          paddingTop: 47,
          paddingRight: 0,
          paddingBottom: 34,
          viewPaddingLeft: 0,
          viewPaddingTop: 47,
          viewPaddingRight: 0,
          viewPaddingBottom: 34,
          viewInsetsLeft: 0,
          viewInsetsTop: 0,
          viewInsetsRight: 0,
          viewInsetsBottom: 0,
          orientation: 0,
          textDirection: 1,
        ),
      );

      // Mutate width (offset 8) to NaN
      final nanBytes = Uint8List.fromList(valid);
      ByteData.sublistView(nanBytes).setFloat64(8, double.nan, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(nanBytes),
        throwsA(isA<FormatException>()),
      );

      // Mutate height (offset 16) to infinity
      final infBytes = Uint8List.fromList(valid);
      ByteData.sublistView(
        infBytes,
      ).setFloat64(16, double.infinity, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(infBytes),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects non-positive viewport dimensions and non-positive DPR', () {
      final valid = NativeEnvironmentCodec.encode(
        const NativeEnvironmentSnapshot(
          logicalWidth: 393,
          logicalHeight: 852,
          devicePixelRatio: 3,
          paddingLeft: 0,
          paddingTop: 0,
          paddingRight: 0,
          paddingBottom: 0,
          viewPaddingLeft: 0,
          viewPaddingTop: 0,
          viewPaddingRight: 0,
          viewPaddingBottom: 0,
          viewInsetsLeft: 0,
          viewInsetsTop: 0,
          viewInsetsRight: 0,
          viewInsetsBottom: 0,
          orientation: 0,
          textDirection: 1,
        ),
      );

      // Negative width
      final negWidth = Uint8List.fromList(valid);
      ByteData.sublistView(negWidth).setFloat64(8, -10.0, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(negWidth),
        throwsA(isA<FormatException>()),
      );

      // Zero width
      final zeroWidth = Uint8List.fromList(valid);
      ByteData.sublistView(zeroWidth).setFloat64(8, 0.0, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(zeroWidth),
        throwsA(isA<FormatException>()),
      );

      // Zero DPR
      final zeroDpr = Uint8List.fromList(valid);
      ByteData.sublistView(zeroDpr).setFloat64(24, 0.0, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(zeroDpr),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects negative inset values', () {
      final valid = NativeEnvironmentCodec.encode(
        const NativeEnvironmentSnapshot(
          logicalWidth: 393,
          logicalHeight: 852,
          devicePixelRatio: 3,
          paddingLeft: 0,
          paddingTop: 0,
          paddingRight: 0,
          paddingBottom: 0,
          viewPaddingLeft: 0,
          viewPaddingTop: 0,
          viewPaddingRight: 0,
          viewPaddingBottom: 0,
          viewInsetsLeft: 0,
          viewInsetsTop: 0,
          viewInsetsRight: 0,
          viewInsetsBottom: 0,
          orientation: 0,
          textDirection: 1,
        ),
      );

      final negPad = Uint8List.fromList(valid);
      ByteData.sublistView(negPad).setFloat64(32, -5.0, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(negPad),
        throwsA(isA<FormatException>()),
      );
    });

    test(
      'rejects insets that do not satisfy padding = max(viewPadding - viewInsets, 0)',
      () {
        final valid = NativeEnvironmentCodec.encode(
          const NativeEnvironmentSnapshot(
            logicalWidth: 393,
            logicalHeight: 852,
            devicePixelRatio: 3,
            paddingLeft: 0,
            paddingTop: 50,
            paddingRight: 0,
            paddingBottom: 20,
            viewPaddingLeft: 0,
            viewPaddingTop: 50,
            viewPaddingRight: 0,
            viewPaddingBottom: 30,
            viewInsetsLeft: 0,
            viewInsetsTop: 0,
            viewInsetsRight: 0,
            viewInsetsBottom: 10,
            orientation: 0,
            textDirection: 1,
          ),
        );

        // Expected bottom padding is 20 (= 30 - 10). Mutating it to 25 would
        // have passed the old padding <= viewPadding check but is semantically wrong.
        final inconsistent = Uint8List.fromList(valid);
        ByteData.sublistView(inconsistent).setFloat64(56, 25.0, Endian.little);
        expect(
          () => NativeEnvironmentCodec.decode(inconsistent),
          throwsA(isA<FormatException>()),
        );
      },
    );

    test('rejects invalid orientation and text direction enums', () {
      final valid = NativeEnvironmentCodec.encode(
        const NativeEnvironmentSnapshot(
          logicalWidth: 393,
          logicalHeight: 852,
          devicePixelRatio: 3,
          paddingLeft: 0,
          paddingTop: 0,
          paddingRight: 0,
          paddingBottom: 0,
          viewPaddingLeft: 0,
          viewPaddingTop: 0,
          viewPaddingRight: 0,
          viewPaddingBottom: 0,
          viewInsetsLeft: 0,
          viewInsetsTop: 0,
          viewInsetsRight: 0,
          viewInsetsBottom: 0,
          orientation: 0,
          textDirection: 1,
        ),
      );

      final badOrient = Uint8List.fromList(valid);
      ByteData.sublistView(badOrient).setUint32(128, 5, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(badOrient),
        throwsA(isA<FormatException>()),
      );

      final badDir = Uint8List.fromList(valid);
      ByteData.sublistView(badDir).setUint32(132, 2, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(badDir),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects non-positive text scale factor', () {
      final valid = NativeEnvironmentCodec.encode(
        const NativeEnvironmentSnapshot(
          logicalWidth: 393,
          logicalHeight: 852,
          devicePixelRatio: 3,
          paddingLeft: 0,
          paddingTop: 0,
          paddingRight: 0,
          paddingBottom: 0,
          viewPaddingLeft: 0,
          viewPaddingTop: 0,
          viewPaddingRight: 0,
          viewPaddingBottom: 0,
          viewInsetsLeft: 0,
          viewInsetsTop: 0,
          viewInsetsRight: 0,
          viewInsetsBottom: 0,
          orientation: 0,
          textDirection: 1,
        ),
      );

      final zeroScale = Uint8List.fromList(valid);
      ByteData.sublistView(zeroScale).setFloat64(168, 0.0, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(zeroScale),
        throwsA(isA<FormatException>()),
      );
    });

    test('rejects orientation that disagrees with viewport dimensions', () {
      final valid = NativeEnvironmentCodec.encode(
        const NativeEnvironmentSnapshot(
          logicalWidth: 393,
          logicalHeight: 852,
          devicePixelRatio: 3,
          paddingLeft: 0,
          paddingTop: 0,
          paddingRight: 0,
          paddingBottom: 0,
          viewPaddingLeft: 0,
          viewPaddingTop: 0,
          viewPaddingRight: 0,
          viewPaddingBottom: 0,
          viewInsetsLeft: 0,
          viewInsetsTop: 0,
          viewInsetsRight: 0,
          viewInsetsBottom: 0,
          orientation: 0,
          textDirection: 1,
        ),
      );

      final badOrientation = Uint8List.fromList(valid);
      ByteData.sublistView(badOrientation).setUint32(128, 1, Endian.little);
      expect(
        () => NativeEnvironmentCodec.decode(badOrientation),
        throwsA(isA<FormatException>()),
      );
    });
  });
}
