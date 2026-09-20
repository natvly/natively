// FFI platform clipboard service implementation for Natively.
//
// Conforms to docs/FFI_ABI.md, ADR-0020, and docs/MODULE_BOUNDARIES.md.

import 'dart:convert';
import 'dart:ffi';

import 'package:natively_foundation/natively_foundation.dart';

import 'bindings.dart';

/// Platform clipboard service implemented using direct FFI calls across the C ABI.
///
/// Implements [ClipboardPlatformService].
class FfiClipboardService implements ClipboardPlatformService {
  /// Creates an FFI clipboard service using the given host [bindings].
  FfiClipboardService({required this.bindings});

  /// Direct FFI bindings to the native host.
  final NativelyFfiBindings bindings;

  static final _malloc = DynamicLibrary.process()
      .lookupFunction<
        Pointer<Uint8> Function(IntPtr),
        Pointer<Uint8> Function(int)
      >('malloc');

  static final _free = DynamicLibrary.process()
      .lookupFunction<Void Function(Pointer), void Function(Pointer)>('free');

  @override
  void setData(ClipboardData data) {
    final func = bindings.clipboardSetText;
    if (func == null) {
      throw UnsupportedError('Host does not support clipboard_set_text.');
    }

    final utf8Bytes = utf8.encode(data.text);
    if (utf8Bytes.isEmpty) {
      final res = func(nullptr, 0);
      if (res != 0) {
        throw StateError('Failed to clear clipboard: host error $res');
      }
      return;
    }

    final ptr = _malloc(utf8Bytes.length);
    if (ptr == nullptr) {
      throw const OutOfMemoryError();
    }
    try {
      ptr.asTypedList(utf8Bytes.length).setAll(0, utf8Bytes);
      final res = func(ptr, utf8Bytes.length);
      if (res != 0) {
        throw StateError('Failed to set clipboard text: host error $res');
      }
    } finally {
      _free(ptr);
    }
  }

  @override
  ClipboardData? getData(String format) {
    if (format != Clipboard.kTextPlain) {
      return null;
    }
    final func = bindings.clipboardGetText;
    if (func == null) {
      throw UnsupportedError('Host does not support clipboard_get_text.');
    }

    final outLenPtr = _malloc(sizeOf<Uint64>()).cast<Uint64>();
    if (outLenPtr == nullptr) {
      throw const OutOfMemoryError();
    }

    Pointer<Uint8> bufferPtr = nullptr;
    try {
      // Query the exact UTF-8 byte length first. Besides avoiding speculative
      // allocations, this keeps buffer sizing consistent across both hosts.
      outLenPtr.value = 0;
      var res = func(nullptr, 0, outLenPtr);
      if (res != 0) {
        throw StateError('Failed to query clipboard text: host error $res');
      }

      var requiredLen = outLenPtr.value;
      if (requiredLen == 0) {
        return null;
      }

      // Clipboard contents can change between the size query and read. Retry
      // when the host reports INVALID_LENGTH (-2) with a larger required size.
      for (var attempt = 0; attempt < 3; attempt++) {
        if (bufferPtr != nullptr) {
          _free(bufferPtr);
        }
        bufferPtr = _malloc(requiredLen);
        if (bufferPtr == nullptr) {
          throw const OutOfMemoryError();
        }

        outLenPtr.value = 0;
        res = func(bufferPtr, requiredLen, outLenPtr);
        final actualLen = outLenPtr.value;

        if (res == 0) {
          if (actualLen == 0) {
            return null;
          }
          if (actualLen > requiredLen) {
            throw StateError(
              'Clipboard host returned $actualLen bytes into a '
              '$requiredLen-byte buffer.',
            );
          }
          final bytes = bufferPtr.asTypedList(actualLen);
          return ClipboardData(text: utf8.decode(bytes));
        }

        if (res == -2 && actualLen > requiredLen) {
          requiredLen = actualLen;
          continue;
        }

        throw StateError('Failed to read clipboard text: host error $res');
      }

      throw StateError('Clipboard changed repeatedly while being read.');
    } finally {
      if (bufferPtr != nullptr) {
        _free(bufferPtr);
      }
      _free(outLenPtr.cast());
    }
  }

  @override
  bool hasStrings() {
    final func = bindings.clipboardHasText;
    if (func != null) {
      final result = func();
      if (result == 1) return true;
      if (result == 0) return false;
      throw StateError('Failed to inspect clipboard text: host error $result');
    }
    final data = getData(Clipboard.kTextPlain);
    return data != null && data.text.isNotEmpty;
  }
}
