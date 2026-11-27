import 'package:natively/natively.dart';

final _iosContent = IOSSheetOptions(
  detents: const [.content, .large],
  initialDetent: .content,
  prefersGrabberVisible: true,
);

final _androidContent = AndroidSheetOptions(
  stops: const [.content, .full],
  initialStop: .content,
);

final _mixedStops = NavigationPresentation.sheet(
  ios: IOSSheetOptions(
    detents: [
      IOSSheetDetent.height('short', 120),
      IOSSheetDetent.height('medium-fixed', 400),
      IOSSheetDetent.large,
    ],
    initialDetent: IOSSheetDetent.height('medium-fixed', 400),
    prefersGrabberVisible: true,
    dismissible: false,
  ),
  android: AndroidSheetOptions(
    stops: [
      AndroidSheetStop.height(120),
      AndroidSheetStop.fraction(0.5),
      AndroidSheetStop.full,
    ],
    initialStop: AndroidSheetStop.fraction(0.5),
    showDragHandle: true,
    draggableOnNestedScroll: false,
  ),
);

final _fullEditor = NavigationPresentation.sheet(
  ios: IOSSheetOptions(detents: const [.large], dismissible: false),
  android: AndroidSheetOptions(stops: const [.full], dismissible: false),
);

final _nativeScrollStops = NavigationPresentation.sheet(
  android: AndroidSheetOptions(
    stops: [AndroidSheetStop.fraction(0.5), AndroidSheetStop.full],
    showDragHandle: true,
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
            path: '/fit',
            presentation: NavigationPresentation.sheet(
              ios: IOSSheetOptions(detents: const [.content]),
              android: AndroidSheetOptions(stops: const [.content]),
            ),
            builder: (_, _) => const _Picker(),
          ),
          NativeRoute<int>(
            path: '/mixed',
            presentation: _mixedStops,
            builder: (_, _) => const _SizedBody(),
          ),
          NativeRoute<int>(
            path: '/coincident',
            presentation: NavigationPresentation.sheet(
              ios: _iosContent,
              android: _androidContent,
            ),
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
          NativeRoute<int>(
            path: '/scaffold-fit',
            presentation: NavigationPresentation.sheet(
              android: AndroidSheetOptions(stops: const [.content]),
            ),
            builder: (_, _) => const _ScaffoldSheet(),
          ),
          NativeRoute<int>(
            path: '/scaffold-corners',
            presentation: NavigationPresentation.sheet(
              android: AndroidSheetOptions(stops: const [.full]),
            ),
            builder: (_, _) => const _ScaffoldSheet(initialSurface: Colors.red),
          ),
          NativeRoute<int>(
            path: '/scaffold-scroll',
            presentation: NavigationPresentation.sheet(
              android: AndroidSheetOptions(
                stops: const [.content],
                draggableOnNestedScroll: false,
              ),
            ),
            builder: (_, _) => const _ScaffoldSheet(scroll: true),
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
    final androidStops = Navigator.supportsAndroidSheetStopsOf(context);
    final iosContent = Navigator.supportsIOSSheetContentDetentOf(context);

    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Text('Android stops: $androidStops, iOS content: $iosContent'),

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
                    presentation: androidStops
                        ? NavigationPresentation.sheet(android: _androidContent)
                        : NavigationPresentation.sheet(ios: _iosContent),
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

            if (androidStops)
              TextButton(
                onPressed: () => received(
                  Navigator.pushPath<int>(context, '/scaffold-fit'),
                ),

                child: const Text('Fit Scaffold'),
              ),

            if (androidStops)
              TextButton(
                onPressed: () => received(
                  Navigator.pushPath<int>(context, '/scaffold-corners'),
                ),

                child: const Text('Scaffold corners'),
              ),

            if (androidStops)
              TextButton(
                onPressed: () => received(
                  Navigator.pushPath<int>(context, '/scaffold-scroll'),
                ),

                child: const Text('Scroll Scaffold'),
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

class _ScaffoldSheet extends StatefulWidget {
  const _ScaffoldSheet({
    this.scroll = false,
    this.initialSurface = const Color(0xff173653),
  });

  final bool scroll;
  final Color initialSurface;

  @override
  State<_ScaffoldSheet> createState() => _ScaffoldSheetState();
}

class _ScaffoldSheetState extends State<_ScaffoldSheet> {
  late Color? surface = widget.initialSurface;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: surface,

      appBar: const AppBar(title: Text('Scaffold sheet')),

      body: SafeArea(
        child: widget.scroll
            ? const SingleChildScrollView(
                child: SizedBox(height: 1800),
              )
            : SizedBox(
                height: 120,

                child: Center(
                  child: TextButton(
                    onPressed: () => setState(() {
                      surface = surface == const Color(0xff173653)
                          ? const Color(0xffebdbc4)
                          : null;
                    }),

                    child: const Text('Change sheet surface'),
                  ),
                ),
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
      appBar: const AppBar(title: Text('Native stops')),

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
