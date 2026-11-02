import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show ScrollViewKeyboardDismissBehavior;

void main() => runApp(const NativeApp(home: _SearchPage()));

const _documents = <(String, String)>[
  ('Annual report', 'Finance · Updated today'),
  ('Product roadmap', 'Planning · Updated yesterday'),
  ('Travel itinerary', 'Personal · Updated Monday'),
  ('Team handbook', 'People · Updated last week'),
  ('Research notes', 'Research · Updated last week'),
  ('Meeting summary', 'Planning · Updated last month'),
];

class _SearchPage extends StatefulWidget {
  const _SearchPage();

  @override
  State<_SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<_SearchPage> {
  final _search = AppBarSearchController();
  bool _static = false;
  bool _styled = false;
  bool _rtl = false;
  int _actions = 0;
  int _submissions = 0;
  String _submittedQuery = '';
  String _status = 'Your workspace';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bar = AppBar(
      title: const Text('Documents'),
      subtitle: const Text('Personal workspace'),
      titleSize: AppBarTitleSize.large,
      leading: IconButton(
        icon: const Icon.adaptive(
          sfSymbol: SFSymbols.house,
          material: Icons.home,
        ),
        onPressed: () => setState(() => _status = 'Home selected'),
        tooltip: 'Home',
      ),
      actions: [
        TextButton(
          onPressed: () => setState(() => _actions++),
          child: const Text('New'),
        ),
      ],
      search: AppBarSearch(
        controller: _search,
        hintText: 'Search documents',
        queryTextStyle: _styled
            ? const TextStyle(
                color: Color(0xFF8042B5),
                fontWeight: FontWeight.w700,
              )
            : null,
        results: _DocumentResults(
          controller: _search,
          submissions: _submissions,
          submittedQuery: _submittedQuery,
          onSelected: (title) {
            setState(() => _status = 'Opened $title');
            _search.close();
          },
        ),
        onSubmitted: (query) => setState(() {
          _submissions++;
          _submittedQuery = query;
          _status = 'Submitted $query';
        }),
      ),
    );
    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: _static ? Padding(padding: EdgeInsets.zero, child: bar) : bar,
        body: ListView(
          padding: const .all(20),
          children: [
            Text('$_status · New: $_actions'),
            Row(
              children: [
                TextButton(
                  onPressed: _search.open,
                  child: const Text('Search'),
                ),
                TextButton(
                  onPressed: () => setState(() => _static = !_static),
                  child: const Text('Static'),
                ),
                TextButton(
                  onPressed: () => setState(() => _styled = !_styled),
                  child: const Text('Style'),
                ),
                TextButton(
                  onPressed: () => setState(() => _rtl = !_rtl),
                  child: const Text('RTL'),
                ),
              ],
            ),
            for (final document in _documents)
              _DocumentSummary(document: document),
          ],
        ),
      ),
    );
  }
}

class _DocumentSummary extends StatelessWidget {
  const _DocumentSummary({required this.document});
  final (String, String) document;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(document.$1, style: const TextStyle(fontSize: 20)),
        Text(document.$2),
      ],
    ),
  );
}

class _DocumentResults extends StatefulWidget {
  const _DocumentResults({
    required this.controller,
    required this.onSelected,
    required this.submissions,
    required this.submittedQuery,
  });
  final AppBarSearchController controller;
  final void Function(String) onSelected;
  final int submissions;
  final String submittedQuery;

  @override
  State<_DocumentResults> createState() => _DocumentResultsState();
}

class _DocumentResultsState extends State<_DocumentResults> {
  Future<List<(String, String)>>? _pending;
  List<(String, String)> _matches = const [];
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
    _load();
  }

  @override
  void didUpdateWidget(covariant _DocumentResults oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
      _load();
    }
  }

  void _changed() {
    if (_query != widget.controller.text.toLowerCase()) setState(_load);
  }

  void _load() {
    _query = widget.controller.text.toLowerCase();
    _loading = true;
    final query = _query;
    // Application-owned asynchronous results, independent of native editing.
    // A superseded request cannot overwrite a newer query's result subtree.
    final request = Future<List<(String, String)>>(
      () => _documents
          .where((row) => row.$1.toLowerCase().contains(query))
          .toList(),
    );
    _pending = request;
    request.then((matches) {
      if (!mounted || !identical(_pending, request)) return;
      setState(() {
        _matches = matches;
        _loading = false;
      });
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _query.isEmpty ? 'Recent documents' : 'Search results',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
          ),
          Text('Submission ${widget.submissions}: ${widget.submittedQuery}'),
          if (_loading) const Text('Searching documents…'),
          if (!_loading && _matches.isEmpty) const Text('No documents found'),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                for (final document in _matches)
                  _DocumentResultRow(
                    document: document,
                    onSelected: widget.onSelected,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DocumentResultRow extends StatelessWidget {
  const _DocumentResultRow({required this.document, required this.onSelected});

  final (String, String) document;
  final void Function(String) onSelected;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton(
          onPressed: () => onSelected(document.$1),
          child: Text(document.$1, style: const TextStyle(fontSize: 20)),
        ),
        Text(document.$2),
      ],
    ),
  );
}
