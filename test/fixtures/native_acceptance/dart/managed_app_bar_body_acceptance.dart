import 'dart:async';

import 'package:natively/natively.dart';

// Run with: natively run -t lib/managed_app_bar_body_acceptance.dart
//
// A non-scrolling body beneath a controller-managed AppBar. The page steps
// through direct and extracted bars with extendBodyBehindAppBar off and on, so
// a native observer can check insets and identity in every configuration,
// then across one keyboard show and hide.
void main() => runApp(const _AcceptanceApp());

const _phases = [
  (extracted: false, behind: false),
  (extracted: false, behind: true),
  (extracted: true, behind: false),
  (extracted: true, behind: true),
  (extracted: false, behind: false),
];

/// Counts wrapper State creations, so retained State is observable.
int _wrapperStates = 0;

class _AcceptanceApp extends StatefulWidget {
  const _AcceptanceApp();

  @override
  State<_AcceptanceApp> createState() => _AcceptanceAppState();
}

class _AcceptanceAppState extends State<_AcceptanceApp> {
  late final Router _router = Router(
    defaultLocation: '/',
    routes: [NativeRoute(path: '/', builder: (_, _) => const _PlainBodyPage())],
  );

  @override
  Widget build(BuildContext context) => NativeApp.router(router: _router);
}

class _PlainBodyPage extends StatefulWidget {
  const _PlainBodyPage();

  @override
  State<_PlainBodyPage> createState() => _PlainBodyPageState();
}

class _PlainBodyPageState extends State<_PlainBodyPage> {
  int _phase = 0;
  Timer? _steps;

  @override
  void initState() {
    super.initState();
    _steps = Timer.periodic(const Duration(milliseconds: 1500), (timer) {
      if (!mounted || _phase == _phases.length - 1) {
        timer.cancel();
        return;
      }
      setState(() => _phase++);
    });
  }

  @override
  void dispose() {
    _steps?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final phase = _phases[_phase];

    return Scaffold(
      appBar: phase.extracted
          ? const _WrappedBar()
          : const AppBar(title: Text('Plain body')),
      extendBodyBehindAppBar: phase.behind,
      body: _SafeBody(phase: _phase),
    );
  }
}

/// Compares the allocated body top with a separate SafeArea descendant.
class _SafeBody extends StatelessWidget {
  const _SafeBody({required this.phase});

  final int phase;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final configuration = _phases[phase];

    return Stack(
      fit: StackFit.expand,

      children: [
        const Align(alignment: Alignment.topRight, child: Text('Bare top')),

        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                const Text('Safe top'),

                Text('Media top: $top'),

                Text(
                  'Phase: $phase extracted: ${configuration.extracted} '
                  'behind: ${configuration.behind}',
                ),

                Text('Wrapper states: $_wrapperStates'),

                const SizedBox(
                  width: 280,

                  child: TextField(
                    decoration: InputDecoration(hintText: 'Keyboard editor'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// An AppBar extracted behind an application-owned stateful widget.
class _WrappedBar extends StatefulWidget {
  const _WrappedBar();

  @override
  State<_WrappedBar> createState() => _WrappedBarState();
}

class _WrappedBarState extends State<_WrappedBar> {
  @override
  void initState() {
    super.initState();
    _wrapperStates++;
  }

  @override
  Widget build(BuildContext context) => const AppBar(title: Text('Plain body'));
}
