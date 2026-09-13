// Canonical wire protocol definitions for Natively ABI v1.
//
// IMPORTANT: enum.index is never part of the ABI. Every wire-facing enum has
// an explicit permanent numeric code.

enum NativeOpcode {
  createNode(0x01, 'CREATE_NODE'),
  deleteNode(0x02, 'DELETE_NODE'),
  insertChild(0x03, 'INSERT_CHILD'),
  moveChild(0x04, 'MOVE_CHILD'),
  removeChild(0x05, 'REMOVE_CHILD'),
  setFrame(0x06, 'SET_FRAME'),
  setProperty(0x07, 'SET_PROPERTY'),
  registerEvent(0x08, 'REGISTER_EVENT'),
  unregisterEvent(0x09, 'UNREGISTER_EVENT');

  const NativeOpcode(this.code, this.wireName);
  final int code;
  final String wireName;

  static NativeOpcode? tryFromCode(int code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

enum NativeValueTag {
  nullType(0x00, 'NULL'),
  boolType(0x01, 'BOOL'),
  intType(0x02, 'INT64'),
  doubleType(0x03, 'FLOAT64'),
  stringType(0x04, 'STRING'),
  rectType(0x05, 'RECT'),
  sizeType(0x06, 'SIZE'),
  colorType(0x07, 'COLOR');

  const NativeValueTag(this.code, this.wireName);
  final int code;
  final String wireName;

  static NativeValueTag? tryFromCode(int code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

enum NativeHostErrorCode {
  ok(0, 'Success'),
  errorNullPointer(-1, 'Null buffer pointer provided'),
  errorInvalidLength(-2, 'Buffer length smaller than ABI header'),
  errorInvalidMagic(-3, 'Buffer magic is not NATV'),
  errorUnsupportedVersion(-4, 'ABI version not supported'),
  errorTruncatedBuffer(-5, 'Buffer ended before record completion'),
  errorUnknownOpcode(-6, 'Unknown mutation opcode'),
  errorUnknownNodeId(-7, 'Unknown NativeNodeId'),
  errorDuplicateNodeId(-8, 'NativeNodeId already exists'),
  errorInvalidParent(-9, 'Invalid parent relationship'),
  errorInvalidChildIndex(-10, 'Child index out of bounds'),
  errorUnsupportedViewType(-11, 'Unsupported native view type'),
  errorInvalidPropertyType(-12, 'Invalid property or payload type'),
  errorInvalidGeometry(-13, 'Invalid frame geometry'),
  errorThreadViolation(-14, 'UIKit mutation attempted off main thread'),
  errorTrailingBytes(-15, 'Trailing bytes remain after decoding'),
  errorMalformedUtf8(-16, 'Malformed UTF-8'),
  errorSelfParenting(-17, 'Node cannot parent itself');

  const NativeHostErrorCode(this.code, this.description);
  final int code;
  final String description;

  static NativeHostErrorCode? tryFromCode(int code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

const int nativelyWireMagic = 0x5654414E;
const int nativelyWireAbiVersion = 1;
const int nativelyWireHeaderLength = 16;

class NativelyHostException implements Exception {
  const NativelyHostException(this.errorCode, [this.details]);
  final int errorCode;
  final String? details;

  @override
  String toString() {
    final known = NativeHostErrorCode.tryFromCode(errorCode);
    final desc = known?.description ?? 'Unknown host error';
    return details == null || details!.isEmpty
        ? 'NativelyHostException($errorCode: $desc)'
        : 'NativelyHostException($errorCode: $desc, details: $details)';
  }
}

class NativelyWireFormatException implements FormatException {
  const NativelyWireFormatException(this.message, [this.offset]);
  @override
  final String message;
  @override
  final int? offset;
  @override
  dynamic get source => null;
  @override
  String toString() => offset == null
      ? 'NativelyWireFormatException: $message'
      : 'NativelyWireFormatException: $message (at byte offset $offset)';
}
