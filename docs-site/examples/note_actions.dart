import 'dart:async';

import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: NoteActionsPage()));
}

class NoteActionsPage extends StatefulWidget {
  const NoteActionsPage({super.key});

  @override
  State<NoteActionsPage> createState() => _NoteActionsPageState();
}

class _NoteActionsPageState extends State<NoteActionsPage> {
  bool _saving = false;
  String _status = 'Ready to save.';

  Future<void> _save() async {
    setState(() => _saving = true);

    await Future<void>.delayed(const Duration(seconds: 1));
    if (!mounted) return;

    setState(() {
      _saving = false;
      _status = 'Note saved.';
    });
  }

  void _archive() => setState(() => _status = 'Note archived.');

  @override
  Widget build(BuildContext context) {
    final void Function()? archive = _saving ? null : _archive;
    final Widget archiveAction = MenuAnchor.isSupported(context)
        ? MenuAnchor(
            menuChildren: [
              MenuItemButton(onPressed: archive, child: const Text('Archive')),
            ],
            builder: (context, controller, child) {
              return IconButton(
                tooltip: 'Note actions',
                onPressed: controller.open,

                icon: const Icon.adaptive(
                  material: Icons.more_horiz,
                  sfSymbol: SFSymbols.ellipsis,
                ),
              );
            },
          )
        : TextButton(onPressed: archive, child: const Text('Archive'));

    return Scaffold(
      appBar: AppBar(title: const Text('Note'), actions: [archiveAction]),

      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,

            children: [
              Text(_saving ? 'Saving note…' : _status),

              if (_saving) const CircularProgressIndicator(),

              TextButton(
                onPressed: _saving ? null : _save,

                child: const Text('Save note'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
