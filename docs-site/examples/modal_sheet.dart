import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: SheetExample()));
}

class SheetExample extends StatefulWidget {
  const SheetExample({super.key});

  @override
  State<SheetExample> createState() => _SheetExampleState();
}

class _SheetExampleState extends State<SheetExample> {
  int? _choice;

  Future<void> _openSheet() async {
    final support = Navigator.sheetStopSupportOf(context);
    final presentation = support == SheetStopSupport.unavailable
        ? const NavigationPresentation.sheet()
        : NavigationPresentation.sheet(
            stops: const [.content, .full],
            initialStop: .content,
            ios: IOSSheetOptions(prefersGrabberVisible: true),
            android: AndroidSheetOptions(
              showDragHandle: true,
              accessibilityPaneTitle: 'Choose a value',
            ),
          );

    final choice = await Navigator.push<int>(
      context,
      NativePageRoute<int>(
        builder: (_) => const _ChoiceSheet(),
        presentation: presentation,
      ),
    );

    if (!mounted) return;
    setState(() => _choice = choice);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Text(_choice == null ? 'No selection' : 'Selected $_choice'),

            TextButton(onPressed: _openSheet, child: const Text('Open sheet')),
          ],
        ),
      ),
    );
  }
}

class _ChoiceSheet extends StatelessWidget {
  const _ChoiceSheet();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            TextButton(
              onPressed: () => Navigator.pop<int>(context, 42),

              child: const Text('Choose 42'),
            ),
          ],
        ),
      ),
    );
  }
}
