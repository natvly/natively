import 'dart:async';

import 'package:natively/natively.dart';

// Run with: natively run -t lib/managed_app_bar_lifecycle_acceptance.dart
//
// Managed AppBars across route replacement, a nested Navigator and that
// Navigator's scoped retirement and recreation. Each page advances its own
// steps on a timer, so a native observer can check every stage without input.
void main() => runApp(const _LifecycleApp());

const _step = Duration(milliseconds: 2000);

class _LifecycleApp extends StatefulWidget {
  const _LifecycleApp();

  @override
  State<_LifecycleApp> createState() => _LifecycleAppState();
}

class _LifecycleAppState extends State<_LifecycleApp> {
  late final Router _router = Router(
    defaultLocation: '/a',
    routes: [
      NativeRoute(path: '/a', builder: (_, _) => const _RouteA()),
      NativeRoute(path: '/b', builder: (_, _) => const _RouteB()),
    ],
  );

  @override
  Widget build(BuildContext context) => NativeApp.router(router: _router);
}

/// Replaces itself with route B after one step.
class _RouteA extends StatefulWidget {
  const _RouteA();

  @override
  State<_RouteA> createState() => _RouteAState();
}

class _RouteAState extends State<_RouteA> {
  Timer? _replace;

  @override
  void initState() {
    super.initState();
    _replace = Timer(_step, () {
      if (mounted) Navigator.goPath(context, '/b');
    });
  }

  @override
  void dispose() {
    _replace?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Route A'),
      actions: [
        IconButton(
          key: const ValueKey('a-action'),
          icon: const Icon.adaptive(
            material: Icons.save,
            sfSymbol: SFSymbols.squareAndArrowDown,
          ),
          tooltip: 'A action',
          onPressed: () {},
        ),
      ],
    ),
    body: const SafeArea(
      child: Padding(padding: EdgeInsets.all(16), child: Text('Page A')),
    ),
  );
}

/// Hosts a nested Navigator, then retires and recreates it.
class _RouteB extends StatefulWidget {
  const _RouteB();

  @override
  State<_RouteB> createState() => _RouteBState();
}

class _RouteBState extends State<_RouteB> {
  // 0: nested shown; 1: nested retired; 2: nested recreated.
  int _stage = 0;
  Timer? _steps;

  @override
  void initState() {
    super.initState();
    _steps = Timer.periodic(_step, (timer) {
      if (!mounted || _stage == 2) {
        timer.cancel();
        return;
      }
      setState(() => _stage++);
    });
  }

  @override
  void dispose() {
    _steps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Route B'),
      actions: [
        IconButton(
          key: const ValueKey('b-action'),
          icon: const Icon.adaptive(
            material: Icons.check,
            sfSymbol: SFSymbols.checkmark,
          ),
          tooltip: 'B action',
          onPressed: () {},
        ),
      ],
    ),
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Route B stage: $_stage'),
            Expanded(
              child: _stage == 1
                  ? const Text('Nested retired')
                  : Navigator(
                      key: ValueKey('nested-${_stage == 0 ? 0 : 1}'),
                      onGenerateInitialRoutes: (_, _) => [
                        NativePageRoute<void>(
                          builder: (_) => const _NestedPage(),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _NestedPage extends StatelessWidget {
  const _NestedPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Nested'),
      actions: [
        IconButton(
          key: const ValueKey('nested-action'),
          icon: const Icon.adaptive(
            material: Icons.arrow_back,
            sfSymbol: SFSymbols.arrowBackward,
          ),
          tooltip: 'Nested action',
          onPressed: () {},
        ),
      ],
    ),
    body: const SafeArea(
      child: Padding(padding: EdgeInsets.all(16), child: Text('Nested page')),
    ),
  );
}
