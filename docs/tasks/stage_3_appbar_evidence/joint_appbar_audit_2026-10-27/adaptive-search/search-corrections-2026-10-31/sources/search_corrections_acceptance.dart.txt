// Disposable focused reproduction; owner example is untouched.
// ignore_for_file: avoid_print
import 'package:natively/natively.dart';
import 'dart:io';

void trace(String message) {
  print(message);
  File('${Directory.systemTemp.path}/correction-dart.log').writeAsStringSync(
    '${DateTime.now().toIso8601String()} $message\n',
    mode: FileMode.append,
  );
}

void main() => runApp(const NativeApp(home: SearchCorrectionPage()));

class SearchCorrectionPage extends StatefulWidget {
  const SearchCorrectionPage({super.key});

  @override
  State<SearchCorrectionPage> createState() => _PageState();
}

class _PageState extends State<SearchCorrectionPage> {
  final controller = AppBarSearchController();
  bool retain = true;
  bool dark = false;
  bool integrated = true;
  int submitted = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(brightness: MediaQuery.platformBrightnessOf(context)),
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        titleSize: .large,
        title: const Text('Chats'),
        subtitle: const Text('3 unread chats'),
        leading: TextButton(
          onPressed: controller.open,
          child: const Text('Open search'),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => dark = !dark),
            child: const Text('Theme'),
          ),
        ],
        search: AppBarSearch(
          controller: controller,
          hintText: 'Search for anything',
          placement: integrated
              ? AppBarSearchPlacement.appBar
              : AppBarSearchPlacement.automatic,
          entry: AppBarSearchEntry.icon,
          retainResultsOnClose: retain,
          onSubmitted: (query) {
            submitted++;
            trace('CORRECTION submitted=$submitted query=$query');
          },
          onActiveChanged: (active) =>
              trace('CORRECTION active=$active retain=$retain'),
          resultsBuilder: (context, query) =>
              CorrectionResults(query: query, close: controller.close),
        ),
      ),
      body: ListView(
        keyboardDismissBehavior: .onDrag,
        children: [
          TextButton(
            onPressed: () => setState(() => retain = !retain),
            child: Text('Retention $retain'),
          ),
          TextButton(
            onPressed: controller.open,
            child: const Text('Open programmatically'),
          ),
          TextButton(
            onPressed: () {
              controller.open();
              Future<void>.delayed(const Duration(milliseconds: 80), () {
                if (mounted) controller.close();
              });
            },
            child: const Text('Reverse opening'),
          ),
          TextButton(
            onPressed: () => setState(() => integrated = !integrated),
            child: Text('Integrated $integrated'),
          ),
          const TextField(
            decoration: InputDecoration(hintText: 'Ordinary editor'),
          ),
          for (var i = 0; i < 40; i++) CorrectionRow(index: i, prefix: 'Page'),
        ],
      ),
    ),
  );
}

class CorrectionResults extends StatefulWidget {
  const CorrectionResults({
    required this.query,
    required this.close,
    super.key,
  });

  final String query;
  final void Function() close;

  @override
  State<CorrectionResults> createState() => _ResultsState();
}

class _ResultsState extends State<CorrectionResults> {
  @override
  void initState() {
    super.initState();
    trace('CORRECTION results mount');
  }

  @override
  void dispose() {
    trace('CORRECTION results dispose');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final viewInsets = MediaQuery.viewInsetsOf(context);
    trace(
      'CORRECTION query=${widget.query} padding=$padding keyboard=$viewInsets',
    );
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: ListView(
        padding: EdgeInsets.only(
          top: padding.top,
          bottom: viewInsets.bottom + padding.bottom,
        ),
        keyboardDismissBehavior: .onDrag,
        children: [
          TextButton(
            onPressed: widget.close,
            child: const Text('Close search'),
          ),
          for (var i = 0; i < 40; i++)
            CorrectionRow(index: i, prefix: 'Result'),
        ],
      ),
    );
  }
}

class CorrectionRow extends StatelessWidget {
  const CorrectionRow({required this.index, required this.prefix, super.key});

  final int index;
  final String prefix;

  @override
  Widget build(BuildContext context) => Container(
    height: 120,
    color: Color(
      0xff000000 |
          (0x30 + index * 23 % 200) << 16 |
          (0x60 + index * 13 % 150) << 8 |
          0x90,
    ),
    child: Center(child: Text('$prefix $index')),
  );
}
