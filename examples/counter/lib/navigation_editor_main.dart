import 'package:natively/natively.dart';

// Public API fixture for route coverage, editor retention and native back.
void main() => runApp(
  Navigator(
    onGenerateInitialRoutes: (_, _) => [
      NativePageRoute<void>(builder: (_) => const _EditorPage()),
    ],
  ),
);

class _EditorPage extends StatefulWidget {
  const _EditorPage();
  @override
  State<_EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<_EditorPage> {
  final controller = TextEditingController(text: 'Retained editor');
  final focus = FocusNode();
  String result = 'No result';

  @override
  void dispose() {
    controller.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    child: SafeArea(
      child: Column(
        children: [
          SizedBox(width: 300, height: 40, child: Text(result)),
          SizedBox(
            width: 300,
            height: 60,
            child: TextField(
              controller: controller,
              focusNode: focus,
              autofillHints: const ['username'],
            ),
          ),
          SizedBox(
            width: 300,
            height: 60,
            child: Button(label: 'Focus editor', onPressed: focus.requestFocus),
          ),
          SizedBox(
            width: 300,
            height: 60,
            child: Button(
              label: 'Cover editor',
              onPressed: () async {
                final value = await Navigator.of(context).push<String>(
                  NativePageRoute<String>(
                    builder: (context) => Container(
                      color: Colors.white,
                      child: SafeArea(
                        child: Button(
                          label: 'Reveal editor',
                          onPressed: () =>
                              Navigator.of(context).pop('returned'),
                        ),
                      ),
                    ),
                  ),
                );
                if (mounted) setState(() => result = value ?? 'Native back');
              },
            ),
          ),
        ],
      ),
    ),
  );
}
