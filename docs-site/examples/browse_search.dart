import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: BrowseTabs()));
}

class BrowseTabs extends StatefulWidget {
  const BrowseTabs({super.key});

  @override
  State<BrowseTabs> createState() => _BrowseTabsState();
}

class _BrowseTabsState extends State<BrowseTabs> {
  final _search = AppBarSearchController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NavigationShell.builder(
      branches: [
        NavigationBranch(
          routes: [
            NativeRoute<void>(
              path: '/library',
              builder: (context, state) => const Scaffold(
                appBar: AppBar(title: Text('Library')),

                body: Center(child: Text('Your recent trips')),
              ),
            ),
          ],
        ),

        NavigationBranch(
          routes: [
            NativeRoute<void>(
              path: '/browse',
              builder: (context, state) => BrowsePage(controller: _search),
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
            ios: const IOSNavigationBarOptions(
              automaticallyActivatesSearch: false,
            ),

            destinations: [
              const NavigationDestination(
                label: 'Library',

                icon: Icon.adaptive(
                  material: Icons.list,
                  sfSymbol: SFSymbols.listBullet,
                ),
              ),

              NavigationDestination.search(
                label: 'Search',
                search: AppBarSearch(
                  controller: _search,
                  hintText: 'Find a trip',
                  resultsBuilder: (context, query) => TripMatches(query: query),
                ),

                icon: const Icon.adaptive(
                  material: Icons.search,
                  sfSymbol: SFSymbols.magnifyingglass,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class BrowsePage extends StatefulWidget {
  const BrowsePage({super.key, required this.controller});

  final AppBarSearchController controller;

  @override
  State<BrowsePage> createState() => _BrowsePageState();
}

class _BrowsePageState extends State<BrowsePage> {
  final _fallbackFocus = FocusNode();
  String _query = '';

  @override
  void dispose() {
    _fallbackFocus.dispose();
    super.dispose();
  }

  void _find() {
    if (widget.controller.isAttached) {
      widget.controller.open();
    } else {
      _fallbackFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Browse trips')),

      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,

            children: [
              TextButton(onPressed: _find, child: const Text('Find a trip')),

              TextField(
                focusNode: _fallbackFocus,
                onChanged: (value) => setState(() => _query = value),
                decoration: const InputDecoration(hintText: 'Filter trips'),
              ),

              TripMatches(query: _query),
            ],
          ),
        ),
      ),
    );
  }
}

class TripMatches extends StatelessWidget {
  const TripMatches({super.key, required this.query});

  final String query;

  @override
  Widget build(BuildContext context) {
    final matches = ['Old town walk', 'Train times', 'Coffee stops'].where(
      (title) => title.toLowerCase().contains(query.trim().toLowerCase()),
    );

    return Padding(
      padding: const EdgeInsets.all(8),

      child: Text(matches.isEmpty ? 'No trips found' : matches.join('\n')),
    );
  }
}
