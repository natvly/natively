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
    final iosContent = Navigator.supportsIOSSheetContentDetentOf(context);
    final androidStops = Navigator.supportsAndroidSheetStopsOf(context);
    final presentation = NavigationPresentation.sheet(
      ios: iosContent
          ? IOSSheetOptions(
              detents: const [.content, .large],
              initialDetent: .content,
              prefersGrabberVisible: true,
            )
          : null,
      android: androidStops
          ? AndroidSheetOptions(
              stops: const [.content, .full],
              initialStop: .content,
              showDragHandle: true,
              accessibilityPaneTitle: 'Choose a value',
            )
          : null,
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
