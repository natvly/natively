// Canonical binary wire encoder for Natively text measurement requests.
//
// Conforms to docs/FFI_ABI.md and ADR-0012.

import 'dart:convert';
import 'dart:typed_data';

import 'measurement_protocol.dart';

/// Platform-neutral native measurement request structure for wire serialization.
class NativeMeasurementRequest {
  /// Creates a measurement request structure.
  const NativeMeasurementRequest({
    required this.content,
    this.fontSize = 14.0,
    this.fontWeight = 0,
    this.fontStyle = 0,
    this.fontFamily = '',
    this.maxWidth = -1.0,
    this.maxHeight = -1.0,
    this.maxLines = -1,
    this.textScaleFactor = 1.0,
  });

  /// Text content to measure.
  final String content;

  /// Font size in logical points.
  final double fontSize;

  /// Numeric font weight (0 for unspecified, or 100..900).
  final int fontWeight;

  /// Numeric font style (0 for normal, 1 for italic).
  final int fontStyle;

  /// Font family name.
  final String fontFamily;

  /// Maximum width constraint (-1.0 if unconstrained).
  final double maxWidth;

  /// Maximum height constraint (-1.0 if unconstrained).
  final double maxHeight;

  /// Maximum line count (-1 if unconstrained).
  final int maxLines;

  /// Text scale factor for accessibility.
  final double textScaleFactor;
}

/// Encodes batches of [NativeMeasurementRequest]s into the contiguous,
/// Little-Endian binary format defined in ADR-0012.
class NativelyMeasurementEncoder {
  const NativelyMeasurementEncoder();

  /// Encodes [requests] into a contiguous [Uint8List] wire buffer.
  Uint8List encode(List<NativeMeasurementRequest> requests) {
    final payloadBuilder = BytesBuilder(copy: false);

    for (final request in requests) {
      _encodeRequest(payloadBuilder, request);
    }

    final payloadBytes = payloadBuilder.takeBytes();
    final totalLength =
        NativelyMeasurementProtocol.headerLength + payloadBytes.length;

    final headerData = ByteData(NativelyMeasurementProtocol.headerLength);
    headerData.setUint32(
      0,
      NativelyMeasurementProtocol.requestMagic,
      Endian.little,
    );
    headerData.setUint32(4, NativelyMeasurementProtocol.version, Endian.little);
    headerData.setUint32(8, requests.length, Endian.little);
    headerData.setUint32(12, payloadBytes.length, Endian.little);

    final completeBuffer = Uint8List(totalLength);
    completeBuffer.setRange(
      0,
      NativelyMeasurementProtocol.headerLength,
      headerData.buffer.asUint8List(),
    );
    completeBuffer.setRange(
      NativelyMeasurementProtocol.headerLength,
      totalLength,
      payloadBytes,
    );

    return completeBuffer;
  }

  void _encodeRequest(BytesBuilder builder, NativeMeasurementRequest request) {
    final contentBytes = utf8.encode(request.content);
    if (contentBytes.length > 0xFFFF) {
      throw ArgumentError(
        'Measurement content exceeds max byte length 65535: ${contentBytes.length}',
      );
    }

    final familyBytes = utf8.encode(request.fontFamily);
    if (familyBytes.length > 0xFFFF) {
      throw ArgumentError(
        'Measurement fontFamily exceeds max byte length 65535: ${familyBytes.length}',
      );
    }

    // Record layout:
    // contentLen: uint16 (2)
    // content: bytes (N)
    // fontSize: float64 (8)
    // fontWeight: uint16 (2)
    // fontStyle: uint8 (1)
    // familyLen: uint16 (2)
    // family: bytes (M)
    // maxWidth: float64 (8)
    // maxHeight: float64 (8)
    // maxLines: int32 (4)
    // textScaleFactor: float64 (8)

    // Part 1: content string
    final contentHeader = ByteData(2);
    contentHeader.setUint16(0, contentBytes.length, Endian.little);
    builder.add(contentHeader.buffer.asUint8List());
    builder.add(contentBytes);

    // Part 2: numeric fields before family
    final midData = ByteData(8 + 2 + 1 + 2);
    midData.setFloat64(0, request.fontSize, Endian.little);
    midData.setUint16(8, request.fontWeight, Endian.little);
    midData.setUint8(10, request.fontStyle);
    midData.setUint16(11, familyBytes.length, Endian.little);
    builder.add(midData.buffer.asUint8List());
    builder.add(familyBytes);

    // Part 3: numeric constraints
    final endData = ByteData(8 + 8 + 4 + 8);
    endData.setFloat64(
      0,
      request.maxWidth.isFinite && request.maxWidth >= 0.0
          ? request.maxWidth
          : -1.0,
      Endian.little,
    );
    endData.setFloat64(
      8,
      request.maxHeight.isFinite && request.maxHeight >= 0.0
          ? request.maxHeight
          : -1.0,
      Endian.little,
    );
    endData.setInt32(16, request.maxLines, Endian.little);
    endData.setFloat64(20, request.textScaleFactor, Endian.little);
    builder.add(endData.buffer.asUint8List());
  }
}
