import 'dart:async';

import 'package:natively/natively.dart';

// Run with: natively run -t lib/text_button_demo.dart
// Native acceptance orchestration lives in text_button_acceptance.dart.
void main() => runApp(const NativeApp(home: _TextButtonPage()));

class _TextButtonPage extends StatefulWidget {
  const _TextButtonPage();

  @override
  State<_TextButtonPage> createState() => _TextButtonPageState();
}

class _TextButtonPageState extends State<_TextButtonPage> {
  int _saves = 0;
  int _taps = 0;
  int _longPresses = 0;
  int _rebuilds = 0;

  String _saveLabel = 'Save';
  bool _redSave = false;
  Timer? _heldUpdate;

  bool _enabled = true;
  bool _emphasized = false;

  void _save() => setState(() => _saves++);

  void _tap() => setState(() => _taps++);

  void _longPress() => setState(() => _longPresses++);

  void _toggleEnabled() => setState(() => _enabled = !_enabled);

  void _toggleStyle() => setState(() => _emphasized = !_emphasized);

  void _rebuild() => setState(() => _rebuilds++);

  void _changeLabel() => setState(() {
    _saveLabel = _saveLabel == 'Save' ? 'Saved' : 'Save';
  });

  void _changeForeground() => setState(() => _redSave = !_redSave);

  void _updateDuringHold() {
    _heldUpdate?.cancel();
    _heldUpdate = Timer(const Duration(seconds: 2), () {
      if (mounted) {
        setState(() {
          _redSave = !_redSave;
          _rebuilds++;
        });
      }
    });
  }

  @override
  void dispose() {
    _heldUpdate?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ListView(
      padding: const EdgeInsets.all(
        24,
      ).copyWith(top: MediaQuery.paddingOf(context).top),

      children: [
        const Text('TextButton examples', style: TextStyle(fontSize: 26)),

        const SizedBox(height: 8),

        const Text('Native text buttons, with the platform’s press feedback.'),

        const SizedBox(height: 24),

        const _NativeContentButtons(),

        const SizedBox(height: 24),

        _BasicButtons(
          saves: _saves,
          label: _saveLabel,
          red: _redSave,
          enabled: _enabled,
          onSave: _save,
          onToggleEnabled: _toggleEnabled,
        ),

        _UpdateButtons(
          rebuilds: _rebuilds,
          onRebuild: _rebuild,
          onChangeLabel: _changeLabel,
          onChangeForeground: _changeForeground,
          onUpdateDuringHold: _updateDuringHold,
        ),

        const SizedBox(height: 28),

        _StyledButtons(
          emphasized: _emphasized,
          onSave: _save,
          onToggleStyle: _toggleStyle,
        ),

        const SizedBox(height: 28),

        _CallbackButtons(
          taps: _taps,
          longPresses: _longPresses,
          onTap: _tap,
          onLongPress: _longPress,
        ),

        const SizedBox(height: 28),

        _NaturalSizeButtons(onPressed: _save),
      ],
    ),
  );
}

class _BasicButtons extends StatelessWidget {
  const _BasicButtons({
    required this.saves,
    required this.label,
    required this.red,
    required this.enabled,
    required this.onSave,
    required this.onToggleEnabled,
  });

  final int saves;
  final String label;
  final bool red;
  final bool enabled;
  final void Function() onSave;
  final void Function() onToggleEnabled;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Basic and disabled', style: TextStyle(fontSize: 20)),

      const SizedBox(height: 8),

      Text('Saved $saves times'),

      TextButton(
        onPressed: enabled ? onSave : null,
        style: red ? TextButton.styleFrom(foregroundColor: Colors.red) : null,
        child: Text(label),
      ),

      // With no eligible callback, the native control is disabled.
      const TextButton(onPressed: null, child: Text('Unavailable')),

      TextButton(
        onPressed: onToggleEnabled,
        child: Text(enabled ? 'Disable Save' : 'Enable Save'),
      ),
    ],
  );
}

class _UpdateButtons extends StatelessWidget {
  const _UpdateButtons({
    required this.rebuilds,
    required this.onRebuild,
    required this.onChangeLabel,
    required this.onChangeForeground,
    required this.onUpdateDuringHold,
  });

  final int rebuilds;
  final void Function() onRebuild;
  final void Function() onChangeLabel;
  final void Function() onChangeForeground;
  final void Function() onUpdateDuringHold;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Parent rebuilds: $rebuilds'),
      TextButton(onPressed: onRebuild, child: const Text('Rebuild unchanged')),
      TextButton(
        onPressed: onChangeLabel,
        child: const Text('Change Save label'),
      ),
      TextButton(
        onPressed: onChangeForeground,
        child: const Text('Change Save foreground'),
      ),
      TextButton(
        onPressed: onUpdateDuringHold,
        child: const Text('Update while held'),
      ),
    ],
  );
}

class _StyledButtons extends StatelessWidget {
  const _StyledButtons({
    required this.emphasized,
    required this.onSave,
    required this.onToggleStyle,
  });

  final bool emphasized;
  final void Function() onSave;
  final void Function() onToggleStyle;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Styling with styleFrom', style: TextStyle(fontSize: 20)),

      const SizedBox(height: 8),

      const Text('Change foreground, font size and native content padding.'),

