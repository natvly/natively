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
    final choice = await Navigator.push<int>(
      context,
      NativePageRoute<int>(
        builder: (_) => const _ChoiceSheet(),
        presentation: NavigationPresentation.sheet(
          ios: IOSSheetOptions(
            detents: [IOSSheetDetent.medium, IOSSheetDetent.large],
            initialDetent: IOSSheetDetent.medium,
          ),
          android: AndroidSheetOptions(
            initialState: AndroidSheetState.expanded,
            showDragHandle: true,
            accessibilityPaneTitle: 'Choose a value',
          ),
        ),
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
    return Center(
      child: TextButton(
        onPressed: () => Navigator.pop<int>(context, 42),

        child: const Text('Choose 42'),
      ),
    );
  }
}
