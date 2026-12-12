// ignore_for_file: avoid_print
import 'dart:async';
import 'package:natively/natively.dart';

const _referenceToolbar = bool.fromEnvironment('ENTRY_REFERENCE');

final _router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(path: '/', builder: (context, state) => const _EntryHome()),
    for (final entry in AppBarSearchEntry.values)
      for (final placement in AppBarSearchPlacement.values)
        NativeRoute(
          path: '/${entry.name}/${placement.name}',
          builder: (context, state) =>
              _PlacementPage(entry: entry, placement: placement),
        ),
    NativeRoute(
      path: '/sheet',
      presentation: .sheet(),
      builder: (context, state) => const _PlacementPage(
        entry: AppBarSearchEntry.none,
        placement: AppBarSearchPlacement.appBar,
      ),
    ),
  ],
);

void main() => runApp(NativeApp.router(router: _router));

class _EntryHome extends StatelessWidget {
  const _EntryHome();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: const AppBar(title: Text('Search entries')),
    body: SafeArea(
      child: ListView(
        children: [
          for (final entry in AppBarSearchEntry.values)
            for (final placement in AppBarSearchPlacement.values)
              TextButton(
                onPressed: () => Navigator.pushPath(
                  context,
                  '/${entry.name}/${placement.name}',
                ),
                child: Text('${entry.name} ${placement.name}'),
              ),
          TextButton(
            onPressed: () => Navigator.pushPath(context, '/sheet'),
            child: const Text('Direct sheet'),
          ),
        ],
      ),
    ),
  );
}

class _PlacementPage extends StatefulWidget {
  const _PlacementPage({required this.entry, required this.placement});

  final AppBarSearchEntry entry;
  final AppBarSearchPlacement placement;

  @override
  State<_PlacementPage> createState() => _PlacementPageState();
}

class _PlacementPageState extends State<_PlacementPage> {
  final _controller = AppBarSearchController();
  late AppBarSearchPlacement _placement;
  bool _dark = false;
  bool _rtl = false;

  @override
  void initState() {
    super.initState();
    _placement = widget.placement;
  }

  void _theme() => setState(() => _dark = !_dark);
  AppBarTitleSize _size = AppBarTitleSize.standard;
  bool _styled = false;
  bool _retain = false;
  bool _static = false;
  int _submission = 0;
  String _submittedQuery = '';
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
      title:
          widget.entry == AppBarSearchEntry.field &&
              _placement == AppBarSearchPlacement.appBar
          ? null
          : const Text('Documents'),
      subtitle:
          widget.entry == AppBarSearchEntry.field &&
              _placement == AppBarSearchPlacement.appBar
          ? null
          : const Text('Workspace'),
      titleSize: _size,
      leading: _referenceToolbar
          ? IconButton(
              tooltip: 'Home',
              onPressed: () => _leading++,
              icon: const Icon.adaptive(
                sfSymbol: SFSymbols.house,
                material: Icons.home,
              ),
            )
          : TextButton(
              onPressed: () {
                _leading++;
                _controller.open();
              },
              child: const Text('Open leading'),
            ),
      actions: _referenceToolbar
          ? [
              IconButton(
                tooltip: 'New',
                onPressed: () => _action++,
                icon: const Icon.adaptive(
                  sfSymbol: SFSymbols.plus,
                  material: Icons.add,
                ),
              ),
            ]
          : [
              IconButton(
                tooltip: 'Open action',
                onPressed: () {
                  _action++;
                  _controller.open();
                },
                icon: const Icon.adaptive(
                  sfSymbol: SFSymbols.plus,
                  material: Icons.add,
                ),
              ),
              const TextButton(
                onPressed: null,
                child: Text('Unavailable action'),
              ),
            ],
      search: AppBarSearch(
        controller: _controller,
        entry: widget.entry,
        placement: _placement,
        hintText: 'Search documents',
        queryTextStyle: _styled
            ? const TextStyle(color: Color(0xFFB91C1C), fontSize: 20)
            : null,
        retainResultsOnClose: _retain,
        onSubmitted: (query) => setState(() {
          _submission++;
          _submittedQuery = query;
          print('PLACEMENT submit=$_submission query=$query');
        }),
        onActiveChanged: (active) => print(
          'PLACEMENT active=$active mounts=$_mount disposals=$_dispose',
        ),
        resultsBuilder: (context, query) => _PlacementResults(
          query: query,
          submissions: _submission,
          submittedQuery: _submittedQuery,
          activations: _activation,
          flip: _flip,
          style: _style,
          close: _controller.close,
          changeTheme: _theme,
          activate: () => setState(() {
            _activation++;
            print('PLACEMENT activation=$_activation');
          }),
          mounted: () {
            _mount++;
            print('PLACEMENT mount=$_mount');
          },
          remove: () => Navigator.pop(context),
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
          TextButton(onPressed: _theme, child: const Text('Change theme')),
          TextButton(
            onPressed: () => setState(() => _rtl = !_rtl),
            child: const Text('Change direction'),
          ),
          TextButton(onPressed: _flip, child: const Text('Change placement')),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Return home'),
          ),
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
            'Entry ${widget.entry.name} placement ${_placement.name} size ${_size.name} static $_static',
          ),
          Text(
            'Submission $_submission activation $_activation leading $_leading action $_action',
          ),
          Text('Mounts $_mount disposals $_dispose'),
          Text('Dark $_dark RTL $_rtl'),
          for (var i = 0; i < 30; i++) Text('Document folder $i'),
        ],
      ),
    );
    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Theme(
        data: ThemeData(brightness: _dark ? Brightness.dark : Brightness.light),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          // Wrapping the bar selects Scaffold's existing static slot while keeping
          // Scaffold responsible for the once-only system inset.
          appBar: _static ? Padding(padding: EdgeInsets.zero, child: bar) : bar,
          body: body,
        ),
      ),
    );
  }
}

class _PlacementResults extends StatefulWidget {
  const _PlacementResults({
    required this.query,
    required this.submissions,
    required this.submittedQuery,
    required this.activations,
    required this.flip,
    required this.style,
    required this.close,
    required this.changeTheme,
    required this.activate,
    required this.mounted,
    required this.disposed,
    required this.remove,
  });

  final String query;
  final int submissions;
  final String submittedQuery;
  final int activations;
  final void Function() flip;
  final void Function() style;
  final void Function() close;
  final void Function() changeTheme;
  final void Function() activate;
  final void Function() mounted;
  final void Function() disposed;
  final void Function() remove;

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
        Text('Submitted ${widget.submissions} ${widget.submittedQuery}'),
        Text('Activated ${widget.activations}'),
        TextButton(onPressed: widget.close, child: const Text('Close search')),
        TextButton(onPressed: widget.remove, child: const Text('Remove page')),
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
