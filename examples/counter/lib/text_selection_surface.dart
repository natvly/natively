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
  int _richVersion = 1;
  bool _interactiveSelectionEnabled = true;
  int _selectableTapCount = 0;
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
                label: 'Rebuild Parent (Counter: $_unrelatedCounter)',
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
                label: 'Toggle Text Content (v$_textVersion)',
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
                      label: 'Copy to Clipboard',
                      onPressed: _writeToClipboard,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: Button(
                      label: 'Read Clipboard',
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
            const SizedBox(height: 16),

            // 8. Rich Text (Text.rich with nested spans, mixed styles, emoji)
            const Text(
              '8. Text.rich (Display-only nested rich text):',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFF0F4FF),
              child: const Text.rich(
                TextSpan(
                  text: 'Natively ',
                  style: TextStyle(fontSize: 16, color: Color(0xFF333333)),
                  children: [
                    TextSpan(
                      text: 'supports ',
                      style: TextStyle(fontStyle: FontStyle.italic),
                    ),
                    TextSpan(
                      text: 'rich text ',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0066CC),
                      ),
                      children: [
                        TextSpan(
                          text: 'with nested spans ',
                          style: TextStyle(
                            fontSize: 20,
                            color: Color(0xFFCC3300),
                          ),
                        ),
                      ],
                    ),
                    TextSpan(text: 'and emoji 🚀🎨🌍'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 9. SelectableText.rich (Native selection across mixed styles)
            const Text(
              '9. SelectableText.rich (Native selection across styled runs):',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFFFF0F5),
              child: const SelectableText.rich(
                TextSpan(
                  text: 'Select across ',
                  style: TextStyle(fontSize: 15, color: Color(0xFF222222)),
                  children: [
                    TextSpan(
                      text: 'bold blue runs, ',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF0044BB),
                      ),
                    ),
                    TextSpan(
                      text: 'large purple text, ',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF880088),
                      ),
                    ),
                    TextSpan(
                      text: 'and emoji ✨🎯! ',
                      style: TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // 10. Mutating Rich Text Content
            const Text(
              '10. Mutating Rich Text (Preserves native view identity):',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFF5F5F5),
              child: SelectableText.rich(
                _richVersion == 1
                    ? const TextSpan(
                        text: 'Rich Config A: ',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                        children: [
                          TextSpan(
                            text: 'Initial styled span run.',
                            style: TextStyle(color: Color(0xFF008800)),
                          ),
                        ],
                      )
                    : const TextSpan(
                        text: 'Rich Config B: ',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                          color: Color(0xFF990000),
                        ),
                        children: [
                          TextSpan(
                            text:
                                'Updated run in-place without view recreation.',
                            style: TextStyle(
                              fontStyle: FontStyle.italic,
                              color: Color(0xFF000099),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: Button(
                label: 'Toggle Rich Content (v$_richVersion)',
                onPressed: () => setState(() {
                  _richVersion = _richVersion == 1 ? 2 : 1;
                }),
              ),
            ),
            const SizedBox(height: 16),

            // 11. API-fidelity closure: native selection toggle + tap callback
            const Text(
              '11. Native Selection Toggle & onTap:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFEFF7FF),
              child: SelectableText(
                _interactiveSelectionEnabled
                    ? 'Selection is enabled. Long-press to select, or tap to increment the counter.'
                    : 'Selection is disabled. Tap still uses the native onTap event.',
                enableInteractiveSelection: _interactiveSelectionEnabled,
                semanticsLabel: 'Phase 12 selectable text API fidelity sample',
                onTap: () => setState(() => _selectableTapCount++),
              ),
            ),
            const SizedBox(height: 8),
            Text('Native tap count: $_selectableTapCount'),
            const SizedBox(height: 8),
            SizedBox(
              height: 40,
              child: Button(
                label: _interactiveSelectionEnabled
                    ? 'Disable Native Selection'
                    : 'Enable Native Selection',
                onPressed: () => setState(() {
                  _interactiveSelectionEnabled = !_interactiveSelectionEnabled;
                }),
              ),
            ),
            const SizedBox(height: 16),

            // 12. API-fidelity closure: Text alignment/directionality
            const Text(
              '12. Text Alignment & Directionality:',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(8),
              color: const Color(0xFFF4F4F4),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Left aligned native Text', textAlign: TextAlign.left),
                  Text('Centred native Text', textAlign: TextAlign.center),
                  Text('Right aligned native Text', textAlign: TextAlign.right),
                  Directionality(
                    textDirection: TextDirection.rtl,
                    child: Text(
                      'RTL start alignment',
                      textAlign: TextAlign.start,
                      semanticsLabel: 'Right to left start aligned text',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
