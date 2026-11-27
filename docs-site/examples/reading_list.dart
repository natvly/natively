import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: ReadingListPage()));
}

class ReadingListPage extends StatefulWidget {
  const ReadingListPage({super.key});

  @override
  State<ReadingListPage> createState() => _ReadingListPageState();
}

class _ReadingListPageState extends State<ReadingListPage> {
  final _scroll = ScrollController();

  Future<void> _returnToTop() async {
    if (!_scroll.hasClients) return;

    await _scroll.animateTo(
      0,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reading list'),

        actions: [
          TextButton(onPressed: _returnToTop, child: const Text('Top')),
        ],
      ),

      body: SafeArea(
        child: Scrollbar(
          controller: _scroll,

          child: ListView.builder(
            controller: _scroll,
            itemCount: 80,
            itemExtent: 52,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemBuilder: (context, index) {
              return Align(
                alignment: AlignmentDirectional.centerStart,

                child: Text('Reading item ${index + 1}'),
              );
            },
          ),
        ),
      ),
    );
  }
}
