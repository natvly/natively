// ignore_for_file: avoid_print
import 'dart:async';
import 'package:natively/natively.dart';

void main() => runApp(const _PlacementApp());

class _PlacementApp extends StatefulWidget {
  const _PlacementApp();

  @override
  State<_PlacementApp> createState() => _PlacementAppState();
}

class _PlacementAppState extends State<_PlacementApp> {
  bool _dark = false;

  void _theme() => setState(() => _dark = !_dark);

  @override
  Widget build(BuildContext context) => NativeApp(
    themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
    home: _PlacementPage(changeTheme: _theme),
  );
}

class _PlacementPage extends StatefulWidget {
  const _PlacementPage({required this.changeTheme});

  final void Function() changeTheme;

  @override
  State<_PlacementPage> createState() => _PlacementPageState();
}

class _PlacementPageState extends State<_PlacementPage> {
  final _controller = AppBarSearchController();
  AppBarSearchPlacement _placement = AppBarSearchPlacement.appBar;
  AppBarTitleSize _size = AppBarTitleSize.standard;
  bool _styled = false;
  bool _retain = false;
  bool _static = false;
  int _submission = 0;
  int _activation = 0;
  int _leading = 0;
  int _action = 0;
  int _mount = 0;
  int _dispose = 0;

  void _flip() => setState(() {
    _placement = _placement == AppBarSearchPlacement.appBar
        ? AppBarSearchPlacement.automatic
        : AppBarSearchPlacement.appBar;
    print('PLACEMENT change=$_placement');
  });

  void _style() => setState(() => _styled = !_styled);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bar = AppBar(
      key: const ValueKey('retained-bar'),
      title: const Text('Documents'),
      subtitle: const Text('Workspace'),
      titleSize: _size,
      leading: TextButton(
        onPressed: () => setState(() => _leading++),
        child: const Text('Menu'),
      ),
      actions: [
        IconButton(
          onPressed: () => setState(() => _action++),
          icon: const Icon.adaptive(
            sfSymbol: SFSymbols.plus,
            material: Icons.add,
          ),
        ),
        const TextButton(onPressed: null, child: Text('Unavailable action')),
      ],
      search: AppBarSearch(
        controller: _controller,
        placement: _placement,
        hintText: 'Search documents',
        queryTextStyle: _styled
            ? const TextStyle(color: Color(0xFFB91C1C), fontSize: 20)
            : null,
        retainResultsOnClose: _retain,
        onSubmitted: (query) => setState(() {
          _submission++;
          print('PLACEMENT submit=$_submission query=$query');
        }),
        onActiveChanged: (active) => print(
          'PLACEMENT active=$active mounts=$_mount disposals=$_dispose',
        ),
        resultsBuilder: (context, query) => _PlacementResults(
          query: query,
          flip: _flip,
          style: _style,
          close: _controller.close,
          changeTheme: widget.changeTheme,
          activate: () => setState(() {
            _activation++;
            print('PLACEMENT activation=$_activation');
          }),
          mounted: () {
            _mount++;
            print('PLACEMENT mount=$_mount');
          },
          disposed: () {
            _dispose++;
            print('PLACEMENT dispose=$_dispose');
          },
        ),
      ),
    );
    final body = SafeArea(
      child: ListView(
        children: [
          TextButton(
            onPressed: _controller.open,
            child: const Text('Open search'),
          ),
          TextButton(
            onPressed: widget.changeTheme,
            child: const Text('Change theme'),
          ),
          TextButton(onPressed: _flip, child: const Text('Change placement')),
          TextButton(onPressed: _style, child: const Text('Change style')),
          TextButton(
            onPressed: () => setState(() => _retain = !_retain),
            child: Text('Retention $_retain'),
          ),
          TextButton(
            onPressed: () => setState(
              () => _size = AppBarTitleSize.values[(_size.index + 1) % 3],
            ),
            child: const Text('Change size'),
          ),
          TextButton(
            onPressed: () => setState(() => _static = !_static),
            child: const Text('Change static'),
          ),
          TextButton(
            onPressed: () => setState(() {}),
            child: const Text('Inspect counts'),
          ),
          Text(
            'Placement ${_placement.name} size ${_size.name} static $_static',
          ),
          Text(
            'Submission $_submission activation $_activation leading $_leading action $_action',
          ),
          Text('Mounts $_mount disposals $_dispose'),
          for (var i = 0; i < 30; i++) Text('Document folder $i'),
        ],
      ),
    );
    return Scaffold(
      resizeToAvoidBottomInset: false,
      // Wrapping the bar selects Scaffold's existing static slot while keeping
      // Scaffold responsible for the once-only system inset.
      appBar: _static ? Padding(padding: EdgeInsets.zero, child: bar) : bar,
      body: body,
    );
  }
}

class _PlacementResults extends StatefulWidget {
  const _PlacementResults({
    required this.query,
    required this.flip,
    required this.style,
    required this.close,
    required this.changeTheme,
    required this.activate,
    required this.mounted,
    required this.disposed,
  });

  final String query;
  final void Function() flip;
  final void Function() style;
  final void Function() close;
  final void Function() changeTheme;
  final void Function() activate;
  final void Function() mounted;
  final void Function() disposed;

  @override
  State<_PlacementResults> createState() => _PlacementResultsState();
}

class _PlacementResultsState extends State<_PlacementResults> {
  Object? _request;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.mounted();
    _load();
  }

  @override
  void didUpdateWidget(_PlacementResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) _load();
  }

  void _load() {
    final request = Object();
    _request = request;
    _loading = true;
    // Fixture service latency; unrelated to framework publication scheduling.
    Future<void>.delayed(const Duration(milliseconds: 250)).then((_) {
      if (!mounted || !identical(request, _request)) return;
      setState(() => _loading = false);
      print('PLACEMENT loaded query=${widget.query}');
    });
  }

  @override
  void dispose() {
    _request = null;
    widget.disposed();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: ListView(
      children: [
        TextButton(
          onPressed: widget.flip,
          child: const Text('Change active placement'),
        ),
        TextButton(
          onPressed: widget.style,
          child: const Text('Change active style'),
        ),
        TextButton(onPressed: widget.close, child: const Text('Close search')),
        TextButton(
          onPressed: widget.changeTheme,
          child: const Text('Change active theme'),
        ),
        if (_loading)
          const Text('Loading documents')
        else if (widget.query == 'error')
          const Text('Unable to load documents')
        else if (widget.query == 'empty')
          const Text('No documents')
        else ...[
          TextButton(
            onPressed: widget.activate,
            child: Text(
              '${widget.query.isEmpty ? 'Annual' : widget.query} report result',
            ),
          ),
          const TextButton(
            onPressed: null,
            child: Text('Unavailable report result'),
          ),
          for (var i = 0; i < 15; i++) Text('Document $i'),
        ],
      ],
    ),
  );
}
