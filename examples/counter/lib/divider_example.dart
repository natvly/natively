import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(themeMode: ThemeMode.light, home: _DividerExample()));
}

class _DividerExample extends StatefulWidget {
  const _DividerExample();

  @override
  State<_DividerExample> createState() => _DividerExampleState();
}

class _DividerExampleState extends State<_DividerExample> {
  bool _updated = false;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(
        dividerTheme: DividerThemeData(
          color: _updated ? const Color(0xffe05526) : const Color(0xff315ddb),
          space: _updated ? 22 : 16,
          thickness: _updated ? 6 : 4,
          indent: 12,
          endIndent: 28,
        ),
      ),

      child: _DividerExamplePage(
        updated: _updated,
        onToggle: () => setState(() => _updated = !_updated),
      ),
    );
  }
}

class _DividerExamplePage extends StatelessWidget {
  const _DividerExamplePage({
    required this.updated,
    required this.onToggle,
  });

  final bool updated;
  final void Function() onToggle;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Text(updated ? 'Updated divider theme' : 'Divider theme'),

              const SizedBox(height: 16),

              const _DividerSamples(),

              TextButton(
                onPressed: onToggle,

                child: const Text('Switch divider theme'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DividerSamples extends StatelessWidget {
  const _DividerSamples();

  @override
  Widget build(BuildContext context) {
    const local = DividerThemeData(
      color: Color(0xff1a7e58),
      space: 16,
      thickness: 4,
      indent: 18,
      endIndent: 24,
      radius: BorderRadius.all(Radius.circular(2)),
    );

    return SizedBox(
      width: 240,

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [
          const Divider(
            height: 1,
            thickness: 1,
            indent: 0,
            endIndent: 0,
            color: Color(0xff353535),
            radius: BorderRadius.zero,
          ),

          const SizedBox(height: 8),

          const Divider(),

          const Directionality(
            textDirection: TextDirection.rtl,

            child: Divider(),
          ),

          const DividerTheme(
            data: local,

            child: Divider(),
          ),

          const Padding(
            padding: EdgeInsets.only(top: 0.25),

            child: Divider(
              height: 16,
              thickness: 0,
              color: Color(0xffa130b4),
            ),
          ),

          const SizedBox(height: 8),

          const SizedBox(
            height: 90,

            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,

              children: [
                VerticalDivider(),

                DividerTheme(data: local, child: VerticalDivider()),

                VerticalDivider(
                  width: 16,
                  thickness: 0,
                  indent: 4,
                  endIndent: 8,
                  color: Color(0xffa130b4),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
