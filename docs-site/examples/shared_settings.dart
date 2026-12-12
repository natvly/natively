import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: ReadingSettings()));
}

class ReadingSettings extends StatefulWidget {
  const ReadingSettings({super.key});

  @override
  State<ReadingSettings> createState() => _ReadingSettingsState();
}

class _ReadingSettingsState extends State<ReadingSettings> {
  final _compact = ValueNotifier(false);
  final _articles = ['maps', 'trains'];

  @override
  void initState() {
    super.initState();
    _compact.addListener(_refresh);
  }

  void _refresh() => setState(() {});

  @override
  void dispose() {
    _compact.removeListener(_refresh);
    _compact.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ReadingDensity(
      compact: _compact.value,

      child: Scaffold(
        appBar: const AppBar(title: Text('Reading settings')),

        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                TextButton(
                  onPressed: () => _compact.value = !_compact.value,

                  child: const Text('Change density'),
                ),

                TextButton(
                  onPressed: () =>
                      setState(() => _articles.add(_articles.removeAt(0))),

                  child: const Text('Swap articles'),
                ),

                for (final article in _articles)
                  ArticleRow(key: ValueKey(article), title: article),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ReadingDensity extends InheritedWidget {
  const ReadingDensity({
    super.key,
    required this.compact,
    required super.child,
  });

  final bool compact;

  static bool compactOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<ReadingDensity>()!
        .compact;
  }

  @override
  bool updateShouldNotify(ReadingDensity oldWidget) =>
      compact != oldWidget.compact;
}

class ArticleRow extends StatefulWidget {
  const ArticleRow({super.key, required this.title});

  final String title;

  @override
  State<ArticleRow> createState() => _ArticleRowState();
}

class _ArticleRowState extends State<ArticleRow> {
  bool _read = false;

  @override
  Widget build(BuildContext context) {
    final compact = ReadingDensity.compactOf(context);
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 4 : 16),

      child: TextButton(
        onPressed: () => setState(() => _read = !_read),

        child: Text('${widget.title}: ${_read ? 'read' : 'unread'}'),
      ),
    );
  }
}
