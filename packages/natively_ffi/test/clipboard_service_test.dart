import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

class _FakeClipboardBindings implements NativelyFfiBindings {
  Uint8List? clipboardBytes;

  @override
  NativeClipboardSetTextFn? get clipboardSetText => (bytes, len) {
    if (bytes == nullptr || len == 0) {
      clipboardBytes = null;
      return 0;
    }
    clipboardBytes = Uint8List.fromList(bytes.asTypedList(len));
    return 0;
  };

  @override
  NativeClipboardGetTextFn? get clipboardGetText =>
      (outBuffer, capacity, outLen) {
        final current = clipboardBytes;
        if (current == null || current.isEmpty) {
          outLen.value = 0;
          return 0;
        }
        outLen.value = current.length;
        if (outBuffer == nullptr || capacity == 0) {
          return 0;
        }
        if (capacity < current.length) {
          return -2; // NATIVELY_ERROR_INVALID_LENGTH: destination too small
        }
        outBuffer.asTypedList(current.length).setAll(0, current);
        return 0;
      };

  @override
  NativeClipboardHasTextFn? get clipboardHasText => () {
    return (clipboardBytes != null && clipboardBytes!.isNotEmpty) ? 1 : 0;
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('FfiClipboardService Tests', () {
    late _FakeClipboardBindings bindings;
    late FfiClipboardService service;

    setUp(() {
      bindings = _FakeClipboardBindings();
      service = FfiClipboardService(bindings: bindings);
    });

    test('initial state has no text', () {
      expect(service.hasStrings(), isFalse);
      expect(service.getData(Clipboard.kTextPlain), isNull);
    });

    test('setData sets text and getData retrieves it', () {
      service.setData(const ClipboardData(text: 'Hello World'));
      expect(service.hasStrings(), isTrue);

      final data = service.getData(Clipboard.kTextPlain);
      expect(data, isNotNull);
      expect(data!.text, 'Hello World');
    });

    test('unsupported format returns null without calling native get', () {
      service.setData(const ClipboardData(text: 'Some Text'));
      final data = service.getData('image/png');
      expect(data, isNull);
    });

    test('setting empty text clears the clipboard', () {
      service.setData(const ClipboardData(text: 'To be cleared'));
      expect(service.hasStrings(), isTrue);

      service.setData(const ClipboardData(text: ''));
      expect(service.hasStrings(), isFalse);
      expect(service.getData(Clipboard.kTextPlain), isNull);
    });

    test('Unicode text round-trips correctly', () {
      const unicodeSample = 'Natively 🚀 • 日本語 • العربية • Été';
      service.setData(const ClipboardData(text: unicodeSample));
      expect(service.hasStrings(), isTrue);

      final data = service.getData(Clipboard.kTextPlain);
      expect(data, isNotNull);
      expect(data!.text, unicodeSample);
    });

    test('large text is sized exactly and round-trips without truncation', () {
      // 10KB text
      final largeText = 'A' * 10240;
      service.setData(ClipboardData(text: largeText));

      final data = service.getData(Clipboard.kTextPlain);
      expect(data, isNotNull);
      expect(data!.text.length, 10240);
      expect(data.text, largeText);
    });

    test('retries when clipboard grows between size query and read', () {
      final growingService = FfiClipboardService(
        bindings: _GrowingClipboardBindings(),
      );

      final data = growingService.getData(Clipboard.kTextPlain);
      expect(data?.text, 'abcdef');
    });

    test('propagates host error when setting text fails', () {
      final failingBindings = _FailingClipboardBindings();
      final failingService = FfiClipboardService(bindings: failingBindings);

      expect(
        () => failingService.setData(const ClipboardData(text: 'Fail')),
        throwsA(isA<StateError>()),
      );
    });

    test('propagates host error when reading text fails', () {
      final failingService = FfiClipboardService(
        bindings: _FailingClipboardBindings(),
      );

      expect(
        () => failingService.getData(Clipboard.kTextPlain),
        throwsA(isA<StateError>()),
      );
    });

    test('propagates host error when checking for text fails', () {
      final failingService = FfiClipboardService(
        bindings: _FailingClipboardBindings(),
      );

      expect(() => failingService.hasStrings(), throwsA(isA<StateError>()));
    });
  });
}

class _GrowingClipboardBindings implements NativelyFfiBindings {
  int reads = 0;

  @override
  NativeClipboardGetTextFn? get clipboardGetText =>
      (outBuffer, capacity, outLen) {
        if (outBuffer == nullptr || capacity == 0) {
          outLen.value = 3;
          return 0;
        }

        reads++;
        final bytes = Uint8List.fromList('abcdef'.codeUnits);
        outLen.value = bytes.length;
        if (capacity < bytes.length) {
          return -2;
        }
        outBuffer.asTypedList(bytes.length).setAll(0, bytes);
        return 0;
      };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FailingClipboardBindings implements NativelyFfiBindings {
  @override
  NativeClipboardSetTextFn? get clipboardSetText =>
      (bytes, len) => -1;

  @override
  NativeClipboardGetTextFn? get clipboardGetText =>
      (outBuffer, capacity, outLen) => -1;

  @override
  NativeClipboardHasTextFn? get clipboardHasText =>
      () => -19;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
