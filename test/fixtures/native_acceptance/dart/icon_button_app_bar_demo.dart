// Acceptance fixture, not a developer example. Native tests depend on its
// labels, keys and interaction controls. See app_bar_example.dart for app code.
import 'dart:async';
import 'dart:io';

import 'package:natively/natively.dart';

// Run with: natively run -t lib/icon_button_app_bar_demo.dart
void main() => runApp(const _IconApp());

class _IconApp extends StatefulWidget {
  const _IconApp();

  @override
  State<_IconApp> createState() => _IconAppState();
}

class _IconAppState extends State<_IconApp> {
  late final Router _router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute(
        path: '/',
        builder: (_, _) => const _IconPage(),
        routes: [
          NativeRoute(
            path: 'page',
            builder: (_, _) => const _IconPage(detail: true),
          ),
          NativeRoute(
            path: 'plain',
            builder: (_, _) => const _IconPage(detail: true, chrome: false),
          ),
          NativeRoute(
            path: 'sheet',
            presentation: const NavigationPresentation.sheet(),
            builder: (_, _) => const _IconPage(sheet: true),
          ),
        ],
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => NativeApp.router(router: _router);
}

class _IconPage extends StatefulWidget {
  const _IconPage({
    this.sheet = false,
    this.detail = false,
    this.chrome = true,
  });

  final bool sheet;
  final bool detail;
  final bool chrome;

  @override
  State<_IconPage> createState() => _IconPageState();
}

class _IconPageState extends State<_IconPage> {
  final _focus = FocusNode();
  Timer? _contactUpdate;

  int _taps = 0;
  int _longPresses = 0;
  int _rebuilds = 0;
  int _callbackVersion = 1;
  int _lastCallback = 0;

  // UIKit's floating chrome is demonstrated over actual scrolling content.
  // The toggle also verifies Scaffold's separately admitted non-extended body.
  bool _behind = Platform.isIOS;
  bool _reordered = false;
  bool _enabled = true;
  bool _selected = false;
  bool _red = false;
  bool _rtl = false;
  bool _removeAction = false;

  void _activate() => setState(() {
    _taps++;
    _lastCallback = _callbackVersion;
  });

