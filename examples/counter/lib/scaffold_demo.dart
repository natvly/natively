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
            presentation: NavigationPresentation.sheet(),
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
  bool _bottomSafe = false;
  bool _tall = false;
  bool _safe = false;
  bool _resize = true;
  bool _floating = true;
  bool _extend = false;
  bool _extendBody = false;
  int _barCount = 0;
  int _count = 0;
  int _actionCount = 0;
  int _bodyCount = 0;

  @override
  void dispose() {
    _visibleFocus.dispose();
    _finalFocus.dispose();
    _visibleText.dispose();
    _finalText.dispose();
    super.dispose();
  }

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
              _DemoButton('Increment', () => setState(() => _count++)),
              _DemoButton(
                _scaffold ? 'Without Scaffold' : 'Body-only Scaffold',
                () => setState(() => _scaffold = !_scaffold),
              ),
            ],
          ),
          Row(
            children: [
              _DemoButton(
                'Top: ${_top ? 'on' : 'off'}',
                () => setState(() => _top = !_top),
              ),
              _DemoButton(
                'Bottom: ${_bottom ? 'on' : 'off'}',
                () => setState(() => _bottom = !_bottom),
              ),
              _DemoButton(
                'Height: ${_tall ? '80' : '56'}',
                () => setState(() => _tall = !_tall),
              ),
            ],
          ),
          Row(
            children: [
              _DemoButton(
                'SafeArea: ${_safe ? 'on' : 'off'}',
                () => setState(() => _safe = !_safe),
              ),
              _DemoButton(
                'Resize: ${_resize ? 'on' : 'off'}',
                () => setState(() => _resize = !_resize),
              ),
              _DemoButton('Change theme', widget.onTheme),
            ],
          ),
          Row(
            children: [
              _DemoButton('Focus visible', _visibleFocus.requestFocus),
              _DemoButton('Focus final', _finalFocus.requestFocus),
              _DemoButton('Hide keyboard', _hideKeyboard),
            ],
          ),
          Row(
            children: [
              _DemoButton(widget.sheet ? 'Dismiss sheet' : 'Open sheet', () {
                _hideKeyboard();
                if (widget.sheet) {
                  Navigator.of(context).pop();
                } else {
                  Navigator.of(context).pushPath('/sheet');
                }
              }),
            ],
          ),
          Row(
            children: [
              _DemoButton(
                'Floating: ${_floating ? 'on' : 'off'}',
                () => setState(() => _floating = !_floating),
              ),
              _DemoButton(
                'Extend: ${_extend ? 'on' : 'off'}',
                () => setState(() => _extend = !_extend),
              ),
              _DemoButton(
                'Bar safe: ${_bottomSafe ? 'on' : 'off'}',
                () => setState(() => _bottomSafe = !_bottomSafe),
              ),
            ],
          ),
          Row(
            children: [
              _DemoButton(
                'Bottom extend: ${_extendBody ? 'on' : 'off'}',
                () => setState(() => _extendBody = !_extendBody),
              ),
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
          SizedBox(
            height: 48,
            child: Button(
              label: 'Body taps: $_bodyCount',
              onPressed: () => setState(() => _bodyCount++),
            ),
          ),
        ],
      ),
    );

    if (!_scaffold) return body;
    return Scaffold(
      resizeToAvoidBottomInset: _resize,
      extendBodyBehindAppBar: _extend,
      extendBody: _extendBody,
      appBar: _top
          ? SizedBox(
              height: _tall ? 80 : 56,
              child: _DemoAppBar(
                style: style,
                count: _barCount,
                onPressed: () => setState(() => _barCount++),
              ),
            )
          : null,

      bottomNavigationBar: _bottom
          ? _DemoBottomBar(safe: _bottomSafe, style: style)
          : null,

      floatingActionButton: _floating
          ? SizedBox(
              width: 112,
              height: 48,
              child: Button(
                label: 'Action: $_actionCount',
                onPressed: () => setState(() => _actionCount++),
              ),
            )
          : null,

      body: body,
    );
  }
}

class _DemoButton extends StatelessWidget {
  const _DemoButton(this.title, this.onPressed);

  final String title;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) => Expanded(
    child: SizedBox(
      height: 38,
      child: Button(label: title, onPressed: onPressed),
    ),
  );
}

class _DemoAppBar extends StatelessWidget {
  const _DemoAppBar({
    required this.style,
    required this.count,
    required this.onPressed,
  });

  final TextStyle? style;
  final int count;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: Text('Generic top slot', style: style)),
      Expanded(
        child: Button(label: 'Bar taps: $count', onPressed: onPressed),
      ),
    ],
  );
}

class _DemoBottomBar extends StatelessWidget {
  const _DemoBottomBar({required this.safe, required this.style});

  final bool safe;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // Public-runtime acceptance records the slot's actual inherited media.
    // ignore: avoid_print
    print(
      'BOTTOM_MEDIA safe=$safe P=${media.padding} '
      'V=${media.viewPadding} I=${media.viewInsets}',
    );
    // Keep the component's topology stable while only edge avoidance changes.
    return SafeArea(
      left: safe,
      top: false,
      right: safe,
      bottom: safe,
      child: Text('Generic bottom slot', style: style),
    );
  }
}
