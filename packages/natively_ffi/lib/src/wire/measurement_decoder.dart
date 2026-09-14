// Canonical binary wire decoder for Natively text measurement responses.
//
// Conforms to docs/FFI_ABI.md and ADR-0012.

import 'dart:typed_data';

import 'measurement_protocol.dart';
import 'protocol.dart';

/// Decoded native text measurement result from the platform host.
class NativeMeasurementResult {
  /// Creates a measurement result.
  const NativeMeasurementResult({
    required this.width,
    required this.height,
    this.baseline,
    this.status = 0,
  });

  /// Measured width in logical points.
  final double width;

  /// Measured height in logical points.
  final double height;

  /// Baseline offset from top in logical points, or null if unavailable.
  final double? baseline;

  /// Native host status code (0 for success).
  final int status;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is NativeMeasurementResult &&
          other.width == width &&
          other.height == height &&
          other.baseline == baseline &&
          other.status == status);

  @override
  int get hashCode => Object.hash(width, height, baseline, status);

  @override
  String toString() =>
      'NativeMeasurementResult(width: $width, height: $height, baseline: $baseline, status: $status)';
}

/// Decodes binary measurement response buffers into [NativeMeasurementResult]s.
class NativelyMeasurementDecoder {
  const NativelyMeasurementDecoder();

  /// Decodes [bytes] into a list of [NativeMeasurementResult]s.
  List<NativeMeasurementResult> decode(Uint8List bytes) {
    if (bytes.length < NativelyMeasurementProtocol.headerLength) {
      throw NativelyWireFormatException(
        'Response buffer length (${bytes.length}) smaller than header length (${NativelyMeasurementProtocol.headerLength})',
        0,
      );
    }

    final byteData = ByteData.sublistView(bytes);

    final magic = byteData.getUint32(0, Endian.little);
    if (magic != NativelyMeasurementProtocol.responseMagic) {
      throw NativelyWireFormatException(
        'Invalid response magic 0x${magic.toRadixString(16)} (expected 0x${NativelyMeasurementProtocol.responseMagic.toRadixString(16)})',
        0,
      );
    }

    final version = byteData.getUint32(4, Endian.little);
    if (version != NativelyMeasurementProtocol.version) {
      throw NativelyWireFormatException(
        'Unsupported response version $version (expected ${NativelyMeasurementProtocol.version})',
        4,
      );
    }

    final count = byteData.getUint32(8, Endian.little);
    final payloadLength = byteData.getUint32(12, Endian.little);

    final expectedPayloadLength =
        count * NativelyMeasurementProtocol.resultRecordLength;
    if (payloadLength != expectedPayloadLength) {
      throw NativelyWireFormatException(
        'Header payload length mismatch: header specifies $payloadLength bytes, expected $expectedPayloadLength for $count records',
        12,
      );
    }

    final totalExpected =
        NativelyMeasurementProtocol.headerLength + payloadLength;
    if (bytes.length < totalExpected) {
      throw NativelyWireFormatException(
        'Buffer truncated: buffer has ${bytes.length} bytes, expected $totalExpected',
        bytes.length,
      );
    }

    final results = <NativeMeasurementResult>[];
    var offset = NativelyMeasurementProtocol.headerLength;

    for (var i = 0; i < count; i++) {
      final width = byteData.getFloat64(offset, Endian.little);
      final height = byteData.getFloat64(offset + 8, Endian.little);
      final baselineVal = byteData.getFloat64(offset + 16, Endian.little);
      final status = byteData.getInt32(offset + 24, Endian.little);

      if (!width.isFinite || width < 0.0 || !height.isFinite || height < 0.0) {
        throw NativelyWireFormatException(
          'Invalid non-finite or negative geometry in measurement result #$i (width: $width, height: $height)',
          offset,
        );
      }

      results.add(
        NativeMeasurementResult(
          width: width,
          height: height,
          baseline: (baselineVal.isFinite && baselineVal >= 0.0)
              ? baselineVal
              : null,
          status: status,
        ),
      );

      offset += NativelyMeasurementProtocol.resultRecordLength;
    }

    return results;
  }
}
