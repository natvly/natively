import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _IconMetricsPage()));

/// Dedicated JNI fixture; the owner's scrolling example is not modified.
class _IconMetricsPage extends StatefulWidget {
  const _IconMetricsPage();

  @override
  State<_IconMetricsPage> createState() => _IconMetricsPageState();
}

class _IconMetricsPageState extends State<_IconMetricsPage> {
  int _mode = 0;
  int _calls = 0;
  bool _enabled = true;

  @override
  Widget build(BuildContext context) {
    final TextStyle? typography = switch (_mode) {
      1 => const TextStyle(fontWeight: FontWeight.w400),
      2 => const TextStyle(fontWeight: FontWeight.w700),
      3 => const TextStyle(fontSize: 19),
      _ => null,
    };
    final style = TextButton.styleFrom(textStyle: typography);
    final double? iconSize = switch (_mode) {
      1 => 30,
      2 => 36,
      _ => null,
    };
    final void Function()? callback = _enabled
        ? () => setState(() => _calls += _mode == 2 ? 10 : 1)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Native icon metrics'),
        leading: TextButton.icon(
          key: const ValueKey('type-leading'),
          style: style,
          onPressed: callback,
          icon: Icon.adaptive(
            material: Icons.add,
            sfSymbol: SFSymbols.plus,
            size: iconSize,
          ),
          label: const Text('Lead'),
        ),
        actions: [
          TextButton.icon(
            key: const ValueKey('type-action'),
            style: style,
            onPressed: callback,
            icon: Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
              size: iconSize,
            ),
            label: const Text('Save'),
          ),
        ],
      ),
      body: Column(
        children: [
          Text('IconMetrics mode $_mode calls $_calls'),
          TextButton.icon(
            key: const ValueKey('type-body'),
            style: style,
            onPressed: callback,
            icon: Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
              size: iconSize,
            ),
            label: const Text('Continue'),
          ),
          TextButton(
            onPressed: () => setState(() => _mode = (_mode + 1) % 4),
            child: const Text('Next icon metrics'),
          ),
          TextButton(
            onPressed: () => setState(() => _enabled = !_enabled),
            child: const Text('Toggle icon metrics enabled'),
          ),
        ],
      ),
    );
  }
}
