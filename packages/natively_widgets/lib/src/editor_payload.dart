// Shared internal editor payload contract; no widget or transport ownership.
import 'dart:convert';
import 'dart:typed_data';

/// Decoded payload for the 'edit' event emitted by the native text input control.
class NativeTextEditingPayload {
  const NativeTextEditingPayload({
    required this.text,
    required this.selectionBase,
    required this.selectionExtent,
    required this.composingStart,
    required this.composingEnd,
  });

  final String text;
  final int selectionBase;
  final int selectionExtent;
  final int composingStart;
  final int composingEnd;

  /// Decodes a binary wire buffer into a [NativeTextEditingPayload].
  ///
  /// Wire layout:
  /// - `textLength`: uint32 (Little-Endian)
  /// - `textUtf8`: bytes
  /// - `selectionBase`: int32 (Little-Endian)
  /// - `selectionExtent`: int32 (Little-Endian)
  /// - `composingStart`: int32 (Little-Endian)
  /// - `composingEnd`: int32 (Little-Endian)
  static NativeTextEditingPayload decode(Uint8List bytes) {
    if (bytes.length < 20) {
      throw FormatException(
        'TextEditingPayload buffer truncated: length ${bytes.length}',
      );
    }
    final data = ByteData.sublistView(bytes);
    final textLen = data.getUint32(0, Endian.little);
    if (bytes.length != 20 + textLen) {
      throw const FormatException('TextEditingPayload text truncated');
    }
    final text = utf8.decode(
      bytes.sublist(4, 4 + textLen),
      allowMalformed: false,
    );
    final offset = 4 + textLen;
    final selectionBase = data.getInt32(offset, Endian.little);
    final selectionExtent = data.getInt32(offset + 4, Endian.little);
    final composingStart = data.getInt32(offset + 8, Endian.little);
    final composingEnd = data.getInt32(offset + 12, Endian.little);

    final payload = NativeTextEditingPayload(
      text: text,
      selectionBase: selectionBase,
      selectionExtent: selectionExtent,
      composingStart: composingStart,
      composingEnd: composingEnd,
    );
    payload._validate();
    return payload;
  }

  void _validate() {
    final textLength = text.length;
    final selectionUnset = selectionBase == -1 && selectionExtent == -1;
    final selectionValid =
        selectionBase >= 0 &&
        selectionExtent >= 0 &&
        selectionBase <= textLength &&
        selectionExtent <= textLength;
    if (!selectionUnset && !selectionValid) {
      throw const FormatException('Invalid text selection range');
    }
    final composingUnset = composingStart == -1 && composingEnd == -1;
    final composingValid =
        composingStart >= 0 &&
        composingEnd >= composingStart &&
        composingEnd <= textLength;
    if (!composingUnset && !composingValid) {
      throw const FormatException('Invalid composing range');
    }
  }

  /// Encodes this payload into binary bytes.
  Uint8List encode() {
    _validate();
    final textBytes = utf8.encode(text);
    final totalLen = 4 + textBytes.length + 16;
    final bytes = Uint8List(totalLen);
    final data = ByteData.sublistView(bytes);

    data.setUint32(0, textBytes.length, Endian.little);
    bytes.setRange(4, 4 + textBytes.length, textBytes);
    final offset = 4 + textBytes.length;
    data.setInt32(offset, selectionBase, Endian.little);
    data.setInt32(offset + 4, selectionExtent, Endian.little);
    data.setInt32(offset + 8, composingStart, Endian.little);
    data.setInt32(offset + 12, composingEnd, Endian.little);

    return bytes;
  }
}

/// Binary payload for the native `submit` event.
class NativeTextSubmitPayload {
  const NativeTextSubmitPayload(this.text);

  final String text;

  Uint8List encode() {
    final textBytes = utf8.encode(text);
    final bytes = Uint8List(4 + textBytes.length);
    final data = ByteData.sublistView(bytes);
    data.setUint32(0, textBytes.length, Endian.little);
    bytes.setRange(4, bytes.length, textBytes);
    return bytes;
  }

  static NativeTextSubmitPayload decode(Uint8List bytes) {
    if (bytes.length < 4) {
      throw const FormatException('TextSubmitPayload buffer truncated');
    }
    final length = ByteData.sublistView(bytes).getUint32(0, Endian.little);
    if (bytes.length != 4 + length) {
      throw const FormatException('TextSubmitPayload length mismatch');
    }
    return NativeTextSubmitPayload(
      utf8.decode(bytes.sublist(4), allowMalformed: false),
    );
  }
}
