import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: MediaCardPage()));
}

class MediaCardPage extends StatefulWidget {
  const MediaCardPage({super.key});

  @override
  State<MediaCardPage> createState() => _MediaCardPageState();
}

class _MediaCardPageState extends State<MediaCardPage> {
  String _clipboardStatus = '';

  void _copy() {
    Clipboard.setData(const ClipboardData(text: 'AT-1024'));
    setState(() => _clipboardStatus = 'Reference copied');
  }

  void _paste() {
    final text = Clipboard.getData(Clipboard.kTextPlain)?.text;
    setState(
      () => _clipboardStatus = text == null
          ? 'No plain text to paste'
          : 'Pasted $text',
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Project card')),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 14,

            children: [
              SizedBox(
                width: 96,
                height: 96,

                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(12)),

                  child: Image.asset(
                    'assets/sample.png',
                    semanticLabel: 'Natively logo',
                    fit: BoxFit.contain,
                    frameBuilder: (context, child, frame, _) {
                      return frame == null
                          ? const Center(child: CircularProgressIndicator())
                          : child;
                    },
                    errorBuilder: (context, error, stack) {
                      return const Center(child: Text('Image unavailable'));
                    },
                  ),
                ),
              ),

              const Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'Project '),

                    TextSpan(
                      text: 'Atlas',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),

              const SelectableText('Reference number AT-1024'),

              TextButton(onPressed: _copy, child: const Text('Copy reference')),

              TextButton(
                onPressed: _paste,
                child: const Text('Paste reference'),
              ),

              if (_clipboardStatus.isNotEmpty) Text(_clipboardStatus),
            ],
          ),
        ),
      ),
    );
  }
}
