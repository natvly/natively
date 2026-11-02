import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _LeadingPage()));

class _LeadingPage extends StatefulWidget {
  const _LeadingPage();

  @override
  State<_LeadingPage> createState() => _LeadingPageState();
}

class _LeadingPageState extends State<_LeadingPage> {
  final _search = AppBarSearchController();
  int _variant = 2;
  int _size = 1;
  int _mode = 0;
  int _leading = 0;
  int _action = 0;
  int _save = 0;
  int _actionStyle = 0;
  int _generation = 1;
  bool _rtl = false;
  bool _static = false;
  bool _styled = false;
  bool _enabled = true;
  bool _searching = false;
  bool _changed = false;
  bool _integrated = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final callback = _enabled
        ? () => setState(() => _leading += _generation)
        : null;
    const icon = Icon.adaptive(
      sfSymbol: SFSymbols.house,
      material: Icons.home,
      semanticLabel: 'Home',
    );
    final style = _styled
        ? TextButton.styleFrom(
            foregroundColor: const Color(0xFFFFFFFF),
            backgroundColor: const Color(0xFF006A60),
          )
        : null;
    final Widget leading = switch (_variant) {
      0 => Button(
        key: const ValueKey('lead'),
        label: 'Lead',
        onPressed: callback,
      ),
      1 => TextButton(
        key: const ValueKey('lead'),
        style: style,
        onPressed: callback,
        child: const Text('Lead'),
      ),
      2 => TextButton.icon(
        key: const ValueKey('lead'),
        style: style,
        onPressed: callback,
        icon: icon,
        label: const Text('Lead'),
      ),
      3 => IconButton(
        key: const ValueKey('lead'),
        style: style,
        tooltip: 'Lead',
        onPressed: callback,
        icon: icon,
      ),
      4 => IconButton.filled(
        key: const ValueKey('lead'),
        style: style,
        tooltip: 'Lead',
        onPressed: callback,
        icon: icon,
      ),
      5 => IconButton.filledTonal(
        key: const ValueKey('lead'),
        style: style,
        tooltip: 'Lead',
        onPressed: callback,
        icon: icon,
      ),
      _ => IconButton.outlined(
        key: const ValueKey('lead'),
        style: style,
        tooltip: 'Lead',
        onPressed: callback,
        icon: icon,
      ),
    };
    final bar = AppBar(
      titleSize: AppBarTitleSize.values[_size],
      title: Text(
        _changed ? 'Updated Chats' : 'Chats',
        textDirection: TextDirection.ltr,
      ),
      subtitle: Text(
        _changed ? 'Updated messages' : '3 unread',
        textDirection: TextDirection.ltr,
      ),
      leading: _mode == 0 ? leading : null,
      automaticallyImplyLeading: _mode != 2,
      search: _searching
          ? AppBarSearch(
              controller: _search,
              hintText: 'Find',
              placement: _integrated
                  ? AppBarSearchPlacement.appBar
                  : AppBarSearchPlacement.automatic,
              resultsBuilder: (context, query) => _Results(query: query),
            )
          : null,
      actions: [
        IconButton(
          tooltip: 'Camera',
          onPressed: () => setState(() => _action += _generation),
          icon: const Icon.adaptive(
            sfSymbol: SFSymbols.camera,
            material: Icons.camera,
          ),
        ),
        TextButton(
          style: _actionStyle == 0 ? null : TextButton.styleFrom(
            foregroundColor: _actionStyle == 1 ? const Color(0xFFFFC107) : null,
            backgroundColor: const Color(0xFF006A60),
          ),
          onPressed: _enabled ? () => setState(() => _save += _generation) : null,
          child: const Text('Save'),
        ),
        TextButton(onPressed: null, child: const Text('Disabled')),
      ],
    );
    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        appBar: _static ? Padding(padding: EdgeInsets.zero, child: bar) : bar,
        body: ListView(
          children: [
            Text(
              'Callbacks $_leading / $_action; variant $_variant; size $_size; mode $_mode; save $_save; actionStyle $_actionStyle',
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () =>
                      setState(() => _variant = (_variant + 1) % 7),
                  child: const Text('Variant'),
                ),
                TextButton(
                  onPressed: () => setState(() => _size = (_size + 1) % 3),
                  child: const Text('Size'),
                ),
                TextButton(
                  onPressed: () => setState(() => _rtl = !_rtl),
                  child: const Text('RTL'),
                ),
              ],
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _static = !_static),
                  child: const Text('Static'),
                ),
                TextButton(
                  onPressed: () => setState(() => _styled = !_styled),
                  child: const Text('Style'),
                ),
                TextButton(
                  onPressed: () => setState(() => _enabled = !_enabled),
                  child: const Text('Enable'),
                ),
              ],
            ),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _mode = (_mode + 1) % 3),
                  child: const Text('Mode'),
                ),
                TextButton(
                  onPressed: () => setState(() {
                    _generation = _generation == 1 ? 10 : 1;
                    _changed = !_changed;
                  }),
                  child: const Text('Update'),
                ),
                TextButton(
                  onPressed: () => setState(() => _searching = !_searching),
                  child: const Text('Search'),
                ),
              ],
            ),
            TextButton(
              onPressed: () => setState(() => _actionStyle = (_actionStyle + 1) % 3),
              child: const Text('Action style'),
            ),
            TextButton(
              onPressed: () => setState(() => _integrated = !_integrated),
              child: const Text('Placement'),
            ),
            TextButton(
              onPressed: () => Navigator.of(
                context,
              ).push(NativePageRoute(builder: (_) => const _LeadingPage())),
              child: const Text('Push page'),
            ),
            for (var i = 0; i < 60; i++)
              SizedBox(height: 60, child: Text('Message $i')),
          ],
        ),
      ),
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.query});
  final String query;

  @override
  Widget build(BuildContext context) =>
      SafeArea(child: Text('Results for $query'));
}
