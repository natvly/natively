import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: DraftEditor()));
}

class DraftEditor extends StatefulWidget {
  const DraftEditor({super.key});

  @override
  State<DraftEditor> createState() => _DraftEditorState();
}

class _DraftEditorState extends State<DraftEditor> {
  final _editor = TextEditingController();
  final _focus = FocusNode();
  int _userEdits = 0;

  void _restoreDraft() {
    _editor.value = const TextEditingValue(
      text: 'Draft for the workshop',
      selection: TextSelection(baseOffset: 0, extentOffset: 5),
      composing: TextRange.empty,
    );

    _focus.requestFocus();
  }

  @override
  void dispose() {
    _editor.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.brightnessOf(context) == Brightness.dark;
    final colors = Theme.colorSchemeOf(context);
    final foreground =
        colors?.onSurface ?? (dark ? Colors.white : Colors.black);
    final hintColor =
        colors?.onSurfaceVariant ??
        (dark ? const Color(0xFFAFB5C0) : const Color(0xFF555B65));

    return Scaffold(
      appBar: const AppBar(title: Text('Workshop notes')),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,

            children: [
              TextField(
                controller: _editor,
                focusNode: _focus,
                onChanged: (_) => setState(() => _userEdits++),
                style: TextStyle(color: foreground),
                decoration: InputDecoration(
                  hintText: 'Working draft',
                  hintStyle: TextStyle(color: hintColor),
                ),
              ),

              TextButton(
                onPressed: _restoreDraft,

                child: const Text('Restore draft and select title'),
              ),

              Text('User edits: $_userEdits'),

              SelectableText.rich(
                style: TextStyle(color: foreground),

                const TextSpan(
                  children: [
                    TextSpan(text: 'Reference '),

                    TextSpan(
                      text: 'WS-42',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
