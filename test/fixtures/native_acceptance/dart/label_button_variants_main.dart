import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _LabelButtonsPage()));

class _LabelButtonsPage extends StatefulWidget {
  const _LabelButtonsPage();

  @override
  State<_LabelButtonsPage> createState() => _LabelButtonsPageState();
}

class _LabelButtonsPageState extends State<_LabelButtonsPage> {
  int _activations = 0;
  bool _enabled = true;
  bool _dark = false;
  bool _tonalFirst = false;

  void _activate() => setState(() => _activations++);

  @override
  Widget build(BuildContext context) {
    final action = _enabled ? _activate : null;
    final foreground = _dark
        ? const Color(0xfff5f5f5)
        : const Color(0xff181818);
    const icon = Icon.adaptive(material: Icons.add, sfSymbol: SFSymbols.plus);

    return Theme(
      data: ThemeData(brightness: _dark ? Brightness.dark : Brightness.light),

      child: Scaffold(
        backgroundColor: _dark
            ? const Color(0xff1c1c1e)
            : const Color(0xffffffff),

        body: SafeArea(
          child: Column(
            children: [
              Text(
                'Activations $_activations',
                style: TextStyle(color: foreground),
              ),

              Text(
                _dark ? 'Appearance dark' : 'Appearance light',
                style: TextStyle(color: foreground),
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,

                children: [
                  _tonalFirst
                      ? FilledButton.tonal(
                          key: const ValueKey('variant-update'),
                          onPressed: action,

                          child: const Text('Filled'),
                        )
                      : FilledButton(
                          key: const ValueKey('variant-update'),
                          onPressed: action,

                          child: const Text('Filled'),
                        ),

                  FilledButton.icon(
                    onPressed: action,

                    icon: icon,
                    label: const Text('Filled icon'),
                  ),
                ],
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,

                children: [
                  FilledButton.tonal(
                    onPressed: action,
                    child: const Text('Tonal'),
                  ),

                  FilledButton.tonalIcon(
                    onPressed: action,

                    icon: icon,
                    label: const Text('Tonal icon'),
                  ),
                ],
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,

                children: [
                  OutlinedButton(
                    onPressed: action,
                    child: const Text('Outlined'),
                  ),

                  OutlinedButton.icon(
                    onPressed: action,
                    iconAlignment: IconAlignment.end,

                    icon: icon,
                    label: const Text('Outlined icon'),
                  ),
                ],
              ),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,

                children: [
                  ElevatedButton(
                    onPressed: action,
                    child: const Text('Elevated'),
                  ),

                  ElevatedButton.icon(
                    onPressed: action,

                    icon: icon,
                    label: const Text('Elevated icon'),
                  ),
                ],
              ),

              TextButton(
                onPressed: () => setState(() => _enabled = !_enabled),

                child: const Text('Toggle enabled'),
              ),

              TextButton(
                onPressed: () => setState(() => _dark = !_dark),

                child: const Text('Toggle appearance'),
              ),

              TextButton(
                onPressed: () => setState(() => _tonalFirst = !_tonalFirst),

                child: const Text('Toggle filled variant'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
