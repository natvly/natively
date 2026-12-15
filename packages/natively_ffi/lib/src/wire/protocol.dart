// Canonical wire protocol definitions for Natively.
//
// Defines the binary representation of MutationBatch, opcodes, value tags,
// and typed host error codes exchanged across the C FFI boundary.
//
// Invariants:
// - Little-Endian byte order for all multi-byte integers and floating-point values.
// - 16-byte fixed header: Magic ('NATV'), Version (nativelyWireAbiVersion),
//   MutationCount, PayloadLength.
// - enum.index is never part of the ABI. Every wire-facing enum has an explicit,
//   permanent numeric code.

/// Mutation operation codes serialized in the binary wire buffer.
enum NativeOpcode {
  /// Creates a new native platform view in the host registry.
  createNode(0x01, 'CREATE_NODE'),

  /// Deletes a native view from the host registry.
  deleteNode(0x02, 'DELETE_NODE'),

  /// Inserts a child node into a parent at a specific index.
  insertChild(0x03, 'INSERT_CHILD'),

  /// Moves an existing child node to a new index within the same parent.
  moveChild(0x04, 'MOVE_CHILD'),

  /// Removes a child node from its parent.
  removeChild(0x05, 'REMOVE_CHILD'),

  /// Sets the 2D bounding frame (x, y, width, height) of a native node.
  setFrame(0x06, 'SET_FRAME'),

  /// Sets or clears a named property on a native node.
  setProperty(0x07, 'SET_PROPERTY'),

  /// Registers an event listener on a native node.
  registerEvent(0x08, 'REGISTER_EVENT'),

  /// Unregisters an event listener from a native node.
  unregisterEvent(0x09, 'UNREGISTER_EVENT'),

  /// Scrolls a native scroll container to a logical offset.
  scrollTo(0x0A, 'SCROLL_TO'),

  /// Reveals a descendant using the native host's actual physical scroll state.
  ensureVisible(0x0B, 'ENSURE_VISIBLE'),
  navigation(0x0C, 'NAVIGATION'),

  /// Scope-local publication control, initially OPEN only.
  publication(0x0D, 'PUBLICATION'),

  /// Shifts a native scroll container's current offset, preserving momentum.
  correctScrollOffset(0x0E, 'CORRECT_SCROLL_OFFSET'),

  searchActive(0x0F, 'SEARCH_ACTIVE'),
  menuActive(0x10, 'MENU_ACTIVE');

  const NativeOpcode(this.code, this.wireName);

  /// The permanent wire numeric opcode byte.
  final int code;

  /// Human-readable diagnostic name matching the canonical mutation type.
  final String wireName;

