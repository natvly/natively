import 'package:natively_foundation/natively_foundation.dart';
import 'package:test/test.dart';

void main() {
  group('Clipboard & ClipboardData', () {
    setUp(() {
      Clipboard.reset();
    });

    tearDown(() {
      Clipboard.reset();
    });

    test('ClipboardData equality and hashCode', () {
      const data1 = ClipboardData(text: 'Hello');
      const data2 = ClipboardData(text: 'Hello');
      const data3 = ClipboardData(text: 'World');

      expect(data1, equals(data2));
      expect(data1.hashCode, equals(data2.hashCode));
      expect(data1, isNot(equals(data3)));
      expect(data1.toString(), contains('Hello'));
    });

    test('default in-memory clipboard starts empty', () {
      expect(Clipboard.hasStrings(), isFalse);
      expect(Clipboard.getData(Clipboard.kTextPlain), isNull);
    });

    test('sets and gets plain text', () {
      Clipboard.setData(const ClipboardData(text: 'Hello Natively'));

      expect(Clipboard.hasStrings(), isTrue);
      final data = Clipboard.getData(Clipboard.kTextPlain);
      expect(data, isNotNull);
      expect(data!.text, 'Hello Natively');
    });

    test('sets and gets Unicode and emoji text', () {
      const unicodeString = 'Natively 🚀 🌟 ãéïôü 漢字 مرحبا';
      Clipboard.setData(const ClipboardData(text: unicodeString));

      expect(Clipboard.hasStrings(), isTrue);
      final data = Clipboard.getData(Clipboard.kTextPlain);
      expect(data?.text, equals(unicodeString));
    });

    test('replaces existing clipboard text', () {
      Clipboard.setData(const ClipboardData(text: 'First'));
      expect((Clipboard.getData(Clipboard.kTextPlain))?.text, 'First');

      Clipboard.setData(const ClipboardData(text: 'Second'));
      expect((Clipboard.getData(Clipboard.kTextPlain))?.text, 'Second');
    });

    test('empty text clears plain-text clipboard content', () {
      Clipboard.setData(const ClipboardData(text: 'Before clear'));
      Clipboard.setData(const ClipboardData(text: ''));
      expect(Clipboard.hasStrings(), isFalse);
      expect(Clipboard.getData(Clipboard.kTextPlain), isNull);
    });

    test('unsupported clipboard format returns null', () {
      Clipboard.setData(const ClipboardData(text: 'Some text'));
      final data = Clipboard.getData('image/png');
      expect(data, isNull);
    });

    test('custom ClipboardPlatformService injection', () {
      final mock = _MockClipboardService();
      Clipboard.instance = mock;

      Clipboard.setData(const ClipboardData(text: 'Test'));
      expect(mock.lastWritten, 'Test');

      final data = Clipboard.getData(Clipboard.kTextPlain);
      expect(data?.text, 'MOCK: Test');
    });
  });

  test('Clipboard public API is synchronous', () {
    final void Function(ClipboardData) setData = Clipboard.setData;
    final ClipboardData? Function(String) getData = Clipboard.getData;
    final bool Function() hasStrings = Clipboard.hasStrings;

    expect(setData, isNotNull);
    expect(getData, isNotNull);
    expect(hasStrings, isNotNull);
  });

  group('TextAlign', () {
    test('contains the admitted native-backed values', () {
      expect(
        TextAlign.values,
        equals([
          TextAlign.left,
          TextAlign.right,
          TextAlign.center,
          TextAlign.start,
          TextAlign.end,
        ]),
      );
    });
  });
}

class _MockClipboardService implements ClipboardPlatformService {
  String? lastWritten;

  @override
  void setData(ClipboardData data) {
    lastWritten = data.text;
  }

  @override
  ClipboardData? getData(String format) {
    if (lastWritten == null) return null;
    return ClipboardData(text: 'MOCK: $lastWritten');
  }

  @override
  bool hasStrings() {
    return lastWritten != null && lastWritten!.isNotEmpty;
  }
}
