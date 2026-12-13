import 'package:natively/natively.dart';

void main() => runApp(
  Navigator(
    onGenerateInitialRoutes: (_, _) => [
      NativePageRoute<void>(builder: (_) => const _Home()),
    ],
  ),
);

class _Home extends StatefulWidget {
  const _Home();
  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  int returns = 0;
  Future<void> openDetail() async {
    await Navigator.of(
      context,
    ).push<String>(NativePageRoute<String>(builder: (_) => const _Detail()));
    if (mounted) setState(() => returns++);
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    alignment: .center,
    child: SizedBox(
      width: 240,
      height: 60,
      child: TextButton(
        child: Text(
          returns == 0 ? 'Open probe detail' : 'Probe home returned $returns',
        ),
        onPressed: openDetail,
      ),
    ),
  );
}

class _Detail extends StatefulWidget {
  const _Detail();

  @override
  State<_Detail> createState() => _DetailState();
}

class _DetailState extends State<_Detail> {
  final editor = TextEditingController(text: 'Retained detail');
  final focus = FocusNode();

  @override
  void dispose() {
    editor.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    child: SafeArea(
      child: Column(
        children: [
          SizedBox(
            width: 240,
            height: 60,
            child: TextButton(
              child: const Text('Pop detail'),
              onPressed: () => Navigator.of(context).pop<String>('done'),
            ),
          ),
          SizedBox(
            width: 240,
            height: 60,
            child: TextField(controller: editor, focusNode: focus),
          ),
          SizedBox(
            width: 240,
            height: 60,
            child: TextButton(
              child: const Text('Focus detail editor'),
              onPressed: focus.requestFocus,
            ),
          ),
        ],
      ),
    ),
  );
}
