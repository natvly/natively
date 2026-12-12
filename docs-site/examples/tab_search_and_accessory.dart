import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: LibraryTabs()));
}

class LibraryTabs extends StatefulWidget {
  const LibraryTabs({super.key});

  @override
  State<LibraryTabs> createState() => _LibraryTabsState();
}

class _LibraryTabsState extends State<LibraryTabs> {
  final _nativeSearch = AppBarSearchController();
  int _selected = 0;
  int _drafts = 0;
  bool _playing = false;

  void _togglePlayback() => setState(() => _playing = !_playing);

  @override
  void dispose() {
    _nativeSearch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NavigationBarTheme(
      data: const NavigationBarThemeData(
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        android: AndroidNavigationBarAppearance(
          indicatorShape: StadiumBorder(),
          activeLabelStyle: AndroidNavigationBarLabelStyle.large,
          inactiveLabelStyle: AndroidNavigationBarLabelStyle.small,
          iconSize: 26,
          indicatorWidth: 56,
          indicatorHeight: 34,
          itemPaddingTop: 8,
          itemPaddingBottom: 6,
          labelMaxLines: 2,
        ),
      ),

      child: Scaffold(
        appBar: const AppBar(title: Text('Library')),

        body: IndexedStack(
          index: _selected,

          children: [
            ListView.builder(
              itemCount: 35,
              padding: const EdgeInsets.all(16),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return LibraryControls(
                    drafts: _drafts,
                    playing: _playing,
                    onDraft: () => setState(() => _drafts++),
                    onPlayback: _togglePlayback,
                  );
                }

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),

                  child: Text('Library item $index'),
                );
              },
            ),

            const Center(child: Text('Saved items')),

            const SearchFallback(),
          ],
        ),

        bottomNavigationBar: NavigationBar(
          selectedIndex: _selected,
          onDestinationSelected: (index) => setState(() => _selected = index),
          ios: IOSNavigationBarOptions(
            minimizeBehavior: IOSTabBarMinimizeBehavior.onScrollDown,
            bottomAccessory: (context, placement) {
              return PlaybackControl(
                playing: _playing,
                inline: placement == IOSTabAccessoryPlacement.inline,
                onPressed: _togglePlayback,
              );
            },
          ),

          destinations: [
            const NavigationDestination(
              label: 'Library',

              icon: Icon.adaptive(
                material: Icons.list,
                sfSymbol: SFSymbols.listBullet,
              ),
            ),

            const NavigationDestination(
              label: 'Saved',
              badge: '2',

              icon: Icon.adaptive(
                material: Icons.bookmark_border,
                sfSymbol: SFSymbols.bookmark,
              ),
              selectedIcon: Icon.adaptive(
                material: Icons.bookmark,
                sfSymbol: SFSymbols.bookmarkFill,
              ),
            ),

            NavigationDestination.search(
              label: 'Search',
              search: AppBarSearch(
                controller: _nativeSearch,
                hintText: 'Search titles',
                resultsBuilder: (context, query) =>
                    LibraryResults(query: query),
              ),

              icon: const Icon.adaptive(
                material: Icons.search,
                sfSymbol: SFSymbols.magnifyingglass,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LibraryControls extends StatelessWidget {
  const LibraryControls({
    super.key,
    required this.drafts,
    required this.playing,
    required this.onDraft,
    required this.onPlayback,
  });

  final int drafts;
  final bool playing;
  final void Function() onDraft;
  final void Function() onPlayback;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,

      children: [
        Text('Drafts: $drafts'),

        TextButton(onPressed: onDraft, child: const Text('Add draft')),

        PlaybackControl(playing: playing, inline: false, onPressed: onPlayback),
      ],
    );
  }
}

class PlaybackControl extends StatelessWidget {
  const PlaybackControl({
    super.key,
    required this.playing,
    required this.inline,
    required this.onPressed,
  });

  final bool playing;
  final bool inline;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,

      child: TextButton(
        onPressed: onPressed,

        child: Text(
          inline
              ? (playing ? 'Pause' : 'Play')
              : (playing ? 'Pause preview' : 'Play preview'),
        ),
      ),
    );
  }
}

class SearchFallback extends StatefulWidget {
  const SearchFallback({super.key});

  @override
  State<SearchFallback> createState() => _SearchFallbackState();
}

class _SearchFallbackState extends State<SearchFallback> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,

        children: [
          TextField(
            decoration: const InputDecoration(hintText: 'Search titles'),
            onChanged: (query) => setState(() => _query = query),
          ),

          Expanded(child: LibraryResults(query: _query)),
        ],
      ),
    );
  }
}

class LibraryResults extends StatelessWidget {
  const LibraryResults({super.key, required this.query});

  final String query;
  static const _titles = ['Garden plans', 'Reading list', 'Train times'];

  @override
  Widget build(BuildContext context) {
    final term = query.trim().toLowerCase();
    final matches = _titles.where(
      (title) => title.toLowerCase().contains(term),
    );
    if (matches.isEmpty) return const Center(child: Text('No matching titles'));

    return ListView(
      padding: const EdgeInsets.all(12),

      children: [
        for (final title in matches)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(title),
          ),
      ],
    );
  }
}
