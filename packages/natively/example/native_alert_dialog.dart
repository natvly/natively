import 'dart:async';

import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: _AlertExample()));
}

enum _DraftChoice { keepEditing, remindLater, discard }

class _AlertExample extends StatefulWidget {
  const _AlertExample();

  @override
  State<_AlertExample> createState() => _AlertExampleState();
}

class _AlertExampleState extends State<_AlertExample> {
  String _outcome = 'No dialog opened';

  Future<void> _chooseDraftAction({required bool allowReminder}) async {
    final result = await showDialog<_DraftChoice>(
      context: context,

      builder: (_) => AlertDialog<_DraftChoice>(
        title: const Text('Discard draft?'),
        content: const Text('You can keep editing or discard your changes.'),
        actions: [
          const AlertDialogAction(
            result: _DraftChoice.keepEditing,
            style: AlertDialogActionStyle.cancel,
            child: Text('Keep editing'),
          ),

          AlertDialogAction(
            result: _DraftChoice.remindLater,
            enabled: allowReminder,
            iosPreferred: allowReminder,
            androidButton: AndroidAlertDialogButton.neutral,
            child: const Text('Remind me later'),
          ),

          const AlertDialogAction(
            result: _DraftChoice.discard,
            style: AlertDialogActionStyle.destructive,
            androidButton: AndroidAlertDialogButton.positive,
            child: Text('Discard'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    setState(() {
      _outcome = switch (result) {
        _DraftChoice.keepEditing => 'Keep editing',
        _DraftChoice.remindLater => 'Remind me later',
        _DraftChoice.discard => 'Discard chosen',
        null => 'Dismissed without choosing',
      };
    });
  }

  Future<void> _waitWithoutButtons() async {
    final navigator = Navigator.of(context, rootNavigator: true);
    final closed = showDialog<bool>(
      context: context,
      barrierDismissible: false,

      builder: (_) =>
          const AlertDialog<bool>(content: Text('Checking the draft…')),
    );

    // Simulate work completing. In an app this can be the work's completion.
    final completion = Timer(const Duration(seconds: 2), () {
      if (mounted && navigator.canPop()) navigator.pop<bool>(true);
    });

    try {
      final result = await closed;
      if (!mounted) return;
      setState(() {
        _outcome = result == true ? 'Draft checked' : 'Check dialog closed';
      });
    } on UnsupportedError {
      if (!mounted) return;
      setState(
        () => _outcome = 'Rebuild the host to show alerts without buttons',
      );
    } finally {
      completion.cancel();
    }
  }

  @override
  Widget build(BuildContext context) {
    final supported = AlertDialog.isSupported(context);
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,

          children: [
            Text(supported ? _outcome : 'A native alert host is required'),

            TextButton(
              onPressed: supported
                  ? () => _chooseDraftAction(allowReminder: true)
                  : null,
              child: const Text('Choose draft action'),
            ),

            TextButton(
              onPressed: supported
                  ? () => _chooseDraftAction(allowReminder: false)
                  : null,
              child: const Text('Open with reminder disabled'),
            ),

            TextButton(
              onPressed: supported ? _waitWithoutButtons : null,
              child: const Text('Check draft without buttons'),
            ),
          ],
        ),
      ),
    );
  }
}
