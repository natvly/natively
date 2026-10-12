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

  bool _enabled = true;
  bool _emphasized = false;

  void _save() => setState(() => _saves++);

  void _tap() => setState(() => _taps++);

  void _longPress() => setState(() => _longPresses++);

  void _toggleEnabled() => setState(() => _enabled = !_enabled);

  void _toggleStyle() => setState(() => _emphasized = !_emphasized);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const Text('TextButton examples', style: TextStyle(fontSize: 26)),

          const SizedBox(height: 8),

          const Text(
            'Native text buttons, with the platform’s press feedback.',
          ),

          const SizedBox(height: 24),

          _BasicButtons(
            saves: _saves,
            enabled: _enabled,
            onSave: _save,
            onToggleEnabled: _toggleEnabled,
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
    ),
  );
}

class _BasicButtons extends StatelessWidget {
  const _BasicButtons({
    required this.saves,
    required this.enabled,
    required this.onSave,
    required this.onToggleEnabled,
  });

  final int saves;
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

      TextButton(onPressed: enabled ? onSave : null, child: const Text('Save')),

      // With no eligible callback, the native control is disabled.
      const TextButton(onPressed: null, child: Text('Unavailable')),

      TextButton(
        onPressed: onToggleEnabled,
        child: Text(enabled ? 'Disable Save' : 'Enable Save'),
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
