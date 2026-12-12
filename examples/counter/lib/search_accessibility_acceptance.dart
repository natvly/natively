import 'dart:io';

import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _SearchAccessibilityPage()));

class _SearchAccessibilityPage extends StatefulWidget {
  const _SearchAccessibilityPage();

  @override
  State<_SearchAccessibilityPage> createState() =>
      _SearchAccessibilityPageState();
}

class _SearchAccessibilityPageState extends State<_SearchAccessibilityPage> {
  final _search = AppBarSearchController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    appBar: AppBar(
      title: const Text('Accessible documents'),
      search: AppBarSearch(
        controller: _search,
        hintText: 'Search documents',
        onActiveChanged: (active) => stdout.writeln('DART_A11Y active=$active'),
        results: const _SearchResults(),
      ),
    ),
    body: const Center(child: Text('Document workspace')),
  );
}

class _SearchResults extends StatefulWidget {
  const _SearchResults();

  @override
  State<_SearchResults> createState() => _SearchResultsState();
}

class _SearchResultsState extends State<_SearchResults> {
  bool _loading = false;
  bool _replaced = false;
  int _clicks = 0;

  @override
  void initState() {
    super.initState();
    stdout.writeln('DART_A11Y results-init');
  }

  void _replace() {
    setState(() {
      _clicks++;
      _loading = true;
    });
    stdout.writeln('DART_A11Y obsolete-activated=$_clicks');

    // Application-owned asynchronous completion removes the loading label and
    // obsolete keyed row together, retaining the other row and results State.
    Future<void>.delayed(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _replaced = true;
      });
      stdout.writeln('DART_A11Y async-published clicks=$_clicks');
    });
  }

  @override
  void dispose() {
    stdout.writeln('DART_A11Y results-dispose');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Column(
      children: [
        if (_loading) const Text('Refreshing documents'),
        Expanded(
          child: ListView(
            children: [
              if (!_replaced)
                TextButton(
                  key: const ValueKey('obsolete'),
                  onPressed: _replace,
                  child: const Text('Annual report result'),
                ),
              const TextButton(
                key: ValueKey('disabled'),
                onPressed: null,
                child: Text('Unavailable report result'),
              ),
              TextButton(
                key: const ValueKey('retained'),
                onPressed: () => stdout.writeln('DART_A11Y retained-activated'),
                child: const Text('Retained report result'),
              ),
              if (_replaced)
                TextButton(
                  key: const ValueKey('fresh'),
                  onPressed: () => stdout.writeln('DART_A11Y fresh-activated'),
                  child: const Text('New report result'),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
