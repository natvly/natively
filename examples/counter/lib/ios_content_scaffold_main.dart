import 'package:natively/natively.dart';

final _contentSheet = NavigationPresentation.sheet(
  ios: IOSSheetOptions(detents: const [.content], prefersGrabberVisible: true),
);

final _mixedSheet = NavigationPresentation.sheet(
  ios: IOSSheetOptions(
    detents: const [.content, .large],
    prefersGrabberVisible: true,
  ),
);

void main() {
  runApp(const NativeApp(home: _Home()));
}

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: .min,

          children: [
            for (final (label, presentation, expands) in [
              ('Short content', _contentSheet, false),
              ('Expanding content', _contentSheet, true),
              ('Content and large', _mixedSheet, false),
              ('Default sheet', const NavigationPresentation.sheet(), false),
              ('Ordinary page', NavigationPresentation.page, false),
            ])
              TextButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  NativePageRoute<void>(
                    presentation: presentation,
                    builder: (_) => _SheetBody(expands: expands),
                  ),
                ),

                child: Text(label),
              ),

            TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                NativePageRoute<void>(
                  presentation: _contentSheet,
                  builder: (_) => const _ScrollingSheet(),
                ),
              ),

              child: const Text('Primary scroll'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ScrollingSheet extends StatelessWidget {
  const _ScrollingSheet();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Primary scroll detent'),

        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),

            child: const Text('Close scroll'),
          ),
        ],
      ),

      body: ListView(
        children: [
          for (var i = 1; i <= 35; i++)
            SizedBox(height: 48, child: Text('Scrollable row $i')),
        ],
      ),
    );
  }
}

class _SheetBody extends StatefulWidget {
  const _SheetBody({required this.expands});

  final bool expands;

  @override
  State<_SheetBody> createState() => _SheetBodyState();
}

class _SheetBodyState extends State<_SheetBody> {
  var _grows = false;

  @override
  Widget build(BuildContext context) {
    final viewport = MediaQuery.sizeOf(context).height.round();

    return Scaffold(
      appBar: const AppBar(title: Text('Scaffold detent')),

      body: SafeArea(
        top: false,

        child: SizedBox(
          height: widget.expands ? null : (_grows ? 240 : 120),

          child: Column(
            mainAxisAlignment: .center,

            children: [
              Text('Viewport: $viewport'),

              TextButton(
                onPressed: () => setState(() => _grows = !_grows),

                child: Text(_grows ? 'Shrink body' : 'Grow body'),
              ),

              TextButton(
                onPressed: () => Navigator.pop(context),

                child: const Text('Close detent'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
