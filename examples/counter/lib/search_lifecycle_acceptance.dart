import 'dart:io';

import 'package:natively/natively.dart';

final _router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(path: '/', builder: (context, state) => const _Home()),
    NativeRoute(
      path: '/page',
      builder: (context, state) => const _SearchPage(),
    ),
    NativeRoute(
      path: '/sheet',
      presentation: .sheet(),
      builder: (context, state) => const _SearchPage(),
    ),
  ],
);
int _created = 0;
int _disposed = 0;
int _clicks = 0;

void main() => runApp(NativeApp.router(router: _router));

class _Home extends StatelessWidget {
  const _Home();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const AppBar(title: Text('Lifecycle home')),
    body: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/page'),
            child: const Text('Open page'),
          ),
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/sheet'),
            child: const Text('Open sheet'),
          ),
        ],
      ),
    ),
  );
}

class _SearchPage extends StatefulWidget {
  const _SearchPage();

  @override
  State<_SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<_SearchPage> {
  final _search = AppBarSearchController();
  bool _dark = false;
  bool _styled = false;

  void _remove() {
    stdout.writeln(
      'LIFECYCLE remove mounted=$mounted canPop=${Navigator.canPop(context)}',
    );
    Navigator.pop(context);
    stdout.writeln('LIFECYCLE pop requested');
  }

  void _themeAndRemove() {
    stdout.writeln('LIFECYCLE theme-remove begin');
    setState(() => _dark = !_dark);
    // Fixture-only timing exercises a real Dart pop just after the theme frame.
    Future<void>.delayed(const Duration(milliseconds: 80), () {
      if (mounted) _remove();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(brightness: _dark ? Brightness.dark : Brightness.light),
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Documents'),
        subtitle: const Text('Personal workspace'),
        search: AppBarSearch(
          controller: _search,
          hintText: 'Search documents',
          queryTextStyle: _styled
              ? const TextStyle(
                  color: Color(0xFF8042B5),
                  fontWeight: FontWeight.w700,
                )
              : null,
          onChanged: (value) => stdout.writeln('LIFECYCLE changed=$value'),
          onActiveChanged: (value) => stdout.writeln('LIFECYCLE active=$value'),
          onSubmitted: (value) => stdout.writeln('LIFECYCLE submit=$value'),
          results: _Results(
            onTheme: () => setState(() => _dark = !_dark),
            onStyle: () => setState(() => _styled = !_styled),
            onRemove: _remove,
            onThemeAndRemove: _themeAndRemove,
            onCloseAndRemove: () {
              _search.close();
              _themeAndRemove();
            },
          ),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: _search.open,
              child: const Text('Open search'),
            ),
            TextButton(
              onPressed: () {
                _search.open();
                _themeAndRemove();
              },
              child: const Text('Open theme remove'),
            ),
            TextButton(
              onPressed: () {
                _search.open();
                // Fixture-only interruption, not a framework retry or delay.
                Future<void>.delayed(const Duration(milliseconds: 40), () {
                  if (mounted) _search.close();
                });
                _themeAndRemove();
              },
              child: const Text('Open cancel remove'),
            ),
            TextButton(
              onPressed: _themeAndRemove,
              child: const Text('Theme and remove hidden'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Results extends StatefulWidget {
  const _Results({
    required this.onTheme,
    required this.onStyle,
    required this.onRemove,
    required this.onThemeAndRemove,
    required this.onCloseAndRemove,
  });
  final void Function() onTheme;
  final void Function() onStyle;
  final void Function() onRemove;
  final void Function() onThemeAndRemove;
  final void Function() onCloseAndRemove;

  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  late final int _identity;

  @override
  void initState() {
    super.initState();
    _identity = ++_created;
    stdout.writeln('LIFECYCLE results-init=$_identity');
  }

  @override
  void dispose() {
    stdout.writeln('LIFECYCLE results-dispose=$_identity total=${++_disposed}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      children: [
        Text('Results state $_identity'),
        TextButton(
          onPressed: () => setState(() => _clicks++),
          child: Text('Annual report clicks $_clicks'),
        ),
        const TextButton(onPressed: null, child: Text('Unavailable report')),
        TextButton(
          onPressed: widget.onTheme,
          child: const Text('Change theme'),
        ),
        TextButton(
          onPressed: widget.onStyle,
          child: const Text('Change style'),
        ),
        TextButton(
          onPressed: widget.onRemove,
          child: const Text('Remove owner'),
        ),
        TextButton(
          onPressed: widget.onCloseAndRemove,
          child: const Text('Close theme remove'),
        ),
        TextButton(
          onPressed: widget.onThemeAndRemove,
          child: const Text('Theme and remove'),
        ),
      ],
    ),
  );
}
