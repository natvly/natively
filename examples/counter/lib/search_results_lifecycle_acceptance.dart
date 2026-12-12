import 'dart:io';

import 'package:natively/natively.dart';

int _mounts = 0;
int _disposals = 0;
int _listeners = 0;
int _activations = 0;

void main() => runApp(const NativeApp(home: _SearchPage()));

class _SearchPage extends StatefulWidget {
  const _SearchPage();

  @override
  State<_SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<_SearchPage> {
  var _controller = AppBarSearchController();
  final _retiredControllers = <AppBarSearchController>[];
  bool _dark = false;
  bool _reopenAfterClose = false;

  void _activityChanged(bool active) {
    stdout.writeln('RESULTS_LIFETIME active=$active');
    if (!active && _reopenAfterClose) {
      _reopenAfterClose = false;
      _controller.open();
    }
  }

  void _replaceController() {
    final previous = _controller;
    setState(() {
      _controller = AppBarSearchController(text: previous.text);
      _retiredControllers.add(previous);
    });
    stdout.writeln('RESULTS_LIFETIME controller replaced');
  }

  void _closeAndReopen() {
    _reopenAfterClose = true;
    _controller.close();
  }

  void _changeTheme() {
    setState(() => _dark = !_dark);
    stdout.writeln('RESULTS_LIFETIME theme=$_dark');
  }

  void _reverseOpening() {
    _controller.open();
    // Acceptance input only: interrupt native opening, never a retry.
    Future<void>.delayed(const Duration(milliseconds: 80), () {
      if (mounted) _controller.close();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    for (final controller in _retiredControllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(brightness: _dark ? Brightness.dark : Brightness.light),
    child: Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Results lifetime'),
        search: AppBarSearch(
          controller: _controller,
          hintText: 'Search documents',
          onActiveChanged: _activityChanged,
          onSubmitted: (query) => stdout.writeln('RESULTS_LIFETIME submit=$query'),
          results: _Results(
            key: const ValueKey('unchanged-results-key'),
            controller: _controller,
            changeTheme: _changeTheme,
            closeAndReopen: _closeAndReopen,
            replaceController: _replaceController,
          ),
        ),
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Mounted $_mounts disposed $_disposals listeners $_listeners'),
            TextButton(
              onPressed: _controller.open,
              child: const Text('Open search'),
            ),
            TextButton(
              onPressed: _reverseOpening,
              child: const Text('Reverse opening'),
            ),
            TextButton(
              onPressed: () => setState(() {}),
              child: const Text('Inspect lifetimes'),
            ),
            TextButton(
              onPressed: _changeTheme,
              child: const Text('Hidden theme'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Results extends StatefulWidget {
  const _Results({
    super.key,
    required this.controller,
    required this.changeTheme,
    required this.closeAndReopen,
    required this.replaceController,
  });

  final AppBarSearchController controller;
  final void Function() changeTheme;
  final void Function() closeAndReopen;
  final void Function() replaceController;

  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  late final int _identity;
  int _request = 0;
  String? _loaded;

  void _queryChanged() {
    final request = ++_request;
    final query = widget.controller.text;
    setState(() => _loaded = null);
    Future<void>.delayed(const Duration(milliseconds: 150), () {
      if (!mounted || request != _request) return;
      setState(() => _loaded = query);
      stdout.writeln('RESULTS_LIFETIME loaded=$_identity query=$query');
    });
  }

  @override
  void initState() {
    super.initState();
    _identity = ++_mounts;
    _listeners++;
    widget.controller.addListener(_queryChanged);
    _queryChanged();
    stdout.writeln('RESULTS_LIFETIME mount=$_identity listeners=$_listeners');
  }

  @override
  void didUpdateWidget(covariant _Results oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_queryChanged);
      widget.controller.addListener(_queryChanged);
      _queryChanged();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_queryChanged);
    _listeners--;
    _disposals++;
    stdout.writeln(
      'RESULTS_LIFETIME dispose=$_identity total=$_disposals listeners=$_listeners',
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      children: [
        Text('Results generation $_identity'),
        if (_loaded == null) const Text('Loading documents'),
        if (_loaded != null)
          TextButton(
            onPressed: () => setState(() => _activations++),
            child: Text('Report $_loaded clicks $_activations'),
          ),
        const TextButton(onPressed: null, child: Text('Unavailable document')),
        TextButton(
          onPressed: widget.changeTheme,
          child: const Text('Active theme'),
        ),
        TextButton(
          onPressed: widget.controller.close,
          child: const Text('Close search'),
        ),
        TextButton(
          onPressed: widget.closeAndReopen,
          child: const Text('Close and reopen'),
        ),
        TextButton(
          onPressed: widget.replaceController,
          child: const Text('Replace controller'),
        ),
      ],
    ),
  );
}
