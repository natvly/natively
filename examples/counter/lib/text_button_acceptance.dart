import 'package:natively/natively.dart';

// Native acceptance fixture, not the introductory developer example.
// Styled flow: natively run -t lib/text_button_acceptance.dart
// Projection flow: add --dart-define=NATIVELY_STYLED_BUTTON_DEMO=false.
// Labels, keys, phases and the single scroll item are test contracts.
void main() => runApp(const _TextButtonAcceptance());

class _TextButtonAcceptance extends StatefulWidget {
  const _TextButtonAcceptance();

  @override
  State<_TextButtonAcceptance> createState() => _TextButtonAcceptanceState();
}

class _TextButtonAcceptanceState extends State<_TextButtonAcceptance> {
  late final Router _router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute(
        path: '/',
        builder: (_, _) =>
            const bool.fromEnvironment(
              'NATIVELY_STYLED_BUTTON_DEMO',
              defaultValue: true,
            )
            ? const _StyledButtonScreen()
            : const _ProjectionScreen(),
        routes: [
          NativeRoute(
            path: 'covered',
            builder: (_, _) => const _CoveredScreen(),
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => NativeApp.router(router: _router);
}

enum _CallbackMode { both, pressOnly, longOnly, disabled }

/// Styled fixture: one styled Save button, five natural-size Save buttons,
/// one explicitly sized button, then the controls that change their inputs.
class _StyledButtonScreen extends StatefulWidget {
  const _StyledButtonScreen();

  @override
  State<_StyledButtonScreen> createState() => _StyledButtonScreenState();
}

class _StyledButtonScreenState extends State<_StyledButtonScreen> {
  final _states = WidgetStatesController();
  final _focus = FocusNode();

  int _presses = 0;
  int _longPresses = 0;
  _CallbackMode _mode = _CallbackMode.both;

  bool _present = true;
  bool _updateHeld = false;
  bool _disableHeld = false;

  bool _large = false;
  bool _childColour = false;

  bool _hovered = false;
  bool _focused = false;

  double _scale = 1;
  String _phase = 'ready';

  bool get _canTap =>
      _mode == _CallbackMode.both || _mode == _CallbackMode.pressOnly;

  bool get _canLongPress =>
      _mode == _CallbackMode.both || _mode == _CallbackMode.longOnly;

  void _recordHover(bool value) => setState(() => _hovered = value);

  void _recordFocus(bool value) => setState(() => _focused = value);

  @override
  void initState() {
    super.initState();
    _states.addListener(_stateChanged);
  }

  void _stateChanged() {
    if (_disableHeld && _states.value.contains(WidgetState.pressed)) {
      setState(() {
        _mode = _CallbackMode.disabled;
        _disableHeld = false;
        _phase = 'contact-disabled';
      });
    }

    if (_updateHeld && _states.value.contains(WidgetState.pressed)) {
      setState(() {
        _large = !_large;
        _updateHeld = false;
        _phase = 'held-update';
      });
    }
  }

  void _press() => setState(() {
    _presses++;
    _phase = 'tap';
  });

  void _longPress() => setState(() {
    _longPresses++;
    _phase = 'long';
  });

  void _usePressOnly() => setState(() {
    _mode = _CallbackMode.pressOnly;
    _phase = 'press-only';
  });

  void _useLongOnly() => setState(() {
    _mode = _CallbackMode.longOnly;
    _phase = 'long-only';
  });

  void _useBothCallbacks() => setState(() {
    _mode = _CallbackMode.both;
    _phase = 'both';
  });

  void _disable() => setState(() {
    _mode = _CallbackMode.disabled;
    _phase = 'disabled';
  });

  void _changeStyle() => setState(() {
    _large = !_large;
    _phase = 'style';
  });

  void _changeChildColour() => setState(() {
    _childColour = !_childColour;
    _phase = _childColour ? 'child' : 'child-cleared';
  });

  void _changeScale() => setState(() {
    _scale = _scale == 1 ? 1.5 : 1;
    _phase = 'scale';
  });

  void _armStyleUpdate() => setState(() {
    _updateHeld = true;
    _phase = 'armed';
  });

  void _armDisable() => setState(() {
    _disableHeld = true;
    _phase = 'disable-armed';
  });

  void _remove() => setState(() {
    _present = false;
    _phase = 'removed';
  });

  void _finish() => setState(() => _phase = 'complete');

  @override
  void dispose() {
    _states.removeListener(_stateChanged);
    _states.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaleFactor: _scale),
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          children: [
            // Retain this interaction fixture as one scroll item. Recycling
            // individual offscreen rows would test lazy-item lifetime instead
            // of compatible button updates and native contact ownership.
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Styled native TextButton'),

                Text(
                  'Styled phase: $_phase / tap: $_presses / long: $_longPresses',
                ),

                Text('Input hover: $_hovered / focus: $_focused'),

                // Save 1: styling, press/hold, focus and retained child State.
                if (_present)
                  _StyledAction(
                    key: const ValueKey('action-wrapper'),
                    onPressed: _canTap ? _press : null,
                    onLongPress: _canLongPress ? _longPress : null,
                    onHover: _recordHover,
                    onFocusChange: _recordFocus,
                    states: _states,
                    focus: _focus,
                    large: _large,
                    childColour: _childColour,
                  ),

                // Save 2–6: the same label in five different parent layouts.
                _NaturalButtonLayouts(onPressed: _press),

                // Separate explicit-size case; its label is "Sized".
                SizedBox(
                  width: 120,
                  height: 54,
                  child: TextButton(
                    onPressed: _press,
                    child: const Text('Sized', semanticsLabel: 'Sized action'),
                  ),
                ),

                // Callback eligibility and enabled state of Save 1.
                _Control(label: 'Press only', onPressed: _usePressOnly),

                _Control(label: 'Long only', onPressed: _useLongOnly),

                _Control(label: 'Both callbacks', onPressed: _useBothCallbacks),

                _Control(label: 'Disable styled', onPressed: _disable),

                // Styling and text scale; the label State remains mounted.
                _Control(label: 'Change style', onPressed: _changeStyle),

                _Control(label: 'Child colour', onPressed: _changeChildColour),

                _Control(label: 'Change scale', onPressed: _changeScale),

                // Changes during native contact, plus native focus requests.
                _Control(
                  label: 'Update while held',
                  onPressed: _armStyleUpdate,
                ),

                _Control(
                  label: 'Request button focus',
                  onPressed: _focus.requestFocus,
                ),

                _Control(label: 'Disable during hold', onPressed: _armDisable),

                // Coverage and removal through the ordinary widget lifecycle.
                _Control(
                  label: 'Cover styled',
                  onPressed: () => Navigator.of(context).pushPath('/covered'),
                ),

                _Control(label: 'Remove styled', onPressed: _remove),

                _Control(label: 'Finish styled', onPressed: _finish),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

/// Save 1: the styled TextButton, centered without a forced size.
class _StyledAction extends StatelessWidget {
  const _StyledAction({
    super.key,
    required this.onPressed,
    required this.onLongPress,
    required this.onHover,
    required this.onFocusChange,
    required this.states,
    required this.focus,
    required this.large,
    required this.childColour,
  });

  final void Function()? onPressed;
  final void Function()? onLongPress;
  final void Function(bool) onHover;
  final void Function(bool) onFocusChange;
  final WidgetStatesController states;
  final FocusNode focus;
  final bool large;
  final bool childColour;

  @override
  Widget build(BuildContext context) => Center(
    child: TextButton(
      key: const ValueKey('styled-action'),
      onPressed: onPressed,
      onLongPress: onLongPress,
      onHover: onHover,
      onFocusChange: onFocusChange,
      focusNode: focus,
      statesController: states,
      style: TextButton.styleFrom(
        foregroundColor: const Color(0xff007aff),
        disabledForegroundColor: const Color(0xff8e8e93),
        textStyle: TextStyle(fontSize: large ? 22 : 18),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      ),
      child: _StyledLabel(childColour: childColour),
    ),
  );
}

/// The first "Save" label deliberately has its own retained State so this fixture
/// exercises component-child projection rather than only a direct Text child.
class _StyledLabel extends StatefulWidget {
  const _StyledLabel({required this.childColour});

  final bool childColour;

  @override
  State<_StyledLabel> createState() => _StyledLabelState();
}

class _StyledLabelState extends State<_StyledLabel> {
  @override
  Widget build(BuildContext context) => Text(
    'Save',
    semanticsLabel: 'Styled action',
    style: widget.childColour ? const TextStyle(color: Colors.red) : null,
  );
}

/// Save 2–6, in screen order: Row, Column, Center, finite constraints and scroll.
class _NaturalButtonLayouts extends StatelessWidget {
  const _NaturalButtonLayouts({required this.onPressed});

  final void Function() onPressed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      // Save 2: natural fitting inside a Row.
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [_NaturalAction(name: 'Row', onPressed: onPressed)],
      ),

      // Save 3: natural fitting inside a Column.
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [_NaturalAction(name: 'Column', onPressed: onPressed)],
      ),

      // Save 4: natural fitting inside Center.
      Center(
        child: _NaturalAction(name: 'Center', onPressed: onPressed),
      ),

      // Save 5: finite maximum constraints, without a forced button size.
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 200, maxHeight: 100),
        child: _NaturalAction(name: 'Finite', onPressed: onPressed),
      ),

      // Save 6: the enclosing ListView supplies an unbounded main axis.
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [_NaturalAction(name: 'Scroll', onPressed: onPressed)],
      ),
    ],
  );
}