  /// Resolves an opcode from its raw numeric code, or returns `null` if unknown.
  static NativeOpcode? tryFromCode(int code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

/// Canonical wire curve identifiers for SCROLL_TO records when animated == true.
abstract final class NativeCurveWireId {
  /// Linear animation curve.
  static const int linear = 0x00;

  /// Cubic ease animation curve (0.25, 0.1, 0.25, 1.0).
  static const int ease = 0x01;

  /// Cubic ease-in animation curve (0.42, 0.0, 1.0, 1.0).
  static const int easeIn = 0x02;

  /// Cubic ease-out animation curve (0.0, 0.0, 0.58, 1.0).
  static const int easeOut = 0x03;

  /// Cubic ease-in-out animation curve (0.42, 0.0, 0.58, 1.0).
  static const int easeInOut = 0x04;
}

/// Type tags for values serialized in SET_PROPERTY records.
enum NativeValueTag {
  /// Sentinel representing a cleared/unset property value.
  nullType(0x00, 'NULL'),

  /// Boolean value (encoded as 0 or 1).
  boolType(0x01, 'BOOL'),

  /// 64-bit signed two's complement integer.
  intType(0x02, 'INT64'),

  /// 64-bit IEEE 754 double-precision float.
  doubleType(0x03, 'FLOAT64'),

  /// UTF-8 encoded string prefixed with uint16 byte length.
  stringType(0x04, 'STRING'),

  /// 2D rectangle (x, y, width, height) of four float64 values.
  rectType(0x05, 'RECT'),

  /// 2D size (width, height) of two float64 values.
  sizeType(0x06, 'SIZE'),

  /// 32-bit ARGB color value.
  colorType(0x07, 'COLOR'),

  /// Attributed string with styled runs.
  attributedTextType(0x08, 'ATTRIBUTED_TEXT'),

  /// ADR-0078 length-prefixed canonical color record.
  colorValueType(0x09, 'COLOR_VALUE'),

  /// Attributed text with length-prefixed canonical run colors.
  attributedTextValueType(0x0A, 'ATTRIBUTED_TEXT_VALUE');

  const NativeValueTag(this.code, this.wireName);

  /// The permanent wire numeric value tag byte.
  final int code;

  /// Human-readable diagnostic name.
  final String wireName;

  /// Resolves a value tag from its raw numeric code, or returns `null` if unknown.
  static NativeValueTag? tryFromCode(int code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

/// Typed error codes returned by the native host C ABI entry point.
enum NativeHostErrorCode {
  /// Batch applied successfully with zero errors.
  ok(0, 'Success'),

  /// Null buffer pointer provided to the native entry point.
  errorNullPointer(-1, 'Null buffer pointer provided'),

  /// Buffer length is smaller than the 16-byte ABI header.
  errorInvalidLength(-2, 'Buffer length smaller than ABI header'),

  /// Buffer magic bytes do not match 'NATV' (0x5654414E).
  errorInvalidMagic(-3, 'Buffer magic is not NATV'),

  /// Buffer specifies an unsupported ABI version.
  errorUnsupportedVersion(-4, 'ABI version not supported'),

  /// Buffer ended unexpectedly before record completion.
  errorTruncatedBuffer(-5, 'Buffer ended before record completion'),

  /// Record specifies an unknown mutation opcode.
  errorUnknownOpcode(-6, 'Unknown mutation opcode'),

  /// Record references a NativeNodeId not present in the host registry.
  errorUnknownNodeId(-7, 'Unknown NativeNodeId'),

  /// CREATE_NODE specifies a NativeNodeId that already exists.
  errorDuplicateNodeId(-8, 'NativeNodeId already exists'),

  /// Specified parent node does not exist or relationship is invalid.
  errorInvalidParent(-9, 'Invalid parent relationship'),

  /// Insertion or move index is out of child array bounds.
  errorInvalidChildIndex(-10, 'Child index out of bounds'),

  /// CREATE_NODE specifies an unrecognised native view type.
  errorUnsupportedViewType(-11, 'Unsupported native view type'),

  /// Property name or value tag is incompatible with the target view type.
  errorInvalidPropertyType(-12, 'Invalid property or payload type'),

  /// Frame contains NaN, Infinity, or negative width/height dimensions.
  errorInvalidGeometry(-13, 'Invalid frame geometry'),

  /// Mutation commit was attempted off the platform main UI thread.
  errorThreadViolation(-14, 'UIKit mutation attempted off main thread'),

  /// Buffer contains unparsed trailing bytes after expected records.
  errorTrailingBytes(-15, 'Trailing bytes remain after decoding'),

  /// String payload is not valid UTF-8.
  errorMalformedUtf8(-16, 'Malformed UTF-8'),

  /// Node attempted to parent itself.
  errorSelfParenting(-17, 'Node cannot parent itself'),

  /// Attempted to delete a node that still has active event registrations.
  errorActiveEvents(-18, 'Cannot delete node with active event registrations'),

  /// Mutation commit or mounting attempted before the native host container is ready.
  errorHostNotReady(-19, 'Native host is not ready to receive mutations'),
  errorInvalidNavigation(-20, 'Invalid navigation state or payload'),
  errorNavigationUnavailable(-21, 'Native navigation adapter is not installed'),
  errorNavigationFailed(-22, 'Native navigation failed'),
  errorInvalidPublication(-23, 'Invalid publication identity or state'),
  errorPublicationStaleEpoch(-24, 'Publication session epoch is stale'),
  errorPublicationScopeMismatch(-25, 'Publication boundary or scope mismatch'),
  errorPublicationBaselineMismatch(-26, 'Publication generation mismatch'),
  errorPublicationGeometryMismatch(-27, 'Publication geometry mismatch'),
  errorPublicationPlatformUnavailable(-28, 'Publication platform unavailable'),
  errorPublicationStageFailed(-29, 'Publication staging failed'),
  errorPublicationNotDrawable(-30, 'Publication candidate is not drawable');

  const NativeHostErrorCode(this.code, this.description);

  /// The signed 32-bit error code value returned by the C ABI.
  final int code;

  /// Descriptive error explanation.
  final String description;

  /// Resolves an error code from its integer value, or returns `null` if unknown.
  static NativeHostErrorCode? tryFromCode(int code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

/// 32-bit Little-Endian magic constant for Natively wire buffers: 'NATV' (0x5654414E).
const int nativelyWireMagic = 0x5654414E;

/// Current supported wire protocol ABI version.
const int nativelyWireAbiVersion = 9;

/// Fixed length of the binary wire header in bytes.
const int nativelyWireHeaderLength = 16;

/// Exception thrown when a native host operation fails.
class NativelyHostException implements Exception {
  const NativelyHostException(this.errorCode, [this.details])
    : _statusDescription = null;

  const NativelyHostException.described(
    this.errorCode,
    String statusDescription,
    this.details,
  ) : _statusDescription = statusDescription;

  /// The native host error code.
  final int errorCode;

  /// Optional contextual details.
  final String? details;
  final String? _statusDescription;

  @override
  String toString() {
    final known = NativeHostErrorCode.tryFromCode(errorCode);
    final desc =
        _statusDescription ?? known?.description ?? 'Unknown host error';
    return details == null || details!.isEmpty
        ? 'NativelyHostException($errorCode: $desc)'
        : 'NativelyHostException($errorCode: $desc, details: $details)';
  }
}

/// Exception thrown when a binary wire buffer violates formatting or framing rules.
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
