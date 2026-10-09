import 'package:natively/natively.dart';

void main() => runApp(const ThemeDemo());

class ThemeDemo extends StatefulWidget {
  const ThemeDemo({super.key});

  @override
  State<ThemeDemo> createState() => _ThemeDemoState();
}

class _ThemeDemoState extends State<ThemeDemo> {
  ThemeMode _mode = ThemeMode.system;

  void _selectMode(ThemeMode mode) => setState(() => _mode = mode);

  @override
  Widget build(BuildContext context) => NativeApp(
    themeMode: _mode,
    theme: const ThemeData(
      brightness: Brightness.light,
      backgroundColor: Color(0xfff0f5ff),
      textStyle: TextStyle(fontSize: 18, color: Color(0xff182b49)),
    ),
    darkTheme: const ThemeData(
      brightness: Brightness.dark,
      backgroundColor: Color(0xff182b49),
      textStyle: TextStyle(fontSize: 18, color: Color(0xfff0f5ff)),
    ),
    home: _ThemePage(onModeChanged: _selectMode),
  );
}

class _ThemePage extends StatelessWidget {
  const _ThemePage({required this.onModeChanged});

  final void Function(ThemeMode mode) onModeChanged;

  @override
  Widget build(BuildContext context) {
    final style = Theme.textStyleOf(context);
    final system = MediaQuery.platformBrightnessOf(context);
    final selected = Theme.brightnessOf(context);

    return Container(
      decoration: BoxDecoration(color: Theme.backgroundColorOf(context)),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Natively theme demo', style: style),
              const SizedBox(height: 20),
              Text('System brightness: ${system.name}', style: style),
              Text('Selected theme: ${selected.name}', style: style),
              const SizedBox(height: 20),
              Row(
                children: [
                  for (final mode in ThemeMode.values)
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: Button(
                          title: switch (mode) {
                            ThemeMode.system => 'System',
                            ThemeMode.light => 'Light',
                            ThemeMode.dark => 'Dark',
                          },
                          onPressed: () => onModeChanged(mode),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 28),
              const _DemoCounter(key: ValueKey('theme-demo-counter')),
              const SizedBox(height: 28),
              const _LocalOverride(),
              const SizedBox(height: 20),
              Text('Outside the local scope', style: style),
            ],
          ),
        ),
      ),
    );
  }
}

class _DemoCounter extends StatefulWidget {
  const _DemoCounter({super.key});

  @override
  State<_DemoCounter> createState() => _DemoCounterState();
}

class _DemoCounterState extends State<_DemoCounter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('Count: $_count', style: Theme.textStyleOf(context)),
      const SizedBox(height: 12),
      SizedBox(
        height: 48,
        child: Button(
          title: 'Increment',
          onPressed: () => setState(() => _count++),
        ),
      ),
    ],
  );
}

class _LocalOverride extends StatelessWidget {
  const _LocalOverride();

  @override
  Widget build(BuildContext context) {
    final ambient = Theme.of(context);

    // A nearest scope replaces its data. Copy ambient tokens to retain them.
    return Theme(
      data: ambient.copyWith(
        backgroundColor: const Color(0xffffe3a1),
        textStyle: (ambient.textStyle ?? const TextStyle()).merge(
          const TextStyle(color: Color(0xff593700)),
        ),
      ),
      child: const _LocalCard(),
    );
  }
}

class _LocalCard extends StatelessWidget {
  const _LocalCard();

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(color: Theme.backgroundColorOf(context)),
    padding: const EdgeInsets.all(16),
    child: Text('Local amber override', style: Theme.textStyleOf(context)),
  );
}
