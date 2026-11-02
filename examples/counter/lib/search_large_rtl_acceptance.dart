// ignore_for_file: avoid_print

import 'package:natively/natively.dart';

/// Large-title RTL search acceptance (managed search field interior).
///
/// Starts with a large title under ambient RTL and an explicit search field.
/// Body buttons toggle the ambient direction, the title size (standard leaves
/// the large-title path) and the search entry (explicit field or adaptive).
/// Search entry is construction-only, so an entry change remounts the bar
/// through its key; direction and size changes update the same mounted bar.
/// Search callbacks are logged with the current generation.
void main() => runApp(const NativeApp(home: _LargeRtlSearchPage()));

class _LargeRtlSearchPage extends StatefulWidget {
  const _LargeRtlSearchPage();

  @override
  State<_LargeRtlSearchPage> createState() => _LargeRtlSearchPageState();
}

class _LargeRtlSearchPageState extends State<_LargeRtlSearchPage> {
  final _search = AppBarSearchController();

  var _rtl = true;
  var _large = true;
  var _field = true;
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
      'LARGERTL state generation=$_generation rtl=$_rtl large=$_large '
      'field=$_field',
    );
  }

  @override
  Widget build(BuildContext context) {
    final generation = _generation;

    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        appBar: AppBar(
          key: ValueKey(_field),
          title: const Text('Chats'),
          titleSize: _large ? AppBarTitleSize.large : AppBarTitleSize.standard,
          search: AppBarSearch(
            controller: _search,
            hintText: 'Search chats',
            entry: _field ? AppBarSearchEntry.field : AppBarSearchEntry.adaptive,
            onChanged: (value) =>
                print('LARGERTL changed="$value" g=$generation'),
            onActiveChanged: (active) =>
                print('LARGERTL active=$active g=$generation'),
            results: const Center(child: Text('Results')),
          ),
        ),
        body: ListView(
          children: [
            _Control(
              label: 'Direction',
              onPressed: () => _change(() => _rtl = !_rtl),
            ),
            _Control(
              label: 'Size',
              onPressed: () => _change(() => _large = !_large),
            ),
            _Control(
              label: 'Entry',
              onPressed: () => _change(() => _field = !_field),
            ),
            for (var index = 0; index < 20; index++)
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
