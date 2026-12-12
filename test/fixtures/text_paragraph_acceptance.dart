// Built through the managed Chat target, whose dependencies include the facade.
// ignore: depend_on_referenced_packages
import 'package:natively/natively.dart';

import 'paragraph_sample.dart';

/// Task-owned application fixture. Normal Chat screens contain no probe controls.
void main() {
  runApp(const NativeApp(home: ParagraphAcceptance()));
}

class ParagraphAcceptance extends StatefulWidget {
  const ParagraphAcceptance({super.key});

  @override
  State<ParagraphAcceptance> createState() => _ParagraphAcceptanceState();
}

class _ParagraphAcceptanceState extends State<ParagraphAcceptance> {
  bool _large = false;
  bool _rtl = false;
  bool _cleared = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Native paragraphs')),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              for (final mode in TextOverflow.values)
                ParagraphSample(
                  key: ValueKey(mode),
                  label: mode.name,
                  mode: _cleared ? null : mode,
                  scale: _large ? 1.6 : 1,
                  rtl: _rtl,
                  rich: false,
                ),

              ParagraphSample(
                label: 'rich',
                mode: _cleared ? null : TextOverflow.ellipsis,
                scale: _large ? 1.6 : 1,
                rtl: _rtl,
                rich: true,
              ),

              ParagraphSample(
                label: 'vertical',
                mode: _cleared ? null : TextOverflow.fade,
                scale: _large ? 1.6 : 1,
                rtl: _rtl,
                rich: false,
                wrap: true,
                height: 25,
              ),

              TextButton(
                onPressed: () {
                  setState(() => _large = !_large);
                },

                child: const Text('Scale'),
              ),

              TextButton(
                onPressed: () {
                  setState(() => _rtl = !_rtl);
                },

                child: const Text('Direction'),
              ),

              TextButton(
                onPressed: () {
                  setState(() => _cleared = !_cleared);
                },

                child: const Text('Clear modes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
