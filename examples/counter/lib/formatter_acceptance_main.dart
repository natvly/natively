import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart';

void main() => runApp(const FormatterAcceptanceScreen());

/// Isolated manual acceptance surface; clipboard buttons seed native Paste.
class FormatterAcceptanceScreen extends StatefulWidget {
  const FormatterAcceptanceScreen({super.key});

  @override
  State<FormatterAcceptanceScreen> createState() => _FormatterAcceptanceState();
}

class _FormatterAcceptanceState extends State<FormatterAcceptanceScreen> {
  MaxLengthEnforcement _mode = MaxLengthEnforcement.enforced;

  Widget _button(String title, VoidCallback action) => SizedBox(
    height: 44,
    child: Button(label: title, onPressed: action),
  );

  @override
  Widget build(BuildContext context) => AutofillGroup(
    child: ListView(
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.viewPaddingOf(context).top + 12,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      children: [
        const Text('Formatter acceptance', style: TextStyle(fontSize: 24)),
        _button(
          'Mode: ${_mode.name}',
          () => setState(() {
            _mode = MaxLengthEnforcement.values[(_mode.index + 1) % 3];
          }),
        ),
        const Text('Multiline / 20 graphemes / 1–5 lines'),
        TextField(
          minLines: 1,
          maxLines: 5,
          maxLength: 20,
          maxLengthEnforcement: _mode,
          autocorrect: false,
          decoration: const InputDecoration(
            hintText: 'Multiline',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Digits only / paste and middle edits'),
        TextFormField(
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autocorrect: false,
          autofillHints: const [AutofillHints.username],
          decoration: const InputDecoration(
            hintText: 'Digits',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 12),
        const Text('Secure / 5 graphemes'),
        TextField(
          obscureText: true,
          maxLength: 5,
          maxLengthEnforcement: _mode,
          autofillHints: const [AutofillHints.password],
          decoration: const InputDecoration(
            hintText: 'Secure',
            border: OutlineInputBorder(),
          ),
        ),
        _button(
          'Copy mixed oversized text',
          () => Clipboard.setData(
            const ClipboardData(text: 'abc12def345678901234567890'),
          ),
        ),
        _button(
          'Copy emoji sample',
          () => Clipboard.setData(
            const ClipboardData(
              text: '😀🇳🇬👨‍👩‍👧‍👦e\u0301é😀🇳🇬👨‍👩‍👧‍👦é',
            ),
          ),
        ),
        _button(
          'Copy many lines',
          () => Clipboard.setData(
            ClipboardData(
              text: List.generate(20, (i) => 'Line ${i + 1}').join('\n'),
            ),
          ),
        ),
      ],
    ),
  );
}
