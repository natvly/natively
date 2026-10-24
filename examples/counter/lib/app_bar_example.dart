import 'package:natively/natively.dart';

// Run with: natively run -t lib/app_bar_example.dart
void main() => runApp(const _NotesApp());

class _NotesApp extends StatefulWidget {
  const _NotesApp();

  @override
  State<_NotesApp> createState() => _NotesAppState();
}

class _NotesAppState extends State<_NotesApp> {
  late final Router _router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute(
        path: '/',
        builder: (_, _) => const _NotesPage(),
        routes: [
          NativeRoute(
            path: 'note/:id',
            builder: (_, route) => _NotePage(
              note: _notes.firstWhere(
                (note) => note.id == route.pathParameters['id'],
              ),
            ),
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => NativeApp.router(router: _router);
}

class _NotesPage extends StatefulWidget {
  const _NotesPage();

  @override
  State<_NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends State<_NotesPage> {
  String _lastAction = 'Tap Add, Edit or Share to test the toolbar callbacks.';
  int _actionCount = 0;

  void _recordAction(String action) {
    setState(() {
      _actionCount += 1;
      _lastAction = '$action tapped — callback $_actionCount';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Notes'),
        ios: const IOSAppBarStyle(
          actionGroups: [
            IOSBarActionGroup([ValueKey('add')]),
            IOSBarActionGroup([ValueKey('edit'), ValueKey('share')]),
          ],
        ),
        actions: [
          IconButton(
            key: const ValueKey('add'),
            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
            ),
            ios: const IOSBarItemStyle.standalone(),
            tooltip: 'Add',
            onPressed: () => _recordAction('Add'),
          ),
          IconButton(
            key: const ValueKey('edit'),
            icon: const Icon.adaptive(
              material: Icons.edit,
              sfSymbol: SFSymbols.pencil,
            ),
            tooltip: 'Edit',
            onPressed: () => _recordAction('Edit'),
          ),
          IconButton(
            key: const ValueKey('share'),
            icon: const Icon.adaptive(
              material: Icons.share,
              sfSymbol: SFSymbols.squareAndArrowUp,
            ),
            tooltip: 'Share',
            onPressed: () => _recordAction('Share'),
          ),
        ],
      ),
      body: ListView(
        children: [
          _NotebookHeading(lastAction: _lastAction),

          for (final note in _notes)
            _NoteRow(key: ValueKey(note.id), note: note),
        ],
      ),
    );
  }
}

class _NotebookHeading extends StatelessWidget {
  const _NotebookHeading({required this.lastAction});

  final String lastAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Your notebook',
          style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text('Ideas, plans and things worth keeping.'),
        const SizedBox(height: 8),
        Text(lastAction),
        const SizedBox(height: 24),
      ],
    ),
  );
}

class _NoteRow extends StatelessWidget {
  const _NoteRow({super.key, required this.note});

  final _Note note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          note.title,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Text(note.summary, style: const TextStyle(fontSize: 15)),
        TextButton(
          onPressed: () => Navigator.of(context).pushPath('/note/${note.id}'),
          child: const Text('Read note'),
        ),
        const SizedBox(height: 20),
      ],
    ),
  );
}

class _NotePage extends StatelessWidget {
  const _NotePage({required this.note});

  final _Note note;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(note.title)),

    body: ListView(
      padding: const EdgeInsets.symmetric(horizontal: 18),

      children: [
        Text(
          note.title,
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
        ),

        const SizedBox(height: 12),

        Text(note.summary, style: const TextStyle(fontSize: 17)),

        const SizedBox(height: 24),

        Text(note.body, style: const TextStyle(fontSize: 17)),

        const SizedBox(height: 16),

        Align(
          alignment: .centerLeft,
          child: TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done reading'),
          ),
        ),
      ],
    ),
  );
}

class _Note {
  const _Note(
    this.id,
    this.title,
    this.summary,
    this.body, {
    this.saved = false,
  });

  final String id;
  final String title;
  final String summary;
  final String body;
  final bool saved;
}

const _notes = [
  _Note(
    'weekend',
    'A slower weekend',
    'Make room for a long walk and an unhurried breakfast.',
    'Visit the market early, choose something seasonal and cook lunch at home. '
        'Leave the afternoon free for a walk with a friend.',
    saved: true,
  ),
  _Note(
    'packing',
    'Packing checklist',
    'The small essentials for a few days away.',
    'Travel documents\nPhone charger\nWater bottle\nComfortable shoes\n'
        'A light jacket\nSomething to read',
    saved: true,
  ),
  _Note(
    'reading',
    'Next on the reading list',
    'A novel, a collection of essays and a recommendation from a friend.',
    'Start with the book already on the bedside table. '
        'Keep a favourite passage here when it is finished.',
  ),
  _Note(
    'kitchen',
    'From the kitchen',
    'Roasted tomatoes, fresh herbs and good bread.',
    'Roast the tomatoes slowly with olive oil. Add herbs at the end '
        'and serve while the bread is still warm.',
    saved: true,
  ),
  _Note(
    'garden',
    'A little more green',
    'Find a sunny spot for herbs near the kitchen window.',
    'Start with basil and mint in separate pots. '
        'Check the soil before watering and rotate the pots each week.',
  ),
  _Note(
    'walk',
    'The long way home',
    'Take the quieter street past the park.',
    'There is a small bookshop on the corner. Stop in when there is time '
        'and ask about the shelf of local authors.',
  ),
  _Note(
    'friends',
    'Dinner with friends',
    'Keep the menu simple and leave time to catch up.',
    'One shared main dish, a generous salad and fruit for dessert. '
        'Ask everyone to bring a song for the evening playlist.',
    saved: true,
  ),
  _Note(
    'ideas',
    'Things to try',
    'Make something with your hands this month.',
    'Look for a local pottery workshop or a beginner drawing class. '
        'The aim is to enjoy learning, not to make something perfect.',
  ),
];
