import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _StaticBarPage()));

/// A wrapped bar deliberately exercises the Dart-owned static slot, not the
/// collapsing envelope. Kept separate from the owner's scrolling example.
class _StaticBarPage extends StatefulWidget {
  const _StaticBarPage();

  @override
  State<_StaticBarPage> createState() => _StaticBarPageState();
}

class _StaticBarPageState extends State<_StaticBarPage> {
  bool _large = false;
  bool _standard = false;
  bool _explicitHeight = false;
  bool _changed = false;
  bool _rtl = false;
  bool _narrow = false;
  int _leading = 0;
  int _action = 0;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
    child: Center(
      child: SizedBox(
        width: _narrow ? 260 : 600,
        child: Scaffold(
          appBar: Padding(
            padding: EdgeInsets.zero,
            child: AppBar(
              toolbarHeight: _standard && _explicitHeight ? 87 : null,
              titleSize: _standard
                  ? AppBarTitleSize.standard
                  : _large
                  ? AppBarTitleSize.large
                  : AppBarTitleSize.medium,
              title: Text(
                _changed ? 'Changed static title' : 'Static Documents',
                style: _changed
                    ? const TextStyle(fontSize: 30, fontWeight: FontWeight.w700)
                    : null,
              ),
              leading: TextButton(
                key: const ValueKey('static-leading'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(70, 40),
                  maximumSize: const Size(90, 60),
                  fixedSize: const Size(120, 50),
                ),
                onPressed: () => setState(() => _leading++),
                child: const Text('Lead'),
              ),
              actions: [
                TextButton(
                  key: const ValueKey('static-action'),
                  onPressed: _changed
                      ? () => setState(() => _action += 10)
                      : () => setState(() => _action++),
                  child: const Text('Save'),
                ),
              ],
            ),
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Static callbacks: $_leading / $_action'),
              TextButton(
                onPressed: () => setState(() => _standard = !_standard),
                child: const Text('Static standard'),
              ),
              TextButton(
                onPressed: () =>
                    setState(() => _explicitHeight = !_explicitHeight),
                child: const Text('Static explicit height'),
              ),
              TextButton(
                onPressed: () => setState(() => _large = !_large),
                child: const Text('Static size'),
              ),
              TextButton(
                onPressed: () => setState(() => _changed = !_changed),
                child: const Text('Static title style'),
              ),
              TextButton(
                onPressed: () => setState(() => _rtl = !_rtl),
                child: const Text('Static direction'),
              ),
              TextButton(
                onPressed: () => setState(() => _narrow = !_narrow),
                child: const Text('Static width'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
