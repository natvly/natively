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

abstract final class NativelyMeasurementProtocol {
  /// Request buffer magic bytes 'N', 'A', 'T', 'M' (0x4D54414E in Little-Endian uint32).
  static const int requestMagic = 0x4D54414E;

  /// Response buffer magic bytes 'N', 'A', 'T', 'R' (0x5254414E in Little-Endian uint32).
  static const int responseMagic = 0x5254414E;

  /// Current protocol ABI version. Version 1 remains a host-supported legacy format.
  static const int version = 2;

  /// Separately negotiated configured-button/context framing (ADR-0037).
  static const int configuredButtonVersion = 3;
  static const int styledButtonVersion = 4;
  static const int contentButtonVersion = 5;
  static const int buttonResultRecordLength = 52;
  static const int buttonContextResponseCapacity = 131126;

  /// Fixed header length in bytes.
  static const int headerLength = 16;

  /// Length of a single result record in bytes (width: 8, height: 8, baseline: 8, status: 4).
  static const int resultRecordLength = 28;
}
