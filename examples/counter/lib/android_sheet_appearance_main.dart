import 'package:natively/natively.dart';

void main() {
  runApp(
    NativeApp.router(
      router: Router(
        defaultLocation: '/',
        routes: [
          NativeRoute(path: '/', builder: (_, _) => const _SheetHome()),
          NativeRoute(
            path: '/changing-sheet',
            presentation: const NavigationPresentation.sheet(),
            builder: (_, _) => const _ChangingSheetContent(),
          ),
          NativeRoute(
            path: '/short-sheet',
            presentation: const NavigationPresentation.sheet(),
            builder: (_, _) => const _ShortSheetContent(),
          ),
          NativeRoute(
            path: '/sheet',
            presentation: const NavigationPresentation.sheet(),
            builder: (_, _) => const _SheetContent(),
          ),
        ],
      ),
    ),
  );
}

class _SheetHome extends StatefulWidget {
  const _SheetHome();

  @override
  State<_SheetHome> createState() => _SheetHomeState();
}

class _SheetHomeState extends State<_SheetHome> {
  int dismissals = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Material sheet acceptance')),

      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Text('Dismissals: $dismissals'),

            TextButton(
              onPressed: () async {
                await Navigator.pushPath<void>(context, '/sheet');

                if (mounted) setState(() => dismissals++);
              },

              child: const Text('Open sheet'),
            ),

            TextButton(
              onPressed: () =>
                  Navigator.pushPath<void>(context, '/short-sheet'),

              child: const Text('Open short sheet'),
            ),

            TextButton(
              onPressed: () =>
                  Navigator.pushPath<void>(context, '/changing-sheet'),

              child: const Text('Open changing sheet'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortSheetContent extends StatelessWidget {
  const _ShortSheetContent();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(height: 200, child: Text('Short body'));
  }
}

class _ChangingSheetContent extends StatefulWidget {
  const _ChangingSheetContent();

  @override
  State<_ChangingSheetContent> createState() => _ChangingSheetContentState();
}

class _ChangingSheetContentState extends State<_ChangingSheetContent> {
  double height = 80;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);

    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          Text(
            'Viewport: ${media.size.height.toStringAsFixed(1)} '
            'inset: ${media.viewInsets.bottom.toStringAsFixed(1)}',
          ),

          const TextField(
            decoration: InputDecoration(hintText: 'Changing editor'),
          ),

          SizedBox(height: height),

          TextButton(
            onPressed: () => setState(() => height = 300),

            child: const Text('Grow content'),
          ),

          TextButton(
            onPressed: () => setState(() => height = 20),

            child: const Text('Shrink content'),
          ),
        ],
      ),
    );
  }
}

class _SheetContent extends StatefulWidget {
  const _SheetContent();

  @override
  State<_SheetContent> createState() => _SheetContentState();
}

class _SheetContentState extends State<_SheetContent> {
  bool explicitAppearance = false;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              const Text('Native Material sheet'),

              Text(
                'Safe bottom: ${media.padding.bottom.toStringAsFixed(0)} '
                'IME: ${media.viewInsets.bottom.toStringAsFixed(0)}',
              ),

              TextField(
                style: explicitAppearance
                    ? const TextStyle(color: Color(0xFF8844CC))
                    : null,
                decoration: InputDecoration(
                  hintText: 'Sheet editor',
                  hintStyle: explicitAppearance
                      ? const TextStyle(color: Color(0xFF339966))
                      : null,
                  border: explicitAppearance
                      ? const UnderlineInputBorder()
                      : null,
                ),
              ),

              const TextField(
                decoration: InputDecoration(
                  hintText: 'Default accessory',

                  suffixIcon: SizedBox(width: 24, child: Text('A')),
                ),
              ),

              const TextField(
                decoration: InputDecoration(
                  hintText: 'Explicit accessory',
                  border: OutlineInputBorder(
                    borderSide: BorderSide(color: Color(0xFFBB3355), width: 2),
                  ),

                  suffixIcon: SizedBox(width: 24, child: Text('B')),
                ),
              ),

              const Expanded(child: SizedBox()),

              TextButton(
                onPressed: () => setState(() {
                  explicitAppearance = !explicitAppearance;
                }),

                child: const Text('Toggle appearance'),
              ),

              TextButton(
                onPressed: () => Navigator.of(context).pop(),

                child: const Text('Close sheet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
