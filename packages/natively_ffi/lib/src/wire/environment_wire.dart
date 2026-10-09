// Binary wire codec for native environment snapshots.
//
// Conforms to docs/FFI_ABI.md and Phase 10 architecture specifications.

import 'dart:typed_data';

import 'package:natively_native_model/natively_native_model.dart';

export 'package:natively_native_model/natively_native_model.dart'
    show NativeEnvironmentSnapshot;

/// Codec for encoding and decoding binary environment snapshots (`NATE`).
///
/// NATE v2 is a fixed 176-byte little-endian packet:
/// - 0x00: uint32 magic (`NATE`)
/// - 0x04: uint32 wire version (`2`)
/// - 0x08..0x78: viewport/DPR/padding/viewPadding/viewInsets Float64 fields
/// - 0x80: uint32 orientation (`0=portrait`, `1=landscape`)
/// - 0x84: uint32 textDirection (`0=rtl`, `1=ltr`)
/// - 0x88..0xA0: systemGestureInsets Float64 fields
/// - 0xA8: Float64 textScaleFactor
class NativeEnvironmentCodec {
  /// 'NATE' in ASCII / uint32 little endian.
  static const int magic = 0x4554414E;

  /// Current environment binary format version.
  ///
  /// v2 adds system gesture insets and platform text scale while retaining the
  /// existing viewport/inset/orientation fields from v1.
  static const int version = 2;

  /// Packet length in bytes.
  static const int packetSize = 176;

  /// Application-root environment contract; route metrics remain v2.
  static const int rootVersion = 3;
  static const int rootPacketSize = 192;

  /// Encodes the root snapshot, validating the approved availability contract.
  static Uint8List encodeRoot(NativeEnvironmentSnapshot snapshot) {
    if (snapshot.platformBrightness < 0 ||
        snapshot.platformBrightness > 1 ||
        snapshot.appearanceAvailability < 0 ||
        snapshot.appearanceAvailability > 7) {
      throw const FormatException('Invalid root appearance fields');
    }
    final bytes = _encode(snapshot, root: true);
    decodeRoot(bytes);
    return bytes;
  }

  /// Encodes [snapshot] into a fixed-size NATE v2 binary packet.
  static Uint8List encode(NativeEnvironmentSnapshot snapshot) {
    return _encode(snapshot, root: false);
  }

  static Uint8List _encode(
    NativeEnvironmentSnapshot snapshot, {
    required bool root,
  }) {
    final byteData = ByteData(root ? rootPacketSize : packetSize);
    byteData.setUint32(0, magic, Endian.little);
    byteData.setUint32(4, root ? rootVersion : version, Endian.little);

    byteData.setFloat64(8, snapshot.logicalWidth, Endian.little);
    byteData.setFloat64(16, snapshot.logicalHeight, Endian.little);
    byteData.setFloat64(24, snapshot.devicePixelRatio, Endian.little);

    byteData.setFloat64(32, snapshot.paddingLeft, Endian.little);
    byteData.setFloat64(40, snapshot.paddingTop, Endian.little);
    byteData.setFloat64(48, snapshot.paddingRight, Endian.little);
    byteData.setFloat64(56, snapshot.paddingBottom, Endian.little);

    byteData.setFloat64(64, snapshot.viewPaddingLeft, Endian.little);
    byteData.setFloat64(72, snapshot.viewPaddingTop, Endian.little);
    byteData.setFloat64(80, snapshot.viewPaddingRight, Endian.little);
    byteData.setFloat64(88, snapshot.viewPaddingBottom, Endian.little);

    byteData.setFloat64(96, snapshot.viewInsetsLeft, Endian.little);
    byteData.setFloat64(104, snapshot.viewInsetsTop, Endian.little);
    byteData.setFloat64(112, snapshot.viewInsetsRight, Endian.little);
    byteData.setFloat64(120, snapshot.viewInsetsBottom, Endian.little);

    byteData.setUint32(128, snapshot.orientation, Endian.little);
    byteData.setUint32(132, snapshot.textDirection, Endian.little);

    byteData.setFloat64(136, snapshot.systemGestureInsetsLeft, Endian.little);
    byteData.setFloat64(144, snapshot.systemGestureInsetsTop, Endian.little);
    byteData.setFloat64(152, snapshot.systemGestureInsetsRight, Endian.little);
    byteData.setFloat64(160, snapshot.systemGestureInsetsBottom, Endian.little);
    byteData.setFloat64(168, snapshot.textScaleFactor, Endian.little);

    if (root) {
      byteData.setUint32(176, snapshot.platformBrightness, Endian.little);
      byteData.setUint32(
        180,
        (snapshot.highContrast ? 1 : 0) | (snapshot.disableAnimations ? 2 : 0),
        Endian.little,
      );
      byteData.setUint32(184, snapshot.appearanceAvailability, Endian.little);
      // ByteData initializes the reserved uint32 at 188 to zero.
    }
    return byteData.buffer.asUint8List();
  }