  void _armContactUpdate() {
    _contactUpdate?.cancel();
    _contactUpdate = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _red = !_red);
    });
  }

  @override
  void dispose() {
    _contactUpdate?.cancel();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final actions = <Widget>[
      IconButton(
        key: const ValueKey('save-action'),
        icon: const Icon.adaptive(
          material: Icons.save,
          sfSymbol: SFSymbols.squareAndArrowDown,
        ),
        selectedIcon: const Icon.adaptive(
          material: Icons.check,
          sfSymbol: SFSymbols.checkmark,
        ),
        tooltip: 'Save action',
        color: _red ? Colors.red : null,
        isSelected: _selected,
        onPressed: _enabled ? _activate : null,
      ),
      const IconButton(
        key: ValueKey('check-action'),
        icon: Icon.adaptive(
          material: Icons.check,
          sfSymbol: SFSymbols.checkmark,
        ),
        tooltip: 'Check action',
        onPressed: null,
      ),
      if (!_removeAction)
        IconButton(
          key: const ValueKey('back-action'),
          icon: const Icon.adaptive(
            material: Icons.arrow_back,
            sfSymbol: SFSymbols.arrowBackward,
          ),
          tooltip: 'Back action',
          onPressed: _activate,
        ),
    ];
    if (_reordered) actions.add(actions.removeAt(0));

    return Directionality(
      textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        extendBodyBehindAppBar: _behind,
        appBar: widget.chrome && (!widget.sheet || !Platform.isIOS)
            ? AppBar(
                title: Text(
                  widget.sheet
                      ? 'Icon sheet'
                      : widget.detail
                      ? 'Detail actions'
                      : 'Native actions',
                  key: const ValueKey('bar-title'),
                ),
                actions: actions,
              )
            : null,

        // Horizontal spacing and landscape cut-outs; vertical insets stay with
        // the list (null padding consumes them when the body is extended).
        body: SafeArea(
          top: false,
          child: ListView(
            // Keep the original Android controls mounted while scrolling to
            // Open sheet so the identity check isolates sheet presentation.
            cacheExtent: Platform.isAndroid && !widget.sheet && !widget.detail
                ? MediaQuery.sizeOf(context).height
                : null,
            padding: .symmetric(vertical: _behind ? 0 : 16, horizontal: 20),
            children: [
              Text(
                widget.sheet
                    ? Platform.isIOS
                          ? 'Bare sheet'
                          : 'Icon sheet'
                    : widget.detail
                    ? 'Detail body'
                    : 'IconButton and AppBar',
                style: const TextStyle(fontSize: 24),
              ),
              Text(
                'Taps: $_taps / long: $_longPresses / callback: $_lastCallback',
              ),
              Text('Rebuilds: $_rebuilds'),
              const SizedBox(height: 16),
              _IconProfiles(
                enabled: _enabled,
                selected: _selected,
                red: _red,
                focus: _focus,
                onPressed: _activate,
                onLongPress: () => setState(() => _longPresses++),
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: () => setState(() => _reordered = !_reordered),
                child: const Text('Reorder actions'),
              ),
              TextButton(
                onPressed: () => setState(() => _callbackVersion++),
                child: const Text('Replace callback'),
              ),
              TextButton(
                onPressed: () => setState(() => _rebuilds++),
                child: const Text('Rebuild parent'),
              ),
              TextButton(
                onPressed: () => setState(() => _selected = !_selected),
                child: const Text('Toggle selection'),
              ),
              TextButton(
                onPressed: () => setState(() => _enabled = !_enabled),
                child: const Text('Toggle enabled'),
              ),
              TextButton(
                onPressed: () => setState(() => _red = !_red),
                child: const Text('Change tint'),
              ),
              TextButton(
                onPressed: _armContactUpdate,
                child: const Text('Update during hold'),
              ),
              TextButton(
                onPressed: _focus.requestFocus,
                child: const Text('Focus standard'),
              ),
              TextButton(
                onPressed: () => setState(() => _rtl = !_rtl),
                child: const Text('Change direction'),
              ),
              TextButton(
                onPressed: () => setState(() => _removeAction = !_removeAction),
                child: const Text('Remove action'),
              ),
              TextButton(
                onPressed: () {
                  if (widget.sheet) {
                    Navigator.of(context).pop();
                  } else {
                    Navigator.of(context).pushPath('/sheet');
                  }
                },
                child: Text(widget.sheet ? 'Dismiss sheet' : 'Open sheet'),
              ),
              if (!widget.sheet) ...[
                TextButton(
                  onPressed: () => setState(() => _behind = !_behind),
                  child: Text(_behind ? 'Behind: on' : 'Behind: off'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pushPath('/page'),
                  child: const Text('Push AppBar page'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pushPath('/plain'),
                  child: const Text('Push no-chrome page'),
                ),
                if (widget.detail)
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Return page'),
                  ),
              ],
              const SizedBox(height: 400),
              const Text('Scroll destination'),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconProfiles extends StatelessWidget {
  const _IconProfiles({
    required this.enabled,
    required this.selected,
    required this.red,
    required this.focus,
    required this.onPressed,
    required this.onLongPress,
  });

  final bool enabled;
  final bool selected;
  final bool red;
  final FocusNode focus;
  final void Function() onPressed;
  final void Function() onLongPress;

  @override
  Widget build(BuildContext context) {
    final style = red
        ? IconButton.styleFrom(foregroundColor: Colors.red)
        : null;
    final callback = enabled ? onPressed : null;

    return Row(
      mainAxisAlignment: .center,
      spacing: 10,
      children: [
        IconButton(
          key: const ValueKey('standard'),
          icon: const Icon.adaptive(
            material: Icons.save,
            sfSymbol: SFSymbols.squareAndArrowDown,
          ),
          selectedIcon: const Icon.adaptive(
            sfSymbol: SFSymbols.checkmark,
            material: Icons.check,
          ),
          tooltip: 'Standard icon',
          style: style,
          isSelected: selected,
          focusNode: focus,
          onPressed: callback,
          onLongPress: onLongPress,
        ),

        IconButton.filled(
          key: const ValueKey('filled'),
          icon: const Icon.adaptive(
            material: Icons.save,
            sfSymbol: SFSymbols.squareAndArrowDown,
          ),
          tooltip: 'Filled icon',
          style: style,
          onPressed: callback,
        ),

        IconButton.filledTonal(
          key: const ValueKey('tonal'),
          icon: const Icon.adaptive(
            material: Icons.save,
            sfSymbol: SFSymbols.squareAndArrowDown,
          ),
          tooltip: 'Tonal icon',
          style: style,
          onPressed: callback,
        ),

        IconButton.outlined(
          ios: const IOSButtonStyle(controlSize: .large),
          key: const ValueKey('outlined'),
          icon: const Icon.adaptive(
            sfSymbol: SFSymbols.squareAndArrowDown,
            material: Icons.save,
            size: 40,
          ),
          tooltip: 'Outlined icon',
          style: style,
          onPressed: callback,
        ),
      ],
    );
  }
}
