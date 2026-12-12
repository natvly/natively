import 'dart:async';

import 'package:natively/natively.dart';

void main() => runApp(const _ButtonDemo());

class _ButtonDemo extends StatefulWidget {
  const _ButtonDemo();

  @override
  State<_ButtonDemo> createState() => _ButtonDemoState();
}

class _ButtonDemoState extends State<_ButtonDemo> {
  late final Router _router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute(
        path: '/',
        builder: (_, _) => const _ButtonScreen(),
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

class _ButtonScreen extends StatefulWidget {
  const _ButtonScreen();

  @override
  State<_ButtonScreen> createState() => _ButtonScreenState();
}

class _ButtonScreenState extends State<_ButtonScreen> {
  bool _enabled = true;
  bool _updatedCallback = false;
  bool _present = true;
  String _label = 'Save';
  String _phase = 'ready';
  int _oldCalls = 0;
  int _newCalls = 0;

  Timer? _heldUpdate;

  void _oldPressed() => setState(() {
    _oldCalls++;
    _phase = 'old-tap';
  });

  void _newPressed() => setState(() {
    _newCalls++;
    _phase = 'new-tap-$_newCalls';
  });

  void _toggleLabel() => setState(() {
    _label = _label == 'Save' ? 'Saved' : 'Save';
    _phase = 'renamed';
  });

  void _updateDuringHold() {
    _heldUpdate?.cancel();
    setState(() => _phase = 'hold-armed');
    _heldUpdate = Timer(const Duration(seconds: 2), () {
      if (!mounted) return;
      setState(() {
        _label = _label == 'Save' ? 'Saved' : 'Save';
        _phase = 'held-update';
      });
    });
  }

  @override
  void dispose() {
    _heldUpdate?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 30, child: Text('Natively Button demo')),
            SizedBox(
              height: 30,
              child: Text('Old: $_oldCalls / New: $_newCalls'),
            ),
            SizedBox(height: 30, child: Text('Button phase: $_phase')),
            SizedBox(
              height: 72,
              child: _present
                  ? Button(
                      key: const ValueKey('save-button'),
                      label: _label,
                      onPressed: _enabled
                          ? (_updatedCallback ? _newPressed : _oldPressed)
                          : null,
                    )
                  : const SizedBox.shrink(),
            ),
            _Control(
              label: 'Disable',
              onPressed: () => setState(() {
                _enabled = false;
                _phase = 'disabled';
              }),
            ),
            _Control(
              label: 'Enable latest',
              onPressed: () => setState(() {
                _enabled = true;
                _updatedCallback = true;
                _phase = 'reenabled';
              }),
            ),
            _Control(label: 'Change label', onPressed: _toggleLabel),
            _Control(
              label: 'Replace callback',
              onPressed: () => setState(() {
                _updatedCallback = true;
                _phase = 'callback-updated';
              }),
            ),
            _Control(label: 'Update during hold', onPressed: _updateDuringHold),
            _Control(
              label: 'Open page',
              onPressed: () {
                setState(() => _phase = 'covered');
                Navigator.of(context).pushPath('/covered');
              },
            ),
            _Control(
              label: 'Restore check',
              onPressed: () => setState(() => _phase = 'restored'),
            ),
            _Control(
              label: 'Remove',
              onPressed: () => setState(() {
                _present = false;
                _phase = 'removed';
              }),
            ),
            _Control(
              label: 'Finish',
              onPressed: () => setState(() => _phase = 'complete'),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Control extends StatelessWidget {
  const _Control({required this.label, required this.onPressed});

  final String label;
  final void Function() onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 56,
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
          const SizedBox(height: 40, child: Text('Button covered page')),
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
