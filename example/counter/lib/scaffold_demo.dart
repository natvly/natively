import 'package:natively/natively.dart';

void main() => runApp(const ScaffoldDemo());

/// The same public application is used for both platform acceptance runs.
class ScaffoldDemo extends StatefulWidget {
  const ScaffoldDemo({super.key});

  @override
  State<ScaffoldDemo> createState() => _ScaffoldDemoState();
}

class _ScaffoldDemoState extends State<ScaffoldDemo> {
  bool _dark = false;
  late final Router _router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute(
        path: '/',
        builder: (_, _) => _Screen(onTheme: _changeTheme),
        routes: [
          NativeRoute(
            path: 'sheet',
            presentation: NavigationPresentation.sheet,
            builder: (_, _) => _Screen(sheet: true, onTheme: _changeTheme),
          ),
        ],
      ),
    ],
  );

  void _changeTheme() => setState(() => _dark = !_dark);

  @override
  Widget build(BuildContext context) => NativeApp.router(
    router: _router,
    themeMode: _dark ? ThemeMode.dark : ThemeMode.light,
    theme: const ThemeData(
      brightness: Brightness.light,
      backgroundColor: Color(0xfff3f6fc),
      textStyle: TextStyle(fontSize: 16, color: Color(0xff182b49)),
    ),
    darkTheme: const ThemeData(
      brightness: Brightness.dark,
      backgroundColor: Color(0xff182b49),
      textStyle: TextStyle(fontSize: 16, color: Color(0xfff3f6fc)),
    ),
  );
}

class _Screen extends StatefulWidget {
  const _Screen({this.sheet = false, required this.onTheme});

  final bool sheet;
  final void Function() onTheme;

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> {
  final _visibleFocus = FocusNode();
  final _finalFocus = FocusNode();
  final _visibleText = TextEditingController();
  final _finalText = TextEditingController();

  bool _scaffold = true;
  bool _top = false;
  bool _bottom = false;
  bool _tall = false;
  bool _safe = false;
  bool _resize = true;
  int _count = 0;

  @override
  void dispose() {
    _visibleFocus.dispose();
    _finalFocus.dispose();
    _visibleText.dispose();
    _finalText.dispose();
    super.dispose();
  }

  Widget _button(String title, void Function() action) => Expanded(
    child: SizedBox(
      height: 38,
      child: Button(title: title, onPressed: action),
    ),
  );

  void _hideKeyboard() {
    _visibleFocus.unfocus();
    _finalFocus.unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final style = Theme.textStyleOf(context);
    final body = SafeArea(
      left: _safe,
      top: _safe,
      right: _safe,
      bottom: _safe,
      child: ListView(
        // Null padding deliberately uses the admitted automatic padding.
        cacheExtent: 2000,
        children: [
          SizedBox(
            height: 28,
            child: Text(
              widget.sheet ? 'Scaffold sheet demo' : 'Natively Scaffold demo',
              style: style,
            ),
          ),
          SizedBox(
            height: 26,
            child: Text(
              'Count: $_count / ${Theme.brightnessOf(context).name}',
              style: style,
            ),
          ),
          Row(
            children: [
              _button('Increment', () => setState(() => _count++)),
              _button(
                _scaffold ? 'Without Scaffold' : 'Body-only Scaffold',
                () => setState(() => _scaffold = !_scaffold),
              ),
            ],
          ),
          Row(
            children: [
              _button(
                'Top: ${_top ? 'on' : 'off'}',
                () => setState(() => _top = !_top),
              ),
              _button(
                'Bottom: ${_bottom ? 'on' : 'off'}',
                () => setState(() => _bottom = !_bottom),
              ),
              _button(
                'Height: ${_tall ? '80' : '56'}',
                () => setState(() => _tall = !_tall),
              ),
            ],
          ),
          Row(
            children: [
              _button(
                'SafeArea: ${_safe ? 'on' : 'off'}',
                () => setState(() => _safe = !_safe),
              ),
              _button(
                'Resize: ${_resize ? 'on' : 'off'}',
                () => setState(() => _resize = !_resize),
              ),
              _button('Change theme', widget.onTheme),
            ],
          ),
          Row(
            children: [
              _button('Focus visible', _visibleFocus.requestFocus),
              _button('Focus final', _finalFocus.requestFocus),
              _button('Hide keyboard', _hideKeyboard),
            ],
          ),
          Row(
            children: [
              _button(widget.sheet ? 'Dismiss sheet' : 'Open sheet', () {
                _hideKeyboard();
                if (widget.sheet) {
                  Navigator.of(context).pop();
                } else {
                  Navigator.of(context).pushPath('/sheet');
                }
              }),
            ],
          ),
          SizedBox(
            height: 48,
            child: TextField(
              controller: _visibleText,
              focusNode: _visibleFocus,
              decoration: const InputDecoration(hintText: 'Visible editor'),
              style: style,
            ),
          ),
          const SizedBox(height: 600),
          SizedBox(height: 28, child: Text('Final editor below', style: style)),
          SizedBox(
            height: 48,
            child: TextField(
              controller: _finalText,
              focusNode: _finalFocus,
              decoration: const InputDecoration(hintText: 'Final editor'),
              style: style,
            ),
          ),
        ],
      ),
    );

    if (!_scaffold) return body;
    return Scaffold(
      resizeToAvoidBottomInset: _resize,
      appBar: _top
          ? SizedBox(
              height: _tall ? 80 : 56,
              child: Text('Generic top slot', style: style),
            )
          : null,

      bottomNavigationBar: _bottom
          ? SizedBox(
              height: 48,
              child: Text('Generic bottom slot', style: style),
            )
          : null,

      body: body,
    );
  }
}
