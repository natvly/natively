import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  test('copies a share code and reads it as plain text', () {
    final fake = FakeClipboard();
    Clipboard.instance = fake;
    addTearDown(Clipboard.reset);

    Clipboard.setData(const ClipboardData(text: 'WS-42'));

    expect(fake.text, 'WS-42');
    expect(Clipboard.hasStrings(), isTrue);
    expect(Clipboard.getData(Clipboard.kTextPlain)?.text, 'WS-42');
    expect(Clipboard.getData('text/html'), isNull);
  });
}

class FakeClipboard implements ClipboardPlatformService {
  String? text;

  @override
  void setData(ClipboardData data) {
    text = data.text.isEmpty ? null : data.text;
  }

  @override
  ClipboardData? getData(String format) {
    final value = text;
    if (format != Clipboard.kTextPlain || value == null) return null;

    return ClipboardData(text: value);
  }

  @override
  bool hasStrings() => text != null;
}
