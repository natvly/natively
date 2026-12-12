import 'package:natively/natively.dart';

final _router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(path: '/', builder: (_, _) => const _TitlePage()),
    NativeRoute(path: '/standard', builder: (_, _) => const _StandardPage()),
    NativeRoute(path: '/fresh', builder: (_, _) => const _FreshTitlePage()),
    NativeRoute(
      path: '/title-sheet',
      presentation: NavigationPresentation.sheet(),
      builder: (_, _) => const _FreshTitlePage(sheet: true),
    ),
  ],
);

void main() => runApp(NativeApp.router(router: _router));

class _TitlePage extends StatefulWidget {
  const _TitlePage();

  @override
  State<_TitlePage> createState() => _TitlePageState();
}

class _TitlePageState extends State<_TitlePage> {
  bool _large = false;
  bool _rtl = false;
  int _leading = 0;
  int _actions = 0;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Documents'),
        titleSize: _large ? AppBarTitleSize.large : AppBarTitleSize.medium,
        leading: IconButton(
          tooltip: 'Title leading',
          onPressed: () => setState(() => _leading++),
          icon: const Icon.adaptive(
            material: Icons.add,
            sfSymbol: SFSymbols.plus,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Title action',
            onPressed: () => setState(() => _actions++),
            icon: const Icon.adaptive(
              material: Icons.save,
              sfSymbol: SFSymbols.squareAndArrowDown,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const .all(20),
        children: [
          Text('Title callbacks: $_leading / $_actions'),
          TextButton(
            onPressed: () => setState(() => _large = !_large),
            child: const Text('Toggle title size'),
          ),
          TextButton(
            onPressed: () => setState(() => _rtl = !_rtl),
            child: const Text('Toggle title direction'),
          ),
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/standard'),
            child: const Text('Open standard'),
          ),
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/fresh'),
            child: const Text('Open fresh large'),
          ),
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/title-sheet'),
            child: const Text('Open large sheet'),
          ),
          for (var i = 0; i < 80; i++) Text('Title body row $i'),
        ],
      ),
    ),
  );
}

class _StandardPage extends StatelessWidget {
  const _StandardPage();

  @override
  Widget build(BuildContext context) => const Scaffold(
    appBar: AppBar(title: Text('Standard title')),
    body: Center(child: Text('Fresh non-scrolling standard page')),
  );
}

class _FreshTitlePage extends StatelessWidget {
  const _FreshTitlePage({this.sheet = false});

  final bool sheet;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(sheet ? 'Large sheet' : 'Fresh large'),
      automaticallyImplyLeading: false,
      titleSize: AppBarTitleSize.large,
      ios: const IOSAppBarStyle(
        actionGroups: [
          IOSBarActionGroup([ValueKey('done')]),
        ],
      ),
      actions: [
        IconButton(
          key: const ValueKey('done'),
          tooltip: 'Close large page',
          ios: const IOSBarItemStyle.prominent(fill: Color(0xff0066ff)),
          onPressed: () => Navigator.pop(context),
          icon: const Icon.adaptive(
            material: Icons.check,
            sfSymbol: SFSymbols.checkmark,
          ),
        ),
      ],
    ),
    body: const Center(child: Text('Non-scrolling large body')),
  );
}
