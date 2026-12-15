// Canonical wire protocol definitions for Natively measurement ABI v2.
//
// Defines the Little-Endian binary representation of MeasurementRequest and
// MeasurementResult exchanged across the C FFI boundary.
//
// Invariants:
// - Little-Endian byte order for all multi-byte integers and floating-point values.
// - 16-byte fixed header: Magic, ABI Version, Count, PayloadLength.
// - Request buffer magic: 'NATM' (0x4D54414E).
// - Result buffer magic: 'NATR' (0x5254414E).

import 'dart:convert';
import 'dart:typed_data';

import 'protocol.dart';

typedef NativeMeasurementDiagnostic = ({
  int status,
  int? index,
  int? kind,
  String reason,
});

abstract final class NativelyMeasurementProtocol {
  /// Request buffer magic bytes 'N', 'A', 'T', 'M' (0x4D54414E in Little-Endian uint32).
  static const int requestMagic = 0x4D54414E;

  /// Response buffer magic bytes 'N', 'A', 'T', 'R' (0x5254414E in Little-Endian uint32).
  static const int responseMagic = 0x5254414E;

  /// Current protocol ABI version. Version 1 remains a host-supported legacy format.
  static const int version = 2;

  /// Independently negotiated stock Switch measurement (ADR-0070).
  static const int switchVersion = 31;
  static const int switchRecordKind = 7;
  static const int switchRequestLength = 16;

  /// Independently negotiated stock Slider measurement (ADR-0071).
  static const int sliderVersion = 32;
  static const int sliderRecordKind = 8;
  static const int sliderRequestLength = 24;

  /// Independently negotiated native LinearProgressIndicator fitting (ADR-0072).
  static const int linearProgressVersion = 33;
  static const int linearProgressRecordKind = 9;
  static const int linearProgressRequestLength = 32;

  /// Independently negotiated stock SegmentedButton fitting (ADR-0073).
  static const int segmentedButtonVersion = 34;
  static const int segmentedButtonRecordKind = 10;
  static const int segmentedButtonRecordHeaderLength = 16;
  static const int segmentedButtonMaxTitleBytes = 32768;

  /// Separately negotiated configured-button/context framing (ADR-0037).
  static const int configuredButtonVersion = 3;
  static const int styledButtonVersion = 4;
  static const int contentButtonVersion = 5;
  static const int buttonResultRecordLength = 52;
  static const int buttonContextResponseCapacity = 131138;

  /// Fixed header length in bytes.
  static const int headerLength = 16;

  /// Length of a single result record in bytes (width: 8, height: 8, baseline: 8, status: 4).
  static const int resultRecordLength = 28;

  static const int diagnosticCapacity = 256;
  static const int _diagnosticHeaderLength = 16;

  static NativeMeasurementDiagnostic? decodeDiagnostic(Uint8List bytes) {
    if (bytes.length <= _diagnosticHeaderLength ||
        bytes.length > diagnosticCapacity) {
      return null;
    }
    final header = ByteData.sublistView(bytes);
    final status = header.getInt32(0, Endian.little);
    final index = header.getUint32(4, Endian.little);
    final kind = header.getUint16(8, Endian.little);
    if (status >= 0 ||
        header.getUint16(10, Endian.little) != 0 ||
        header.getUint32(12, Endian.little) !=
            bytes.length - _diagnosticHeaderLength) {
      return null;
    }

    try {
      final reason = utf8.decode(
        Uint8List.sublistView(bytes, _diagnosticHeaderLength),
      );
      if (reason.trim().isEmpty ||
          reason.codeUnits.any((unit) => unit < 32 || unit == 127)) {
        return null;
      }
      return (
        status: status,
        index: index == 0xffffffff ? null : index,
        kind: kind == 0xffff ? null : kind,
        reason: reason,
      );
    } on FormatException {
      return null;
    }
  }

  /// Intrinsic fitting statuses share the C result type with mutation statuses,
  /// but their descriptions belong to this protocol.
  static NativelyHostException hostFailure(
    int status,
    String operation, {
    String? nativeReason,
  }) {
    final description = switch (status) {
      -14 => 'Measurement called off the platform thread',
      -101 => 'Unsupported intrinsic measurement record kind',
      -102 => 'Unsupported intrinsic measurement profile',
      -103 => 'Invalid intrinsic measurement request',
      -104 => 'Stale native measurement context',
      -105 => 'Native fitting rejected',
      -106 => 'Invalid native fitting result',
      -107 => 'Measurement response buffer too small',
      _ => null,
    };
    final details = nativeReason != null
        ? '$operation Native reason: $nativeReason'
        : status == -105
        ? '$operation The host did not provide the underlying rejection reason.'
        : operation;
    return description == null
        ? NativelyHostException(status, details)
        : NativelyHostException.described(status, description, details);
  }
}
