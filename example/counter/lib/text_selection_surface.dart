import 'package:natively/natively.dart';

/// Representative Phase 12 acceptance surface exercising native read-only text
/// selection (SelectableText), styled selectable text, identity preservation
/// across unrelated parent rebuilds, and platform Clipboard set/get.
class TextSelectionAcceptanceSurface extends StatefulWidget {
  const TextSelectionAcceptanceSurface({super.key});

  @override
  State<TextSelectionAcceptanceSurface> createState() =>
      _TextSelectionAcceptanceSurfaceState();
}

class _TextSelectionAcceptanceSurfaceState
    extends State<TextSelectionAcceptanceSurface> {
  int _unrelatedCounter = 0;
  int _textVersion = 1;
  String _clipboardContent = '(none)';
  bool _hasStrings = false;

  void _writeToClipboard() {
    Clipboard.setData(
      ClipboardData(
        text: 'Programmatic Hello from Natively (#$_unrelatedCounter) 🚀',
      ),
    );

    _checkClipboard();
  }

  void _checkClipboard() {
    _hasStrings = Clipboard.hasStrings();
    _clipboardContent =
        Clipboard.getData(Clipboard.kTextPlain)?.text ?? '(empty)';

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            const Text(
              'Phase 12: Text Selection & Clipboard',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),

            // 1. Plain non-selectable Text
            const Text(
              '1. Plain Text (Display-only, non-selectable):',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFF0F0F0),
              child: const Text(
                'Ordinary non-selectable text. Gestures pass through.',
              ),
            ),
            const SizedBox(height: 16),

            // 2. Basic SelectableText
            const Text(
              '2. Basic SelectableText (Native UIKit / Android selection):',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFE8F4FD),
              child: const SelectableText(
                'SelectableText renders real native controls. Select, copy, or select all.',
              ),
            ),
            const SizedBox(height: 16),

            // 3. Long selectable paragraph
            const Text(
              '3. Long Selectable Paragraph:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFEBF8EE),
              child: const SelectableText(
                'Natively renders real native UIKit and Android views instead of '
                'Flutter-style canvas rasterization. Native text selection handles, '
                'magnification loupe, contextual action menus, and clipboard '
                'interactions are managed directly by the platform operating system '
                'with full accessibility and identity retention across widget rebuilds.',
              ),
            ),
            const SizedBox(height: 16),

            // 4. Styled selectable text
            const Text(
              '4. Styled SelectableText (Centered, bold, blue):',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFFFF9E6),
              child: const SelectableText(
                'Centered Styled Selectable Text',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0055AA),
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),

            // 5. Unrelated state mutation (preserves active native selection)
            const Text(
              '5. Unrelated Rebuild (preserves active selection):',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFF9F0FF),
              child: const SelectableText(
                'Select this word before tapping the button below. '
                'The selection survives unrelated parent rebuilds.',
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: Button(
                title: 'Rebuild Parent (Counter: $_unrelatedCounter)',
                onPressed: () => setState(() => _unrelatedCounter++),
              ),
            ),
            const SizedBox(height: 16),

            // 6. Mutating selectable text itself
            const Text(
              '6. Mutating Selectable Text Content:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFF0F0F0),
              child: SelectableText(
                _textVersion == 1
                    ? 'Version 1: The quick brown fox jumps over the lazy dog.'
                    : 'Version 2: Natively preserves native control instances across rebuilds.',
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: Button(
                title: 'Toggle Text Content (v$_textVersion)',
                onPressed: () => setState(() {
                  _textVersion = _textVersion == 1 ? 2 : 1;
                }),
              ),
            ),
            const SizedBox(height: 16),

            // 7. Programmatic Clipboard
            const Text(
              '7. Programmatic Platform Clipboard:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: Button(
                      title: 'Copy to Clipboard',
                      onPressed: _writeToClipboard,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: Button(
                      title: 'Read Clipboard',
                      onPressed: _checkClipboard,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFEEEEEE),
              child: Column(
                children: [
                  Text('Has strings: $_hasStrings'),
                  const SizedBox(height: 4),
                  Text('Clipboard: $_clipboardContent'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
