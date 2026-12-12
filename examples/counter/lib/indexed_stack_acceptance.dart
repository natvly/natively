import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _IndexedStackCase()));

class _IndexedStackCase extends StatefulWidget {
  const _IndexedStackCase();

  @override
  State<_IndexedStackCase> createState() => _IndexedStackCaseState();
}

class _IndexedStackCaseState extends State<_IndexedStackCase> {
  final _alphaFocus = FocusNode();
  final _alphaScroll = ScrollController();

  int? _index = 0;
  int _underTaps = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const TextField(
              decoration: InputDecoration(hintText: 'Outside draft'),
            ),

            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _index = 0),

                  child: const Text('Show A'),
                ),

                TextButton(
                  onPressed: () => setState(() => _index = 1),

                  child: const Text('Show B'),
                ),

                TextButton(
                  onPressed: () => setState(() => _index = null),

                  child: const Text('Hide all'),
                ),
              ],
            ),

            Row(
              children: [
                TextButton(
                  onPressed: _alphaFocus.requestFocus,

                  child: const Text('Request A focus'),
                ),

                TextButton(
                  onPressed: () => _alphaScroll.jumpTo(95),

                  child: const Text('Scroll A'),
                ),
              ],
            ),

            Expanded(
              child: _StackBody(
                index: _index,
                alphaFocus: _alphaFocus,
                alphaScroll: _alphaScroll,
                underTaps: _underTaps,
                onUnderTap: () => setState(() => _underTaps++),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _alphaFocus.dispose();
    _alphaScroll.dispose();
    super.dispose();
  }
}

class _StackBody extends StatelessWidget {
  const _StackBody({
    required this.index,
    required this.alphaFocus,
    required this.alphaScroll,
    required this.underTaps,
    required this.onUnderTap,
  });

  final int? index;
  final FocusNode alphaFocus;
  final ScrollController alphaScroll;
  final int underTaps;
  final void Function() onUnderTap;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,

      children: [
        Align(
          alignment: Alignment.topRight,

          child: TextButton(
            onPressed: onUnderTap,

            child: Text('Under taps: $underTaps'),
          ),
        ),

        IndexedStack(
          sizing: StackFit.expand,
          index: index,

          children: [
            _Pane(
              key: const ValueKey('A'),
              name: 'A',
              focus: alphaFocus,
              scroll: alphaScroll,
            ),

            const _Pane(key: ValueKey('B'), name: 'B'),
          ],
        ),
      ],
    );
  }
}

class _Pane extends StatefulWidget {
  const _Pane({super.key, required this.name, this.focus, this.scroll});

  final String name;
  final FocusNode? focus;
  final ScrollController? scroll;

  @override
  State<_Pane> createState() => _PaneState();
}

class _PaneState extends State<_Pane> {
  var _taps = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextButton(
          onPressed: () => setState(() => _taps++),

          child: Text('${widget.name} taps: $_taps'),
        ),

        Expanded(
          child: SingleChildScrollView(
            controller: widget.scroll,

            child: Column(
              children: [
                const SizedBox(height: 142),

                TextField(
                  focusNode: widget.focus,
                  decoration: InputDecoration(hintText: '${widget.name} draft'),
                ),

                const SizedBox(height: 900),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
