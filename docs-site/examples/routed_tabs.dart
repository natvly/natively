import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: RoutedTabsPage()));
}

class RoutedTabsPage extends StatelessWidget {
  const RoutedTabsPage({super.key});

  static final _ios = IOSNavigationBarOptions(
    mode: IOSTabPresentation.tabSidebar,
    sidebarGroup: const IOSNavigationSidebarGroup(
      destinationIndex: 0,
      sections: [
        IOSNavigationSidebarSection(
          location: '/notes',
          label: 'Overview',
          symbol: SFSymbols.listBullet,
        ),

        IOSNavigationSidebarSection(
          location: '/notes/saved',
          label: 'Saved',
          symbol: SFSymbols.bookmark,
          allowsHiding: true,
        ),
      ],
    ),
    customization: IOSNavigationBarCustomization(
      id: 'com.example.natively.notes.main-tabs',
      reorderGroup: true,
      destinations: const [
        IOSTabCustomization(
          id: 'notes',
          placement: IOSTabCustomizationPlacement.fixed,
        ),

        IOSTabCustomization(
          id: 'home',
          placement: IOSTabCustomizationPlacement.optional,
          allowsHiding: true,
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return NavigationShell.builder(
      branches: [
        NavigationBranch(
          routes: [
            NativeRoute<void>(
              path: '/notes',
              builder: (context, state) => const NotesPage(),
              routes: [
                NativeRoute<void>(
                  path: 'saved',
                  builder: (context, state) => const SavedNotesPage(),
                ),

                NativeRoute<void>(
                  path: ':id',
                  builder: (context, state) =>
                      NotePage(id: state.pathParameters['id']!),
                ),
              ],
            ),
          ],
        ),

        NavigationBranch(
          routes: [
            NativeRoute<void>(
              path: '/home',
              builder: (context, state) => const WorkspaceHome(),
            ),
          ],
        ),
      ],
      builder: (context, shell) {
        return Scaffold(
          body: shell,

          bottomNavigationBar: NavigationBar(
            selectedIndex: shell.currentIndex,
            onDestinationSelected: shell.goBranch,
            ios: _ios,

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
      },
    );
  }
}

class NotesPage extends StatelessWidget {
  const NotesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Notes')),

      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,

          children: [
            TextButton(
              onPressed: () async {
                await Navigator.pushPath<void>(context, '/notes/42');
              },

              child: const Text('Open note 42'),
            ),

            TextButton(
              onPressed: () async {
                await Navigator.pushPath<void>(context, '/notes/saved');
              },

              child: const Text('Saved notes'),
            ),
          ],
        ),
      ),
    );
  }
}

class SavedNotesPage extends StatelessWidget {
  const SavedNotesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: AppBar(title: Text('Saved notes')),

      body: Center(child: Text('Your saved notes')),
    );
  }
}

class NotePage extends StatelessWidget {
  const NotePage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Note')),

      body: Center(child: Text('Note $id')),
    );
  }
}

class WorkspaceHome extends StatelessWidget {
  const WorkspaceHome({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: AppBar(title: Text('Home')),

      body: Center(child: Text('Workspace home')),
    );
  }
}
