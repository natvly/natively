// ignore_for_file: avoid_print

import 'package:natively/natively.dart';

/// Retained search-results reopening acceptance (ADR-0044).
///
/// `--dart-define=REOPEN_PLACEMENT=direct` selects the UIKit inline field
/// (appBar + field, direct presentation); the default is managed navigation-item
/// search (automatic + field). `--dart-define=REOPEN_FROM_CLOSE=true` reopens
/// once from `onActiveChanged(false)`; `--dart-define=REOPEN_RETAIN=false`
/// exercises default disposal.
///
/// The results list does not depend on the query, so content and constraints
/// stay equivalent when UIKit clears the query on close: any offset change on
/// reopening is an unwanted reset rather than legitimate clamping.
void main() => runApp(const NativeApp(home: _ReopenPage()));

const _direct =
    String.fromEnvironment('REOPEN_PLACEMENT', defaultValue: 'managed') ==
    'direct';
const _reopenFromClose = bool.fromEnvironment('REOPEN_FROM_CLOSE');
const _retain = bool.fromEnvironment('REOPEN_RETAIN', defaultValue: true);

class _ReopenPage extends StatefulWidget {
  const _ReopenPage();

  @override
  State<_ReopenPage> createState() => _ReopenPageState();
}

class _ReopenPageState extends State<_ReopenPage> {
  final _search = AppBarSearchController();
  var _reopened = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _activeChanged(bool active) {
    print(
      'REOPEN active=$active text="${_search.text}" '
      'offset=${_ResultsState.current?.offset}',
    );
    if (!active && _reopenFromClose && !_reopened) {
      _reopened = true;
      print('REOPEN open-from-close');
      _search.open();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    appBar: AppBar(
      title: _direct ? null : const Text('Documents'),
      search: AppBarSearch(
        controller: _search,
        hintText: 'Search documents',
        retainResultsOnClose: _retain,
        placement: _direct
            ? AppBarSearchPlacement.appBar
            : AppBarSearchPlacement.automatic,
        entry: AppBarSearchEntry.field,
        onChanged: (value) => print('REOPEN changed="$value"'),
        onActiveChanged: _activeChanged,
        resultsBuilder: (context, query) => _Results(query: query),
      ),
    ),
    body: const Center(child: Text('Body')),
  );
}

class _Results extends StatefulWidget {
  const _Results({required this.query});

  final String query;

  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  static _ResultsState? current;
  static var _serial = 0;

  final _scroll = ScrollController();
  late final int _identity = ++_serial;

  double? get offset => _scroll.hasClients ? _scroll.offset : null;

  @override
  void initState() {
    super.initState();
    current = this;
    print('REOPEN results-init=$_identity');
  }

  @override
  void didUpdateWidget(_Results oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query) {
      print('REOPEN results-query="${widget.query}" identity=$_identity');
    }
  }

  @override
  void dispose() {
    print('REOPEN results-dispose=$_identity');
    if (identical(current, this)) current = null;
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: _scroll,
    itemCount: 80,
    itemBuilder: (context, index) => SizedBox(
      height: 64,
      child: Center(child: Text('Document $index')),
    ),
  );
}