  /// Decodes an exact-size NATE v2 packet into a [NativeEnvironmentSnapshot].
  static NativeEnvironmentSnapshot decode(Uint8List bytes) {
    return _decode(bytes, root: false);
  }

  /// Decodes only the approved root contract; legacy root v2 fails loudly.
  static NativeEnvironmentSnapshot decodeRoot(Uint8List bytes) {
    return _decode(bytes, root: true);
  }

  static NativeEnvironmentSnapshot _decode(
    Uint8List bytes, {
    required bool root,
  }) {
    final expectedSize = root ? rootPacketSize : packetSize;
    final expectedVersion = root ? rootVersion : version;
    if (bytes.lengthInBytes != expectedSize) {
      throw FormatException(
        'Malformed environment packet: expected exactly $expectedSize bytes, got ${bytes.lengthInBytes}',
      );
    }

    final byteData = ByteData.sublistView(bytes);
    final packetMagic = byteData.getUint32(0, Endian.little);
    if (packetMagic != magic) {
      throw FormatException(
        'Malformed environment packet: invalid magic 0x${packetMagic.toRadixString(16)}, expected 0x${magic.toRadixString(16)}',
      );
    }

    final packetVersion = byteData.getUint32(4, Endian.little);
    if (packetVersion != expectedVersion) {
      throw FormatException(
        'Unsupported environment packet version: $packetVersion, expected $expectedVersion',
      );
    }

    var platformBrightness = 0;
    var preferences = 0;
    var availability = 0;
    if (root) {
      platformBrightness = byteData.getUint32(176, Endian.little);
      preferences = byteData.getUint32(180, Endian.little);
      availability = byteData.getUint32(184, Endian.little);
      if (platformBrightness > 1 ||
          preferences & ~3 != 0 ||
          availability & ~7 != 0 ||
          byteData.getUint32(188, Endian.little) != 0 ||
          (availability & 1 == 0 && platformBrightness != 0) ||
          (availability & 2 == 0 && preferences & 1 != 0) ||
          (availability & 4 == 0 && preferences & 2 != 0)) {
        throw const FormatException(
          'Malformed NATE v3 appearance observations',
        );
      }
    }

    final logicalWidth = byteData.getFloat64(8, Endian.little);
    final logicalHeight = byteData.getFloat64(16, Endian.little);
    final devicePixelRatio = byteData.getFloat64(24, Endian.little);
    final paddingLeft = byteData.getFloat64(32, Endian.little);
    final paddingTop = byteData.getFloat64(40, Endian.little);
    final paddingRight = byteData.getFloat64(48, Endian.little);
    final paddingBottom = byteData.getFloat64(56, Endian.little);
    final viewPaddingLeft = byteData.getFloat64(64, Endian.little);
    final viewPaddingTop = byteData.getFloat64(72, Endian.little);
    final viewPaddingRight = byteData.getFloat64(80, Endian.little);
    final viewPaddingBottom = byteData.getFloat64(88, Endian.little);
    final viewInsetsLeft = byteData.getFloat64(96, Endian.little);
    final viewInsetsTop = byteData.getFloat64(104, Endian.little);
    final viewInsetsRight = byteData.getFloat64(112, Endian.little);
    final viewInsetsBottom = byteData.getFloat64(120, Endian.little);
    final orientation = byteData.getUint32(128, Endian.little);
    final textDirection = byteData.getUint32(132, Endian.little);
    final systemGestureInsetsLeft = byteData.getFloat64(136, Endian.little);
    final systemGestureInsetsTop = byteData.getFloat64(144, Endian.little);
    final systemGestureInsetsRight = byteData.getFloat64(152, Endian.little);
    final systemGestureInsetsBottom = byteData.getFloat64(160, Endian.little);
    final textScaleFactor = byteData.getFloat64(168, Endian.little);

    final floatValues = [
      logicalWidth,
      logicalHeight,
      devicePixelRatio,
      paddingLeft,
      paddingTop,
      paddingRight,
      paddingBottom,
      viewPaddingLeft,
      viewPaddingTop,
      viewPaddingRight,
      viewPaddingBottom,
      viewInsetsLeft,
      viewInsetsTop,
      viewInsetsRight,
      viewInsetsBottom,
      systemGestureInsetsLeft,
      systemGestureInsetsTop,
      systemGestureInsetsRight,
      systemGestureInsetsBottom,
      textScaleFactor,
    ];

    for (final value in floatValues) {
      if (!value.isFinite || value.isNaN) {
        throw FormatException(
          'Malformed environment packet: NaN or infinite value $value',
        );
      }
    }

    if (logicalWidth <= 0.0 || logicalHeight <= 0.0) {
      throw FormatException(
        'Malformed environment packet: non-positive viewport dimensions '
        '(${logicalWidth}x$logicalHeight)',
      );
    }

    if (devicePixelRatio <= 0.0) {
      throw FormatException(
        'Malformed environment packet: non-positive devicePixelRatio ($devicePixelRatio)',
      );
    }

    if (textScaleFactor <= 0.0) {
      throw FormatException(
        'Malformed environment packet: non-positive textScaleFactor ($textScaleFactor)',
      );
    }

    final insetValues = [
      paddingLeft,
      paddingTop,
      paddingRight,
      paddingBottom,
      viewPaddingLeft,
      viewPaddingTop,
      viewPaddingRight,
      viewPaddingBottom,
      viewInsetsLeft,
      viewInsetsTop,
      viewInsetsRight,
      viewInsetsBottom,
      systemGestureInsetsLeft,
      systemGestureInsetsTop,
      systemGestureInsetsRight,
      systemGestureInsetsBottom,
    ];

    for (final inset in insetValues) {
      if (inset < 0.0) {
        throw FormatException(
          'Malformed environment packet: negative inset value ($inset)',
        );
      }
    }

    const epsilon = 1e-4;
    bool close(double a, double b) => (a - b).abs() <= epsilon;
    double effectivePadding(double viewPadding, double viewInset) =>
        viewPadding > viewInset ? viewPadding - viewInset : 0.0;

    if (!close(
          paddingLeft,
          effectivePadding(viewPaddingLeft, viewInsetsLeft),
        ) ||
        !close(paddingTop, effectivePadding(viewPaddingTop, viewInsetsTop)) ||
        !close(
          paddingRight,
          effectivePadding(viewPaddingRight, viewInsetsRight),
        ) ||
        !close(
          paddingBottom,
          effectivePadding(viewPaddingBottom, viewInsetsBottom),
        )) {
      throw const FormatException(
        'Malformed environment packet: padding must equal '
        'max(0, viewPadding - viewInsets) on every edge',
      );
    }

    if (orientation != 0 && orientation != 1) {
      throw FormatException(
        'Malformed environment packet: invalid orientation enum value ($orientation)',
      );
    }

    final expectedOrientation = logicalWidth > logicalHeight ? 1 : 0;
    if (orientation != expectedOrientation) {
      throw FormatException(
        'Malformed environment packet: orientation $orientation does not match '
        'viewport ${logicalWidth}x$logicalHeight',
      );
    }

    if (textDirection != 0 && textDirection != 1) {
      throw FormatException(
        'Malformed environment packet: invalid textDirection enum value ($textDirection)',
      );
    }

    return NativeEnvironmentSnapshot(
      logicalWidth: logicalWidth,
      logicalHeight: logicalHeight,
      devicePixelRatio: devicePixelRatio,
      paddingLeft: paddingLeft,
      paddingTop: paddingTop,
      paddingRight: paddingRight,
      paddingBottom: paddingBottom,
      viewPaddingLeft: viewPaddingLeft,
      viewPaddingTop: viewPaddingTop,
      viewPaddingRight: viewPaddingRight,
      viewPaddingBottom: viewPaddingBottom,
      viewInsetsLeft: viewInsetsLeft,
      viewInsetsTop: viewInsetsTop,
      viewInsetsRight: viewInsetsRight,
      viewInsetsBottom: viewInsetsBottom,
      systemGestureInsetsLeft: systemGestureInsetsLeft,
      systemGestureInsetsTop: systemGestureInsetsTop,
      systemGestureInsetsRight: systemGestureInsetsRight,
      systemGestureInsetsBottom: systemGestureInsetsBottom,
      textScaleFactor: textScaleFactor,
      orientation: orientation,
      textDirection: textDirection,
      platformBrightness: platformBrightness,
      highContrast: preferences & 1 != 0,
      disableAnimations: preferences & 2 != 0,
      appearanceAvailability: availability,
      hasAppearanceObservations: root,
    );
  }
}
