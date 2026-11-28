import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: _Home()));
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: FilledButton(
            onPressed: () {
              Navigator.of(context).push(
                NativePageRoute<void>(builder: (_) => const _Pager()),
              );
            },

            child: const Text('Open pager'),
          ),
        ),
      ),
    );
  }
}

class _Pager extends StatefulWidget {
  const _Pager();

  @override
  State<_Pager> createState() => _PagerState();
}

class _PagerState extends State<_Pager> {
  final _controller = PageController();
  final _changes = <int>[];
  var _progress = 0.0;
  var _greatestFraction = 0.0;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_observe);
  }

  void _observe() {
    final page = _controller.page;
    if (page == null) return;

    setState(() {
      _progress = page;
      final fraction = (page - page.round()).abs();
      if (fraction > _greatestFraction) _greatestFraction = fraction;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Paging')),

      body: SafeArea(
        top: false,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Text('Page ${_progress.toStringAsFixed(3)}'),

            Text('Fraction ${_greatestFraction.toStringAsFixed(3)}'),

            Text('Changes ${_changes.join(",")}'),

            FilledButton(
              onPressed: () {
                _controller.nextPage(
                  duration: const Duration(milliseconds: 350),
                  curve: Curves.easeInOut,
                );
              },

              child: const Text('Continue'),
            ),

            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: 100,
                onPageChanged: (page) {
                  setState(() => _changes.add(page));
                },

                itemBuilder: (context, index) {
                  return _Slide(key: ValueKey(index), index: index);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Slide extends StatelessWidget {
  const _Slide({required super.key, required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: index.isEven ? const Color(0xffe3efea) : const Color(0xffdce7ff),

      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Text('Slide ${index + 1}', style: const TextStyle(fontSize: 30)),

            const SizedBox(height: 420),

            Text('Details ${index + 1}'),

            const SizedBox(height: 420),

            Text('End ${index + 1}'),

            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}
