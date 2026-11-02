import 'dart:io' show Platform;

import 'package:natively/natively.dart';
import 'package:natively_widgets/natively_widgets.dart';

/// App bar background during search dismissal (iOS 27.2 investigation).
///
/// Mirrors the owner's icon_button.dart home page. One aspect changes per
/// build through `--dart-define=SEARCHBG=<variant>`:
///
/// - `base`: the owner's configuration.
/// - `standard`: standard title, no subtitle.
/// - `noretain`: results are not retained after closing.
/// - `plainresults`: results are a single centred text.
/// - `noscrollbar`: the page list has no Scrollbar wrapper.
const _variant = String.fromEnvironment('SEARCHBG', defaultValue: 'base');

void main() => runApp(const NativeApp(home: _HomePage()));

const _rowColors = [
  Color(0xFFCC3D3D),
  Color(0xFFCC683D),
  Color(0xFFCC933D),
  Color(0xFFCCBE3D),
  Color(0xFFAFCC3D),
  Color(0xFF85CC3D),
  Color(0xFF5ACC3D),
  Color(0xFF3DCC4B),
  Color(0xFF3DCC76),
  Color(0xFF3DCCA1),
  Color(0xFF3DCCCC),
  Color(0xFF3DA1CC),
  Color(0xFF3D76CC),
  Color(0xFF3D4BCC),
  Color(0xFF5A3DCC),
  Color(0xFF853DCC),
  Color(0xFFAF3DCC),
  Color(0xFFCC3DBE),
  Color(0xFFCC3D93),
  Color(0xFFCC3D68),
];

class _HomePage extends StatefulWidget {
  const _HomePage();

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  final _search = AppBarSearchController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final standard = _variant == 'standard';
    final list = ListView.builder(
      itemCount: 100000,
      itemBuilder: (context, index) => _Row(index: index),
    );

    return Scaffold(
      resizeToAvoidBottomInset: false,

      appBar: AppBar(
        title: const Text('Chats'),
        subtitle: standard ? null : const Text('3 unread chats'),
        titleSize: standard ? .standard : .large,

        search: AppBarSearch(
          resultsBuilder: (context, query) => _variant == 'plainresults'
              ? const Center(child: Text('Results'))
              : _SearchResults(query),
          hintText: 'Search for anything',
          controller: _search,
          retainResultsOnClose: _variant != 'noretain',
        ),

        leading: IconButton.filled(
          onPressed: () {},
          ios: const IOSBarItemStyle.standalone(),

          icon: Icon.adaptive(
            fontWeight: Platform.isIOS ? .w600 : null,
            sfSymbol: SFSymbols.ellipsis,
            material: Icons.more_horiz,
          ),
        ),

        actions: [
          IconButton.filled(
            onPressed: () {},
            ios: const IOSBarItemStyle.standalone(),

            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.cameraFill,
              material: Icons.camera,
            ),
          ),
          IconButton.filled(
            onPressed: () {},
            ios: const IOSBarItemStyle.prominent(fill: Color(0xFF00AF5A)),

            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.plus,
              material: Icons.add,
            ),
          ),
        ],
      ),

      body: _variant == 'noscrollbar' ? list : Scrollbar(child: list),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.index});

  final int index;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const .symmetric(horizontal: 20, vertical: 20),
      color: _rowColors[index % _rowColors.length],

      child: Row(
        spacing: 20,
        children: [
          Container(
            height: 120,
            width: 120,

            decoration: const BoxDecoration(
              borderRadius: .all(.circular(20)),
              image: DecorationImage(
                image: AssetImage('assets/sitting 1.png'),
                fit: .cover,
              ),
            ),
          ),

          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              children: [
                Text(
                  'Item $index',
                  style: const TextStyle(fontSize: 30, color: Colors.black),
                ),
                const Text(
                  'The information and actions in the app bar should be '
                  'contextual and specific to a page, but can also include '
                  'global product controls, such as search or notifications.',
                  style: TextStyle(color: Colors.black),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchResults extends StatelessWidget {
  const _SearchResults(this.query);

  final String query;

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final padding = MediaQuery.paddingOf(context);
    final matches = [
      for (var index = 0; index < 50; index++)
        if ('item $index'.contains(query.toLowerCase())) index,
    ];

    return Scaffold(
      resizeToAvoidBottomInset: false,

      body: Scrollbar(
        child: ListView.builder(
          padding: .only(bottom: viewInsets.bottom, top: padding.top),
          keyboardDismissBehavior: .onDrag,
          itemCount: matches.length,
          itemBuilder: (context, index) => _Row(index: matches[index]),
        ),
      ),
    );
  }
}