/// Shared TextButton definition for Save 2–6. The name distinguishes the
/// accessibility targets while each visible label stays "Save".
class _NaturalAction extends StatelessWidget {
  const _NaturalAction({required this.name, required this.onPressed});

  final String name;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      textStyle: const TextStyle(fontSize: 18),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    ),
    child: Text('Save', semanticsLabel: 'Natural $name'),
  );
}

/// Generic native Button controls below the TextButton examples.
class _Control extends StatelessWidget {
  const _Control({required this.label, required this.onPressed});

  final String label;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Button(label: label, onPressed: onPressed),
  );
}

class _CoveredScreen extends StatelessWidget {
  const _CoveredScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 40, child: Text('TextButton covered page')),

          const SizedBox(height: 200),

          _Control(
            label: 'Return',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    ),
  );
}

/// Legacy projection fixture, selected only when NATIVELY_STYLED_BUTTON_DEMO
/// is false. The default six-button screen is defined above.
class _ProjectionScreen extends StatefulWidget {
  const _ProjectionScreen();

  @override
  State<_ProjectionScreen> createState() => _ProjectionScreenState();
}

class _ProjectionScreenState extends State<_ProjectionScreen> {
  bool _enabled = true;
  bool _latest = false;
  bool _present = true;
  bool _dark = false;

