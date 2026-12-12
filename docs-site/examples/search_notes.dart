import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: SearchNotesPage()));
}

class SearchNotesPage extends StatefulWidget {
  const SearchNotesPage({super.key});

  @override
  State<SearchNotesPage> createState() => _SearchNotesPageState();
}

class _SearchNotesPageState extends State<SearchNotesPage> {
  final _search = AppBarSearchController();
  String _status = 'Search for a note.';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _select(String title) {
    setState(() => _status = 'Selected $title.');
    if (_search.isAttached) _search.close();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
        search: AppBarSearch(
          controller: _search,
          hintText: 'Search titles',
          resultsBuilder: (context, query) {
            return NoteSearchResults(query: query, onSelected: _select);
          },
        ),
      ),

      body: Center(child: Text(_status)),
    );
  }
}

class NoteSearchResults extends StatelessWidget {
  const NoteSearchResults({
    super.key,
    required this.query,
    required this.onSelected,
  });

  final String query;
  final void Function(String) onSelected;

  static const _titles = ['Garden plans', 'Reading list', 'Train times'];

  @override
  Widget build(BuildContext context) {
    final term = query.trim().toLowerCase();
    final matches = _titles.where(
      (title) => title.toLowerCase().contains(term),
    );
    if (matches.isEmpty) {
      return const Center(child: Text('No matching titles.'));
    }

    return ListView(
      padding: const EdgeInsets.all(16),

      children: [
        for (final title in matches)
          TextButton(onPressed: () => onSelected(title), child: Text(title)),
      ],
    );
  }
}