      TextButton(
        onPressed: onSave,
        style: TextButton.styleFrom(
          foregroundColor: emphasized ? Colors.red : const Color(0xff6750a4),
          textStyle: TextStyle(fontSize: emphasized ? 22 : 18),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
        child: const Text('Save changes'),
      ),

      TextButton(
        onPressed: onToggleStyle,
        child: Text(emphasized ? 'Restore style' : 'Change style'),
      ),
    ],
  );
}

class _CallbackButtons extends StatelessWidget {
  const _CallbackButtons({
    required this.taps,
    required this.longPresses,
    required this.onTap,
    required this.onLongPress,
  });

  final int taps;
  final int longPresses;
  final void Function() onTap;
  final void Function() onLongPress;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Tap and long press', style: TextStyle(fontSize: 20)),

      const SizedBox(height: 8),

      Text('Taps: $taps / Long presses: $longPresses'),

      TextButton(
        onPressed: onTap,
        onLongPress: onLongPress,
        child: const Text('Tap or hold'),
      ),

      // A long-press callback alone also enables the button.
      TextButton(
        onPressed: null,
        onLongPress: onLongPress,
        child: const Text('Hold only'),
      ),
    ],
  );
}

class _NaturalSizeButtons extends StatelessWidget {
  const _NaturalSizeButtons({required this.onPressed});

  final void Function() onPressed;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Natural sizing', style: TextStyle(fontSize: 20)),

      const SizedBox(height: 8),

      const Text('The label and native padding determine each button’s size.'),

      const SizedBox(height: 8),

      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(onPressed: onPressed, child: const Text('OK')),

          const SizedBox(width: 16),

          TextButton(onPressed: onPressed, child: const Text('Save document')),
        ],
      ),
    ],
  );
}

/// Native title/image content: the label and glyph share the real button feedback.
class _NativeContentButtons extends StatefulWidget {
  const _NativeContentButtons();

  @override
  State<_NativeContentButtons> createState() => _NativeContentButtonsState();
}

class _NativeContentButtonsState extends State<_NativeContentButtons> {
  final _states = WidgetStatesController();
  final _focus = FocusNode();

  int _saves = 0;
  int _longPresses = 0;
  bool _enabled = true;
  bool _rtl = false;
  bool _red = false;
  bool _icon = true;
  bool _rich = true;
  bool _outline = false;
  bool _updateOnContact = false;
  bool _shown = true;

  void _save() => setState(() => _saves++);

  void _longPress() => setState(() => _longPresses++);

  void _contactChanged() {
    if (_updateOnContact && _states.value.contains(WidgetState.pressed)) {
      setState(() {
        _updateOnContact = false;
        _red = !_red;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _states.addListener(_contactChanged);
  }

  @override
  void dispose() {
    _states.removeListener(_contactChanged);
    _states.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text('Native title and icon', style: TextStyle(fontSize: 20)),

      Text('Native content saves: $_saves / long: $_longPresses'),
      Text(
        'Content: ${_enabled ? "enabled" : "disabled"} / ${_rtl ? "rtl" : "ltr"} / ${_red ? "red" : "default"} / ${_icon ? "icon" : "plain"} / ${_rich ? "rich" : "text"}',
      ),

      if (_shown)
        Directionality(
          textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
          child: TextButton.icon(
            key: const ValueKey('native-content-save'),
            onPressed: _enabled ? _save : null,
            onLongPress: _enabled ? _longPress : null,
            focusNode: _focus,
            statesController: _states,
            style: TextButton.styleFrom(
              foregroundColor: _red ? Colors.red : null,
              iconSize: 24,
              textStyle: const TextStyle(fontSize: 18),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              side: _outline
                  ? const BorderSide(color: Colors.blue, width: 2)
                  : BorderSide.none,
              shape: const RoundedRectangleBorder(
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
            ),
            icon: _icon
                ? const Icon.adaptive(
                    material: Icons.save,
                    sfSymbol: SFSymbols.squareAndArrowDown,
                  )
                : null,
            label: _rich
                ? Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: _saves == 0 ? 'Save ' : 'Saved '),
                        const TextSpan(
                          text: 'document',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    semanticsLabel: 'Native content action',
                  )
                : Text(
                    _saves == 0 ? 'Save document' : 'Saved document',
                    semanticsLabel: 'Native content action',
                  ),
          ),
        ),

      TextButton(
        onPressed: () => setState(() => _rtl = !_rtl),
        child: const Text('Content direction'),
      ),
      TextButton(
        onPressed: () => setState(() => _red = !_red),
        child: const Text('Content foreground'),
      ),
      TextButton(
        onPressed: () => setState(() => _enabled = !_enabled),
        child: const Text('Content enabled'),
      ),
      TextButton(
        onPressed: () => setState(() => _icon = !_icon),
        child: const Text('Content icon'),
      ),
      TextButton(
        onPressed: () => setState(() => _rich = !_rich),
        child: const Text('Content rich title'),
      ),
      TextButton(
        onPressed: () => setState(() => _outline = !_outline),
        child: const Text('Content outline'),
      ),
      TextButton(
        onPressed: () => setState(() => _updateOnContact = true),
        child: const Text('Content update during contact'),
      ),
      TextButton(
        onPressed: _focus.requestFocus,
        child: const Text('Content focus'),
      ),
      TextButton(
        onPressed: () => setState(() => _shown = !_shown),
        child: Text(
          _shown ? 'Remove content action' : 'Restore content action',
        ),
      ),
    ],
  );
}