  double _font = 14;
  double _scale = 1;
  Color? _foreground;
  String _title = 'Save';

  String _phase = 'ready';
  int _oldCalls = 0;
  int _newCalls = 0;

  void _oldPressed() => setState(() {
    _oldCalls++;
    _phase = 'old-tap';
  });

  void _newPressed() => setState(() {
    _newCalls++;
    _phase = 'new-tap-$_newCalls';
  });

  void _disable() => setState(() {
    _enabled = false;
    _phase = 'disabled';
  });

  void _enableLatest() => setState(() {
    _enabled = true;
    _latest = true;
    _phase = 'reenabled';
  });

  void _changeTitle() => setState(() {
    _title = 'Saved';
    _phase = 'renamed';
  });

  void _changeFont() => setState(() {
    _font = 26;
    _phase = 'font';
  });

  void _useRedForeground() => setState(() {
    _foreground = Colors.red;
    _phase = 'red';
  });

  void _clearForeground() => setState(() {
    _foreground = null;
    _phase = 'clear';
  });

  void _scaleText() => setState(() {
    _scale = 1.5;
    _phase = 'scaled';
  });

  void _useDarkAppearance() => setState(() {
    _dark = true;
    _phase = 'dark';
  });

  void _checkRestoration() => setState(() => _phase = 'restored');

  void _remove() => setState(() {
    _present = false;
    _phase = 'removed';
  });

  void _finish() => setState(() => _phase = 'complete');

  @override
  Widget build(BuildContext context) => Theme(
    data: ThemeData(brightness: _dark ? Brightness.dark : Brightness.light),
    child: Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(
                height: 30,
                child: Text('Natively TextButton demo'),
              ),

              SizedBox(
                height: 30,
                child: Text('Old: $_oldCalls / New: $_newCalls'),
              ),

              SizedBox(height: 30, child: Text('TextButton phase: $_phase')),

              SizedBox(
                height: 90,
                child: _present
                    ? _ProjectedAction(
                        title: _title,
                        font: _font,
                        scale: _scale,
                        foreground: _foreground,
                        onPressed: _enabled
                            ? (_latest ? _newPressed : _oldPressed)
                            : null,
                      )
                    : const SizedBox.shrink(),
              ),

              _Control(label: 'Disable', onPressed: _disable),

              _Control(label: 'Enable latest', onPressed: _enableLatest),

              _Control(label: 'Change title', onPressed: _changeTitle),

              _Control(label: 'Change font', onPressed: _changeFont),

              _Control(label: 'Red foreground', onPressed: _useRedForeground),

              _Control(label: 'Clear foreground', onPressed: _clearForeground),

              _Control(label: 'Scale text', onPressed: _scaleText),

              _Control(label: 'Dark appearance', onPressed: _useDarkAppearance),

              _Control(
                label: 'Open page',
                onPressed: () {
                  setState(() => _phase = 'covered');
                  Navigator.of(context).pushPath('/covered');
                },
              ),

              _Control(label: 'Restore check', onPressed: _checkRestoration),

              _Control(label: 'Remove', onPressed: _remove),

              _Control(label: 'Finish', onPressed: _finish),
            ],
          ),
        ),
      ),
    ),
  );
}

class _ProjectedAction extends StatelessWidget {
  const _ProjectedAction({
    required this.title,
    required this.font,
    required this.scale,
    required this.foreground,
    required this.onPressed,
  });

  final String title;
  final double font;
  final double scale;
  final Color? foreground;
  final void Function()? onPressed;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaleFactor: scale),
    child: Center(
      child: TextButton(
        key: const ValueKey('projected-action'),
        onPressed: onPressed,
        child: Text(
          title,
          key: const ValueKey('projected-title'),
          semanticsLabel: 'Projected action',
          style: TextStyle(fontSize: font, color: foreground),
        ),
      ),
    ),
  );
}
