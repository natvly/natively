// ignore_for_file: avoid_print

import 'package:natively/natively.dart';

/// AppBar direction and title-transition acceptance.
///
/// Body buttons cycle the ambient direction, the title (none, ordinary,
/// explicit LTR, explicit RTL), the search configuration (none, adaptive,
/// appBar field), the title size and the leading style (filled, hosted as a
/// toolbar custom view, or plain, the native navigation slot). Search entry is construction-only, so a
/// search change remounts the bar through its key; direction and title changes
/// update the same mounted bar. Every tap and search callback is logged with
/// the current generation so stale callbacks are visible.
void main() => runApp(const NativeApp(home: _DirectionPage()));

enum _Title { none, plain, ltr, rtl }

enum _Search { none, adaptive, field }

class _DirectionPage extends StatefulWidget {
  const _DirectionPage();

  @override
  State<_DirectionPage> createState() => _DirectionPageState();
}

class _DirectionPageState extends State<_DirectionPage> {
  final _search = AppBarSearchController();
  var _rtl = false;
  var _title = _Title.none;
  var _searchMode = _Search.none;
  var _large = false;
  var _plainLeading = false;
  var _generation = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _change(void Function() update) {
    setState(() {
      update();
      _generation++;
    });
    print(
      'DIRECTION state generation=$_generation rtl=$_rtl title=${_title.name} '
      'search=${_searchMode.name} large=$_large plainLeading=$_plainLeading',
    );
  }

  Text? get _titleWidget => switch (_title) {
    _Title.none => null,
    _Title.plain => const Text('Chats'),
    _Title.ltr => const Text('Chats', textDirection: TextDirection.ltr),
    _Title.rtl => const Text('Chats', textDirection: TextDirection.rtl),
  };

  AppBarSearch? get _searchWidget {
    final generation = _generation;
    return switch (_searchMode) {
      _Search.none => null,
      _Search.adaptive || _Search.field => AppBarSearch(
        controller: _search,
        hintText: 'Search chats',
        placement: _searchMode == _Search.field
            ? AppBarSearchPlacement.appBar
            : AppBarSearchPlacement.automatic,
        entry: _searchMode == _Search.field
            ? AppBarSearchEntry.field
            : AppBarSearchEntry.adaptive,
        onChanged: (value) => print('DIRECTION changed="$value" g=$generation'),
        onSubmitted: (value) =>
            print('DIRECTION submitted="$value" g=$generation'),
        onActiveChanged: (active) =>
            print('DIRECTION active=$active g=$generation'),
        results: const Center(child: Text('Results')),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final generation = _generation;
    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          key: ValueKey(_searchMode),
          title: _titleWidget,
          titleSize: _large ? AppBarTitleSize.large : AppBarTitleSize.standard,
          search: _searchWidget,
          leading: _plainLeading
              ? IconButton(
                  onPressed: () => print('DIRECTION tap leading g=$generation'),
                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.ellipsis,
                    material: Icons.more_horiz,
                  ),
                )
              : IconButton.filled(
                  onPressed: () => print('DIRECTION tap leading g=$generation'),
                  icon: const Icon.adaptive(
                    sfSymbol: SFSymbols.ellipsis,
                    material: Icons.more_horiz,
                  ),
                ),
          actions: [
            IconButton(
              onPressed: () => print('DIRECTION tap camera g=$generation'),
              icon: const Icon.adaptive(
                sfSymbol: SFSymbols.cameraFill,
                material: Icons.camera,
              ),
            ),
            IconButton.filled(
              onPressed: () => print('DIRECTION tap add g=$generation'),
              icon: const Icon.adaptive(
                sfSymbol: SFSymbols.plus,
                material: Icons.add,
              ),
            ),
          ],
        ),
        body: ListView(
          children: [
            _Control(
              label: 'Direction',
              onPressed: () => _change(() => _rtl = !_rtl),
            ),
            _Control(
              label: 'Title',
              onPressed: () => _change(
                () => _title =
                    _Title.values[(_title.index + 1) % _Title.values.length],
              ),
            ),
            _Control(
              label: 'Search',
              onPressed: () => _change(
                () => _searchMode = _Search
                    .values[(_searchMode.index + 1) % _Search.values.length],
              ),
            ),
            _Control(
              label: 'Size',
              onPressed: () => _change(() => _large = !_large),
            ),
            _Control(
              label: 'Leading',
              onPressed: () => _change(() => _plainLeading = !_plainLeading),
            ),
            for (var index = 0; index < 30; index++)
              SizedBox(height: 72, child: Center(child: Text('Row $index'))),
          ],
        ),
      ),
    );
  }
}

class _Control extends StatelessWidget {
  const _Control({required this.label, required this.onPressed});

  final String label;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
    child: Center(
      child: TextButton(onPressed: onPressed, child: Text(label)),
    ),
  );
}
