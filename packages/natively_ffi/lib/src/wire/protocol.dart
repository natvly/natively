// Canonical wire protocol constants and error codes for Natively.
//
// Conforms to docs/FFI_ABI.md, docs/MUTATION_ORDERING.md, and ARCHITECTURE.md.

/// Magic number in Little-Endian for ASCII 'NATV' (0x5654414E).
const int nativelyWireMagic = 0x5654414E;

/// Canonical wire protocol version (ABI v1).
const int nativelyWireAbiVersion = 1;

/// Fixed length of the batch header in bytes.
const int nativelyWireHeaderLength = 16;

/// Mutation opcodes corresponding to canonical stages in docs/MUTATION_ORDERING.md.
abstract final class NativeOpcode {
  static const int createNode = 0x01;
  static const int deleteNode = 0x02;
  static const int insertChild = 0x03;
  static const int moveChild = 0x04;
  static const int removeChild = 0x05;
  static const int setFrame = 0x06;
  static const int setProperty = 0x07;
  static const int registerEvent = 0x08;
  static const int unregisterEvent = 0x09;

  /// Returns a human-readable name for [opcode].
  static String nameOf(int opcode) => switch (opcode) {
    createNode => 'CREATE_NODE',
    deleteNode => 'DELETE_NODE',
    insertChild => 'INSERT_CHILD',
    moveChild => 'MOVE_CHILD',
    removeChild => 'REMOVE_CHILD',
    setFrame => 'SET_FRAME',
    setProperty => 'SET_PROPERTY',
    registerEvent => 'REGISTER_EVENT',
    unregisterEvent => 'UNREGISTER_EVENT',
    _ => 'UNKNOWN_OPCODE(0x${opcode.toRadixString(16)})',
  };
}

/// Typed property value tags for the SET_PROPERTY opcode.
abstract final class NativeValueTag {
  static const int nullType = 0x00;
  static const int boolType = 0x01;
  static const int intType = 0x02;
  static const int doubleType = 0x03;
  static const int stringType = 0x04;
  static const int rectType = 0x05;
  static const int sizeType = 0x06;
  static const int colorType = 0x07;

  /// Returns a human-readable name for [tag].
  static String nameOf(int tag) => switch (tag) {
    nullType => 'NULL',
    boolType => 'BOOL',
    intType => 'INT',
    doubleType => 'DOUBLE',
    stringType => 'STRING',
    rectType => 'RECT',
    sizeType => 'SIZE',
    colorType => 'COLOR',
    _ => 'UNKNOWN_TAG(0x${tag.toRadixString(16)})',
  };
}

/// Host error codes returned by the native C ABI.
abstract final class NativeHostErrorCode {
  static const int ok = 0;
  static const int errorNullPointer = -1;
  static const int errorInvalidLength = -2;
  static const int errorInvalidMagic = -3;
  static const int errorUnsupportedVersion = -4;
  static const int errorTruncatedBuffer = -5;
  static const int errorUnknownOpcode = -6;
  static const int errorUnknownNodeId = -7;
  static const int errorDuplicateNodeId = -8;
  static const int errorInvalidParent = -9;
  static const int errorInvalidChildIndex = -10;
  static const int errorUnsupportedViewType = -11;
  static const int errorInvalidPropertyType = -12;
  static const int errorInvalidGeometry = -13;
  static const int errorThreadViolation = -14;
  static const int errorTrailingBytes = -15;
  static const int errorMalformedUtf8 = -16;
  static const int errorSelfParenting = -17;

  /// Returns a human-readable description for [code].
  static String descriptionOf(int code) => switch (code) {
    ok => 'Success',
    errorNullPointer => 'Null buffer pointer provided',
    errorInvalidLength => 'Buffer length smaller than 16-byte header',
    errorInvalidMagic => 'Buffer does not start with magic NATV',
    errorUnsupportedVersion => 'ABI version not supported by host',
    errorTruncatedBuffer => 'Buffer ends unexpectedly while parsing record',
    errorUnknownOpcode => 'Unrecognised mutation opcode',
    errorUnknownNodeId => 'Reference to node not in host registry',
    errorDuplicateNodeId => 'Attempt to create node ID that already exists',
    errorInvalidParent => 'Specified parent node does not exist',
    errorInvalidChildIndex => 'Insertion or move index out of bounds',
    errorUnsupportedViewType => 'View type string not recognised by host',
    errorInvalidPropertyType => 'Property value tag incompatible with property',
    errorInvalidGeometry => 'Frame contains NaN, Inf, or negative dimensions',
    errorThreadViolation => 'Commit attempted off the iOS main thread',
    errorTrailingBytes => 'Buffer contains unparsed trailing bytes',
    errorMalformedUtf8 => 'String payload is not valid UTF-8',
    errorSelfParenting => 'Attempt to parent a node to itself',
    _ => 'Unknown error code ($code)',
  };
}

/// Exception thrown when the native host reports a failure applying a mutation batch.
class NativelyHostException implements Exception {
  const NativelyHostException(this.errorCode, [this.details]);

  final int errorCode;
  final String? details;

  @override
  String toString() {
    final desc = NativeHostErrorCode.descriptionOf(errorCode);
    if (details != null && details!.isNotEmpty) {
      return 'NativelyHostException($errorCode: $desc, details: $details)';
    }
    return 'NativelyHostException($errorCode: $desc)';
  }
}

/// Exception thrown when decoding a malformed or corrupted wire buffer.
class NativelyWireFormatException implements FormatException {
  const NativelyWireFormatException(this.message, [this.offset]);

  @override
  final String message;

  @override
  final int? offset;

  @override
  dynamic get source => null;

  @override
  String toString() {
    if (offset != null) {
      return 'NativelyWireFormatException: $message (at byte offset $offset)';
    }
    return 'NativelyWireFormatException: $message';
  }
}
