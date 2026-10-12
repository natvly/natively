import 'package:natively/natively.dart';

// Internal acceptance fixture: exercises the production Navigator and native
// controls without giving a competing control a navigation action.
void main() => runApp(
  Navigator(
    onGenerateInitialRoutes: (_, _) => [
      NativePageRoute<void>(builder: (_) => const _Home()),
    ],
  ),
);

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: Alignment.center,
    child: SizedBox(
      width: 240,
      height: 60,
      child: Button(
        label: 'Open gesture priority',
        onPressed: () => Navigator.of(context).push<void>(
          NativePageRoute<void>(builder: (_) => const _PriorityPage()),
        ),
      ),
    ),
  );
}

class _PriorityPage extends StatefulWidget {
  const _PriorityPage();

  @override
  State<_PriorityPage> createState() => _PriorityPageState();
}

class _PriorityPageState extends State<_PriorityPage> {
  final vertical = ScrollController();
  final horizontal = ScrollController();
  final editor = TextEditingController(text: 'Selection stays here');
  int taps = 0;
  double verticalOffset = 0;
  double horizontalOffset = 0;

  @override
  void initState() {
    super.initState();
    vertical.addListener(_readVertical);
    horizontal.addListener(_readHorizontal);
  }

  void _readVertical() => setState(() => verticalOffset = vertical.offset);
  void _readHorizontal() =>
      setState(() => horizontalOffset = horizontal.offset);

  @override
  void dispose() {
    vertical.dispose();
    horizontal.dispose();
    editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    child: SafeArea(
      child: Column(
        children: [
          Container(
            alignment: Alignment.centerLeft,
            height: 56,
            child: SizedBox(
              width: 100,
              height: 56,
              child: Button(
                label: 'Edge action',
                onPressed: () => setState(() => taps++),
              ),
            ),
          ),
          SizedBox(
            width: 240,
            height: 56,
            child: Button(
              label: 'Content action',
              onPressed: () => setState(() => taps++),
            ),
          ),
          Text('Control taps $taps'),
          SizedBox(
            width: 300,
            height: 35,
            child: TextField(controller: editor),
          ),
          const SizedBox(
            width: 380,
            height: 58,
            child: SelectableText('Select this native text without navigating'),
          ),
          Text('Vertical offset ${verticalOffset.toStringAsFixed(0)}'),
          Text('Horizontal offset ${horizontalOffset.toStringAsFixed(0)}'),
          Expanded(
            child: ListView(
              controller: vertical,
              children: [
                SizedBox(
                  height: 110,
                  child: ListView(
                    controller: horizontal,
                    scrollDirection: Axis.horizontal,
                    children: [
                      for (var i = 0; i < 12; i++)
                        Container(
                          width: 160,
                          alignment: Alignment.center,
                          child: Text('Horizontal item $i'),
                        ),
                    ],
                  ),
                ),
                for (var i = 0; i < 30; i++)
                  Container(
                    height: 72,
                    alignment: Alignment.center,
                    child: Text('Vertical item $i'),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
