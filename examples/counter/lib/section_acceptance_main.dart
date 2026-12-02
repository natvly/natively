import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: _SectionAcceptance()));
}

class _SectionAcceptance extends StatefulWidget {
  const _SectionAcceptance();

  @override
  State<_SectionAcceptance> createState() => _SectionAcceptanceState();
}

class _SectionAcceptanceState extends State<_SectionAcceptance> {
  final _controller = ScrollController();
  final _builtRows = <int>{};
  bool _reordered = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final first = Section(
      key: const ValueKey('first'),
      header: _reordered
          ? const _CustomHeader(label: 'First custom header')
          : const Text('First heading'),

      children: [
        const _StatefulRow(key: ValueKey('shared row key'), label: 'Alpha'),

        if (_reordered) const Text('New row'),
      ],
    );
    const second = Section(
      key: ValueKey('second'),
      header: _CustomHeader(label: 'Second custom header'),
      footer: Text('Second footer'),

      children: [
        _StatefulRow(key: ValueKey('shared row key'), label: 'Beta'),
      ],
    );
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            TextButton(
              onPressed: () {
                setState(() => _reordered = true);
              },

              child: const Text('Grow and reorder'),
            ),

            TextButton(
              onPressed: () {
                _controller.jumpTo(801 * 52);
              },

              child: const Text('Jump to distant rows'),
            ),

            Expanded(
              child: ListView(
                controller: _controller,
                cacheExtent: 0,
                itemExtent: 52,

                children: [
                  ...(_reordered ? [second, first] : [first, second]),

                  Section.builder(
                    key: const ValueKey('long section'),
                    header: const Text('Long heading'),
                    itemCount: 1000,
                    itemBuilder: (_, index) {
                      if (_builtRows.add(index)) {
                        print(
                          'SECTION_BUILD index=$index count=${_builtRows.length}',
                        );
                      }
                      return Text('Lazy row $index');
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomHeader extends StatelessWidget {
  const _CustomHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(label, semanticsLabel: '$label accessible');
  }
}

class _StatefulRow extends StatefulWidget {
  const _StatefulRow({super.key, required this.label});

  final String label;

  @override
  State<_StatefulRow> createState() => _StatefulRowState();
}

class _StatefulRowState extends State<_StatefulRow> {
  int _taps = 0;

  @override
  void initState() {
    super.initState();
    print('SECTION_MOUNT ${widget.label}');
  }

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: () {
        setState(() => _taps++);
      },

      child: Text('${widget.label} taps $_taps'),
    );
  }
}
