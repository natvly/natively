// ignore_for_file: avoid_print

import 'dart:async';

import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _QueryPage()));

/// Executable version of ADR-0044's asynchronous results example. The observer
/// records application lifecycle only; it does not participate in publication.
class ResultsAudit {
  int mounts = 0;
  int disposals = 0;
  int builds = 0;
  int activations = 0;
  final queries = <String>[];

  void record(String event) => print('QUERY_RESULTS $event');
}

class AsyncDocumentResults extends StatefulWidget {
  const AsyncDocumentResults({
    required this.query,
    required this.load,
    required this.audit,
    super.key,
  });

  final String query;
  final Future<List<String>> Function(String query) load;
  final ResultsAudit audit;

  @override
  State<AsyncDocumentResults> createState() => _AsyncDocumentResultsState();
}

class _AsyncDocumentResultsState extends State<AsyncDocumentResults> {
  Future<List<String>>? _request;
  List<String> _items = const [];
  Object? _error;
  bool _loading = true;
  late final int _lifetime;

  @override
  void initState() {
    super.initState();
    _lifetime = ++widget.audit.mounts;
    widget.audit.record('mount=$_lifetime');
    _startRequest();
  }

  @override
  void didUpdateWidget(AsyncDocumentResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.query != widget.query || oldWidget.load != widget.load) {
      _startRequest();
    }
  }

  void _startRequest() {
    final query = widget.query;
    final request = Future<List<String>>.sync(() => widget.load(query));
    _request = request;
    _loading = true;
    _error = null;
    widget.audit.queries.add(query);
    widget.audit.record('request lifetime=$_lifetime query=$query');

    request.then<void>(
      (items) {
        if (!mounted ||
            !identical(_request, request) ||
            widget.query != query) {
          widget.audit.record(
            'ignored success lifetime=$_lifetime query=$query',
          );
          return;
        }
        setState(() {
          _items = items;
          _loading = false;
        });
        widget.audit.record(
          'loaded lifetime=$_lifetime query=$query rows=$items',
        );
      },
      onError: (Object error, StackTrace stack) {
        if (!mounted ||
            !identical(_request, request) ||
            widget.query != query) {
          widget.audit.record('ignored error lifetime=$_lifetime query=$query');
          return;
        }
        setState(() {
          _error = error;
          _loading = false;
        });
        widget.audit.record('error lifetime=$_lifetime query=$query');
      },
    );
  }

  @override
  void dispose() {
    _request = null;
    widget.audit.disposals++;
    widget.audit.record('dispose=$_lifetime total=${widget.audit.disposals}');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    widget.audit.builds++;
    return SafeArea(
      child: _loading
          ? const Text('Loading documents')
          : _error != null
          ? const Text('Unable to load documents')
          : _items.isEmpty
          ? const Text('No documents')
          : ListView.builder(
              itemCount: _items.length,
              itemBuilder: (context, index) =>
                  _SearchResultRow(title: _items[index], audit: widget.audit),
            ),
    );
  }
}

class _SearchResultRow extends StatelessWidget {
  const _SearchResultRow({required this.title, required this.audit});

  final String title;
  final ResultsAudit audit;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () {
      audit.activations++;
      audit.record('tap=$title count=${audit.activations}');
    },
    child: Text(title),
  );
}

class _QueryPage extends StatefulWidget {
  const _QueryPage();

  @override
  State<_QueryPage> createState() => _QueryPageState();
}

class _QueryPageState extends State<_QueryPage> {
  AppBarSearchController _controller = AppBarSearchController(text: 'Report');
  final _retired = <AppBarSearchController>[];
  final _audit = ResultsAudit();
  bool _retain = true;
  bool _searchPresent = true;
  final _pending = <String, Completer<List<String>>>{};

  // Deterministic service latency is fixture input, never framework scheduling.
  Future<List<String>> _load(String query) async {
    if (query == 'pending' || query == 'pending error') {
      return (_pending[query] = Completer<List<String>>()).future;
    }
    await Future<void>.delayed(
      Duration(milliseconds: query == 'slow' ? 1600 : 300),
    );
    if (query == 'error' || query == 'slow error') {
      throw StateError('Fixture failure');
    }
    if (query == 'empty') return const [];
    return ['$query document 1', '$query document 2'];
  }

  void _replaceController() {
    final old = _controller;
    setState(() {
      _controller = AppBarSearchController(text: 'Replacement');
      _retired.add(old);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    for (final controller in _retired) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    resizeToAvoidBottomInset: false,
    appBar: AppBar(
      title: const Text('Query results'),
      actions: [
        IconButton(
          onPressed: () => _controller.text = 'Team',
          tooltip: 'Team query',
          icon: const Icon.adaptive(
            sfSymbol: SFSymbols.person,
            material: Icons.person,
          ),
        ),
        IconButton(
          onPressed: _controller.close,
          tooltip: 'Close search',
          icon: const Icon.adaptive(
            sfSymbol: SFSymbols.xmark,
            material: Icons.close,
          ),
        ),
      ],
      search: _searchPresent
          ? AppBarSearch(
              controller: _controller,
              retainResultsOnClose: _retain,
              hintText: 'Search documents',
              onChanged: (query) => _audit.record('changed=$query'),
              onSubmitted: (query) => _audit.record('submit=$query'),
              onActiveChanged: (active) {
                _audit.record('active=$active');
              },
              resultsBuilder: (context, query) => AsyncDocumentResults(
                key: const ValueKey('documents'),
                query: query,
                load: _load,
                audit: _audit,
              ),
            )
          : null,
    ),
    body: Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            'Mounts ${_audit.mounts} disposals ${_audit.disposals} retain $_retain',
          ),
          TextButton(
            onPressed: _controller.open,
            child: const Text('Open search'),
          ),
          TextButton(
            onPressed: () => setState(() {}),
            child: const Text('Inspect counts'),
          ),
          TextButton(
            onPressed: () => setState(() => _retain = !_retain),
            child: const Text('Toggle retention'),
          ),
          TextButton(
            onPressed: () => _controller.text = 'Team',
            child: const Text('Hidden Team query'),
          ),
          TextButton(
            onPressed: () => _controller.text = 'error',
            child: const Text('Error query'),
          ),
          TextButton(
            onPressed: () => _controller.text = 'empty',
            child: const Text('Empty query'),
          ),
          TextButton(
            onPressed: () => _controller.text = 'pending',
            child: const Text('Pending query'),
          ),
          TextButton(
            onPressed: () => _controller.text = 'pending error',
            child: const Text('Pending error query'),
          ),
          TextButton(
            onPressed: () {
              for (final entry in _pending.entries) {
                if (entry.value.isCompleted) continue;
                if (entry.key == 'pending error') {
                  entry.value.completeError(StateError('Fixture failure'));
                } else {
                  entry.value.complete(['pending document 1']);
                }
              }
            },
            child: const Text('Complete requests'),
          ),
          TextButton(
            onPressed: _replaceController,
            child: const Text('Replace controller'),
          ),
          TextButton(
            onPressed: () => setState(() => _searchPresent = !_searchPresent),
            child: const Text('Toggle owner'),
          ),
        ],
      ),
    ),
  );
}
