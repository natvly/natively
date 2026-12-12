import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: _DraftActions()));
}

class _DraftActions extends StatefulWidget {
  const _DraftActions();

  @override
  State<_DraftActions> createState() => _DraftActionsState();
}

class _DraftActionsState extends State<_DraftActions> {
  String _status = 'Draft ready';
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              Text(_status),

              FilledButton.icon(
                onPressed: _saved
                    ? null
                    : () => setState(() {
                        _saved = true;
                        _status = 'Draft saved';
                      }),

                icon: const Icon.adaptive(
                  material: Icons.check,
                  sfSymbol: SFSymbols.checkmark,
                ),
                label: const Text('Save draft'),
              ),

              FilledButton.tonal(
                onPressed: () => setState(() => _status = 'Preview ready'),

                child: const Text('Preview'),
              ),

              OutlinedButton(
                onPressed: () => setState(() {
                  _saved = false;
                  _status = 'Draft ready';
                }),

                child: const Text('Reset'),
              ),

              ElevatedButton(
                onPressed: () => setState(() => _status = 'Continue editing'),

                child: const Text('Edit draft'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
