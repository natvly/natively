import 'dart:async';

import 'package:natively/natively.dart';

/// Observes fixture lifecycle and callbacks without coordinating publication.
class ResultsAudit {
  int mounts = 0;
  int disposals = 0;
  int builds = 0;
  int activations = 0;
  final queries = <String>[];
}

/// Exercises framework query composition, retained State and async completion.
///
/// This package regression fixture is independent of executable-example
/// acceptance. It does not establish that Counter still behaves equivalently.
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

  @override
  void initState() {
    super.initState();
    widget.audit.mounts++;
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

    request.then<void>(
      (items) {
        if (!mounted ||
            !identical(_request, request) ||
            widget.query != query) {
          return;
        }
        setState(() {
          _items = items;
          _loading = false;
        });
      },
      onError: (Object error, StackTrace stack) {
        if (!mounted ||
            !identical(_request, request) ||
            widget.query != query) {
          return;
        }
        setState(() {
          _error = error;
          _loading = false;
        });
      },
    );
  }

  @override
  void dispose() {
    _request = null;
    widget.audit.disposals++;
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
  Widget build(BuildContext context) =>
      TextButton(onPressed: () => audit.activations++, child: Text(title));
}
