import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: TrackActions()));
}

class TrackActions extends StatefulWidget {
  const TrackActions({super.key});

  @override
  State<TrackActions> createState() => _TrackActionsState();
}

class _TrackActionsState extends State<TrackActions> {
  static const _previous = ValueKey('previous');
  static const _next = ValueKey('next');
  static const _save = ValueKey('save');
  int _track = 1;
  bool _saved = false;

  void _changeTrack(int step) {
    setState(() {
      _track += step;
      _saved = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Track $_track'),
        ios: const IOSAppBarStyle(
          actionGroups: [
            IOSBarActionGroup([_previous, _next]),
            IOSBarActionGroup([_save]),
          ],
        ),

        actions: [
          IconButton(
            key: _previous,
            tooltip: 'Previous track',
            ios: const IOSBarItemStyle.shared(),
            onPressed: _track > 1 ? () => _changeTrack(-1) : null,

            icon: const Icon.adaptive(
              material: Icons.skip_previous,
              sfSymbol: SFSymbols.backwardEndFill,
            ),
          ),

          IconButton(
            key: _next,
            tooltip: 'Next track',
            ios: const IOSBarItemStyle.shared(),
            onPressed: () => _changeTrack(1),

            icon: const Icon.adaptive(
              material: Icons.skip_next,
              sfSymbol: SFSymbols.forwardEndFill,
            ),
          ),

          IconButton(
            key: _save,
            tooltip: 'Save track',
            ios: const IOSBarItemStyle.prominent(),
            onPressed: _saved ? null : () => setState(() => _saved = true),

            icon: const Icon.adaptive(
              material: Icons.bookmark_add,
              sfSymbol: SFSymbols.bookmark,
            ),
          ),
        ],
      ),

      body: Center(
        child: TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Colors.white,
            backgroundColor: const Color(0xFF244DA8),
          ),
          ios: const IOSButtonStyle(
            appearance: IOSButtonAppearance.filled,
            foregroundColor: Colors.white,
            backgroundColor: Color(0xFF244DA8),
          ),
          onPressed: _saved ? null : () => setState(() => _saved = true),

          child: Text(_saved ? 'Saved' : 'Save track'),
        ),
      ),
    );
  }
}
