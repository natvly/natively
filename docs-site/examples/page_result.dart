import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: LabelPage()));
}

class LabelPage extends StatefulWidget {
  const LabelPage({super.key});

  @override
  State<LabelPage> createState() => _LabelPageState();
}

class _LabelPageState extends State<LabelPage> {
  String _label = 'No label';

  Future<void> _pick(BuildContext context) async {
    final label = await Navigator.push<String>(
      context,
      NativePageRoute<String>(
        settings: const RouteSettings(name: 'label-picker'),
        builder: (context) => const LabelPicker(),
      ),
    );
    if (!mounted || label == null) return;

    setState(() => _label = label);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Label')),

      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 12,

          children: [
            Text(_label),

            TextButton(
              onPressed: () => _pick(context),
              child: const Text('Choose label'),
            ),
          ],
        ),
      ),
    );
  }
}

class LabelPicker extends StatelessWidget {
  const LabelPicker({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Choose label')),

      body: Center(
        child: TextButton(
          onPressed: () => Navigator.pop<String>(context, 'Favorite'),

          child: const Text('Favorite'),
        ),
      ),
    );
  }
}
