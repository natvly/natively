import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: WorkspacePage()));
}

class WorkspacePage extends StatefulWidget {
  const WorkspacePage({super.key});

  @override
  State<WorkspacePage> createState() => _WorkspacePageState();
}

class _WorkspacePageState extends State<WorkspacePage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_index == 0 ? 'Notes' : 'Home')),

      body: IndexedStack(
        index: _index,

        children: const [
          NotesTab(),

          Center(child: Text('Workspace home')),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() => _index = index),

        destinations: const [
          NavigationDestination(
            label: 'Notes',

            icon: Icon.adaptive(
              material: Icons.list,
              sfSymbol: SFSymbols.listBullet,
            ),
          ),

          NavigationDestination(
            label: 'Home',

            icon: Icon.adaptive(
              material: Icons.home,
              sfSymbol: SFSymbols.house,
            ),
          ),
        ],
      ),
    );
  }
}

class NotesTab extends StatefulWidget {
  const NotesTab({super.key});

  @override
  State<NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<NotesTab> {
  int _drafts = 0;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,

        children: [
          Text('Drafts: $_drafts'),

          TextButton(
            onPressed: () => setState(() => _drafts++),

            child: const Text('Add draft'),
          ),
        ],
      ),
    );
  }
}
