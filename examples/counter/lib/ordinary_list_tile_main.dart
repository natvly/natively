import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _ListExample()));

class _ListExample extends StatefulWidget {
  const _ListExample();

  @override
  State<_ListExample> createState() => _ListExampleState();
}

class _ListExampleState extends State<_ListExample> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView.builder(
        controller: _controller,
        itemCount: 100,
        findChildIndexCallback: (key) => (key as ValueKey<int>).value,

        itemBuilder: (context, index) {
          return _ExampleRow(
            key: ValueKey(index),
            index: index,
            controller: _controller,
          );
        },
      ),
    );
  }
}

class _ExampleRow extends StatefulWidget {
  const _ExampleRow({super.key, required this.index, required this.controller});

  final int index;
  final ScrollController controller;

  @override
  State<_ExampleRow> createState() => _ExampleRowState();
}

int _token = 0;

class _ExampleRowState extends State<_ExampleRow> {
  final _identity = ++_token;
  var _selections = 0;
  var _details = 0;

  @override
  Widget build(BuildContext context) {
    final index = widget.index;
    if (index == 1) {
      return SizedBox(
        height: 72,

        child: TextButton(
          onPressed: () {
            final target = widget.controller.position.maxScrollExtent * 0.80;
            widget.controller.jumpTo(target);
          },

          child: const Text('Jump to distant rows'),
        ),
      );
    }

    final row = ListTile(
      onTap: () => setState(() => _selections++),

      title: Text('Fixture user $index'),

      subtitle: Text('State $_identity Body $_selections Details $_details'),

      leading: const _SampleAvatar(),

      trailing: IconButton(
        onPressed: () => setState(() => _details++),

        icon: Icon.adaptive(
          sfSymbol: SFSymbols.infoCircle,
          material: Icons.info_outline,
          semanticLabel: 'Details for row $index',
        ),
      ),
    );
    return SafeArea(
      top: false,
      bottom: false,

      child: index == 3
          ? Container(color: const Color(0xFF191919), child: row)
          : row,
    );
  }
}

class _SampleAvatar extends StatelessWidget {
  const _SampleAvatar();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 60,
      height: 60,
      decoration: const BoxDecoration(
        shape: BoxShape.circle,
        color: Color(0xFF00796A),
      ),
    );
  }
}
