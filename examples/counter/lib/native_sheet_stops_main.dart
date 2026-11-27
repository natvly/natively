import 'package:natively/natively.dart';

final _contentStops = NavigationPresentation.sheet(
  stops: const [.content, .full],
  initialStop: .content,
  ios: IOSSheetOptions(prefersGrabberVisible: true),
);

final _mixedStops = NavigationPresentation.sheet(
  stops: [SheetStop.height(120), SheetStop.fraction(0.5), SheetStop.full],
  initialStop: SheetStop.fraction(0.5),
  ios: IOSSheetOptions(prefersGrabberVisible: true, dismissible: false),
  android: AndroidSheetOptions(
    showDragHandle: true,
    draggableOnNestedScroll: false,
  ),
);

final _fullEditor = NavigationPresentation.sheet(
  stops: const [.full],
  ios: IOSSheetOptions(dismissible: false),
  android: AndroidSheetOptions(dismissible: false),
);

final _nativeScrollStops = NavigationPresentation.sheet(
  stops: [SheetStop.fraction(0.5), SheetStop.full],
  ios: IOSSheetOptions(prefersGrabberVisible: true),
  android: AndroidSheetOptions(showDragHandle: true),
);

void main() {
  runApp(
    NativeApp.router(
      router: Router(
        defaultLocation: '/',
        routes: [
          NativeRoute(path: '/', builder: (_, _) => const _Home()),
          NativeRoute<int>(
            path: '/fit',
            presentation: const .sheet(stops: [.content]),
            builder: (_, _) => const _Picker(),
          ),
          NativeRoute<int>(
            path: '/mixed',
            presentation: _mixedStops,
            builder: (_, _) => const _SizedBody(),
          ),
          NativeRoute<int>(
            path: '/coincident',
            presentation: _contentStops,
            builder: (_, _) => const _SizedBody(),
          ),
          NativeRoute<int>(
            path: '/default',
            presentation: const .sheet(),
            builder: (_, _) => const _SizedBody(),
          ),
          NativeRoute<int>(
            path: '/native-scroll',
            presentation: _nativeScrollStops,
            builder: (_, _) => const _SizedBody(),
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
  String result = 'No result';

  Future<void> received(Future<int?> future) async {
    final value = await future;
    if (!mounted) return;
    setState(() => result = 'Result: $value');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Text('Support: ${Navigator.sheetStopSupportOf(context).name}'),

            Text(result),

            TextButton(
              onPressed: () =>
                  received(Navigator.pushPath<int>(context, '/fit')),

              child: const Text('Fit picker'),
            ),

            TextButton(
              onPressed: () => received(
                Navigator.push<int>(
                  context,
                  NativePageRoute<int>(
                    presentation: _contentStops,
                    builder: (_) => const _Picker(),
                  ),
                ),
              ),

              child: const Text('Content then full'),
            ),

            TextButton(
              onPressed: () =>
                  received(Navigator.pushPath<int>(context, '/mixed')),

              child: const Text('Mixed stops'),
            ),

            TextButton(
              onPressed: () =>
                  received(Navigator.pushPath<int>(context, '/coincident')),

              child: const Text('Coincident stops'),
            ),

            TextButton(
              onPressed: () =>
                  received(Navigator.pushPath<int>(context, '/default')),

              child: const Text('Native defaults'),
            ),

            TextButton(
              onPressed: () =>
                  received(Navigator.pushPath<int>(context, '/native-scroll')),

              child: const Text('Native scroll expands'),
            ),

            TextButton(
              onPressed: () => received(
                Navigator.push<int>(
                  context,
                  NativePageRoute<int>(
                    presentation: _fullEditor,
                    builder: (_) => const _Editor(),
                  ),
                ),
              ),

              child: const Text('Full editor'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Picker extends StatefulWidget {
  const _Picker();

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  double height = 180;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,

      child: SafeArea(
        child: Column(
          mainAxisAlignment: .center,

          children: [
            TextButton(
              onPressed: () =>
                  setState(() => height = height == 180 ? 290 : 180),

              child: const Text('Resize picker'),
            ),

            TextButton(
              onPressed: () => Navigator.pop(context, 42),

              child: const Text('Choose 42'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SizedBody extends StatelessWidget {
  const _SizedBody();

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context).height;
    return Scaffold(
      appBar: const AppBar(title: Text('Shared stops')),

      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: .stretch,

            children: [
              TextButton(
                onPressed: () => Navigator.pop(context, 12),

                child: Text('Viewport: ${viewport.toStringAsFixed(1)}'),
              ),

              const TextField(
                decoration: InputDecoration(hintText: 'Mixed stop editor'),
              ),

              for (var index = 2; index < 60; index++)
                SizedBox(height: 48, child: Text('Row $index')),
            ],
          ),
        ),
      ),
    );
  }
}

class _Editor extends StatelessWidget {
  const _Editor();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add Note'),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 27),

            child: const Text('Save'),
          ),
        ],
      ),

      body: const TextField(
        autofocus: true,
        maxLines: null,
        decoration: InputDecoration(hintText: 'Write a note'),
      ),
    );
  }
}
