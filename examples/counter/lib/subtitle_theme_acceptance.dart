import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _SubtitleThemePage()));

class _SubtitleThemePage extends StatefulWidget {
  const _SubtitleThemePage();

  @override
  State<_SubtitleThemePage> createState() => _SubtitleThemePageState();
}

class _SubtitleThemePageState extends State<_SubtitleThemePage> {
  bool _static = true;
  bool _present = true;
  bool _changed = false;
  bool _enabled = true;
  bool _replacement = false;
  bool _rtl = false;
  int _size = 2;
  int _style = 0;
  int _alignment = 0;
  int _lead = 0;
  int _save = 0;

  @override
  Widget build(BuildContext context) {
    final bar = AppBar(
      key: const ValueKey('subtitle-bar'),
      title: const Text('Documents'),
      titleSize: AppBarTitleSize.values[_size],
      subtitle: _present
          ? Text(
              _changed ? 'Updated documents' : '3 documents',
              style: switch (_style) {
                1 => const TextStyle(
                  color: Color(0xFFC00080),
                  fontWeight: FontWeight.w700,
                ),
                2 => const TextStyle(fontSize: 18),
                _ => null,
              },
            )
          : null,
      android: AndroidAppBarStyle(
        titleAlignment: switch (_alignment) {
          1 => AndroidAppBarTitleAlignment.center,
          2 => AndroidAppBarTitleAlignment.start,
          _ => null,
        },
        expandedTitleAlignment: switch (_alignment) {
          1 => AndroidAppBarTitleAlignment.start,
          2 => AndroidAppBarTitleAlignment.center,
          _ => null,
        },
      ),
      leading: TextButton(
        key: const ValueKey('subtitle-lead'),
        onPressed: _enabled
            ? () => setState(() => _lead += _replacement ? 10 : 1)
            : null,
        child: const Text('Lead'),
      ),
      actions: [
        TextButton(
          key: const ValueKey('subtitle-save'),
          onPressed: _enabled
              ? () => setState(() => _save += _replacement ? 10 : 1)
              : null,
          child: const Text('Save'),
        ),
      ],
    );
    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: _static ? Padding(padding: EdgeInsets.zero, child: bar) : bar,
        body: Column(
          children: [
            Text(
              'Callbacks $_lead / $_save; ${_static ? 'static' : 'collapsing'} style $_style align $_alignment',
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _style = (_style + 1) % 3),
                  child: const Text('Style'),
                ),
                TextButton(
                  onPressed: () => setState(() => _changed = !_changed),
                  child: const Text('Text'),
                ),
                TextButton(
                  onPressed: () => setState(() => _present = !_present),
                  child: const Text('Subtitle'),
                ),
                TextButton(
                  onPressed: () =>
                      setState(() => _alignment = (_alignment + 1) % 3),
                  child: const Text('Align'),
                ),
              ],
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _enabled = !_enabled),
                  child: const Text('Enable'),
                ),
                TextButton(
                  onPressed: () => setState(() => _replacement = !_replacement),
                  child: const Text('Callback'),
                ),
                TextButton(
                  onPressed: () => setState(() => _static = !_static),
                  child: const Text('Mode'),
                ),
                TextButton(
                  onPressed: () => setState(() => _rtl = !_rtl),
                  child: const Text('RTL'),
                ),
              ],
            ),
            TextButton(
              onPressed: () => setState(() => _size = (_size + 1) % 3),
              child: const Text('Size'),
            ),
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < 100; i++)
                    SizedBox(height: 64, child: Text('Document row $i')),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
