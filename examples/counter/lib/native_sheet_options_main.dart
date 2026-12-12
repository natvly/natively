import 'package:natively/natively.dart';
import 'package:natively_widgets/src/navigation/activity.dart';

final _configured = NavigationPresentation.sheet(
  ios: IOSSheetOptions(
    detents: [.medium, .large],
    initialDetent: .large,
    prefersGrabberVisible: true,
    preferredCornerRadius: 24,
  ),
  android: AndroidSheetOptions(
    initialState: .halfExpanded,
    fitToContents: false,
    peekHeight: 140,
    halfExpandedRatio: .6,
    expandedOffset: 24,
    maxWidth: 360,
    maxHeight: 700,
    showDragHandle: true,
    dismissOnTouchOutside: false,
    accessibilityPaneTitle: 'Configured sheet',
  ),
);

final _custom = NavigationPresentation.sheet(
  ios: IOSSheetOptions(
    detents: [IOSSheetDetent.fraction('compact', .35), .large],
    initialDetent: IOSSheetDetent.fraction('compact', .35),
    prefersGrabberVisible: true,
    prefersEdgeAttachedInCompactHeight: true,
  ),
);

void main() {
  runApp(
    NativeApp.router(
      router: Router(
        defaultLocation: '/',
        routes: [
          NativeRoute(path: '/', builder: (_, _) => const _Home()),
          NativeRoute<int>(
            path: '/default',
            presentation: const .sheet(),
            builder: (_, _) => const _Content(),
          ),
          NativeRoute<int>(
            path: '/configured',
            presentation: _configured,
            builder: (_, _) => const _Content(),
          ),
          NativeRoute<int>(
            path: '/custom',
            presentation: _custom,
            builder: (_, _) => const _Content(),
          ),
        ],
      ),
    ),
  );
}

class _Home extends StatefulWidget {
  const _Home();

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  int? result;
  int completions = 0;

  Future<void> _routed(String path) async {
    final value = await Navigator.pushPath<int>(context, path);
    if (mounted)
      setState(() {
        result = value;
        completions++;
      });
  }

  Future<void> _imperative(NavigationPresentation presentation) async {
    final value = await Navigator.of(context).push<int>(
      NativePageRoute<int>(
        presentation: presentation,
        builder: (_) => const _Content(),
      ),
    );
    if (mounted)
      setState(() {
        result = value;
        completions++;
      });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Sheet options acceptance')),

      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Text('Completed: $completions result: $result'),

            TextButton(
              onPressed: () => _routed('/default'),

              child: const Text('Routed default'),
            ),

            TextButton(
              onPressed: () => _imperative(const .sheet()),

              child: const Text('Imperative default'),
            ),

            TextButton(
              onPressed: () => _routed('/configured'),

              child: const Text('Routed configured'),
            ),

            TextButton(
              onPressed: () => _imperative(_configured),

              child: const Text('Imperative configured'),
            ),

            TextButton(
              onPressed: () => _routed('/custom'),

              child: const Text('Custom detent'),
            ),

            TextButton(
              onPressed: () => _imperative(.page),

              child: const Text('Ordinary page'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Content extends StatefulWidget {
  const _Content();

  @override
  State<_Content> createState() => _ContentState();
}

class _ContentState extends State<_Content> {
  final editor = TextEditingController(text: 'retained');
  int rebuilds = 0;

  @override
  void dispose() {
    editor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final active = NavigationActivity.of(context);
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Text('Sheet content rebuilds: $rebuilds'),

            Text('Route active: $active'),

            TextField(
              controller: editor,
              decoration: const InputDecoration(hintText: 'Sheet editor'),
            ),

            TextButton(
              onPressed: () => setState(() => rebuilds++),

              child: const Text('Rebuild content'),
            ),

            TextButton(
              onPressed: () => Navigator.of(context).pop<int>(42),

              child: const Text('Return 42'),
            ),

            const SizedBox(height: 250),

            const Text('Sheet end'),
          ],
        ),
      ),
    );
  }
}
