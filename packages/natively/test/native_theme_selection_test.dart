import 'dart:convert';
import 'dart:io';

import 'package:natively/natively.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:test/test.dart';

class _Selection extends StatelessWidget {
  const _Selection(this.app, this.observe);
  final NativeApp app;
  final void Function(ThemeData) observe;

  @override
  Widget build(BuildContext context) {
    observe((app.build(context) as Theme).data);
    return const SizedBox();
  }
}

class _Nearest extends StatelessWidget {
  const _Nearest(this.observe);

  final void Function(Brightness) observe;

  @override
  Widget build(BuildContext context) {
    observe(Theme.brightnessOf(context));
    return const SizedBox();
  }
}

void main() {
  const light = ThemeData(
    brightness: Brightness.light,
    accentColor: Colors.blue,
  );
  const dark = ThemeData(brightness: Brightness.dark, accentColor: Colors.red);
  test('selection and nearest inheritance match pinned Flutter fixture', () {
    const path = 'tool/flutter_theme_oracle/fixtures/theme_selection.json';
    final fixture = [
      File(path),
      File('../../$path'),
    ].firstWhere((file) => file.existsSync());
    final data = jsonDecode(fixture.readAsStringSync()) as Map<String, dynamic>;
    final oracle = data['oracle'] as Map<String, dynamic>;
    expect(oracle['flutter_version'], '3.47.2');
    expect(oracle['dart_version'], '3.13.2');

    for (final entry in data['cases'] as List<dynamic>) {
      final row = entry as Map<String, dynamic>;
      final scheduler = DeterministicScheduler();
      late Brightness selected;
      final Widget widget;
      if (row.containsKey('nearest')) {
        widget = Theme(
          data: dark,
          child: Theme(
            data: light,
            child: _Nearest((value) => selected = value),
          ),
        );
      } else {
        widget = MediaQuery(
          data: MediaQueryData(
            platformBrightness: Brightness.values.byName(
              row['system'] as String,
            ),
          ),
          child: _Selection(
            NativeApp(
              home: const SizedBox(),
              theme: light,
              darkTheme: row['hasDark'] == true ? dark : null,
              themeMode: ThemeMode.values.byName(row['mode'] as String),
            ),
            (value) => selected = value.brightness,
          ),
        );
      }
      final root = widget.createElement();
      root.assignScheduler(scheduler);
      root.mount(null, null);
      expect(selected.name, row['selected'] ?? row['nearest'], reason: '$row');
      root.deactivate();
      root.unmount();
    }
  });
  for (final mode in ThemeMode.values) {
    test('$mode selection follows only required brightness dependencies', () {
      final scheduler = DeterministicScheduler();
      final values = <ThemeData>[];
      final child = _Selection(
        NativeApp(
          home: const SizedBox(),
          theme: light,
          darkTheme: dark,
          themeMode: mode,
        ),
        values.add,
      );
      final root = MediaQuery(
        data: const MediaQueryData(),
        child: child,
      ).createElement();
      root.assignScheduler(scheduler);
      root.mount(null, null);
      for (final brightness in [Brightness.dark, Brightness.light]) {
        root.update(
          MediaQuery(
            data: MediaQueryData(platformBrightness: brightness),
            child: child,
          ),
        );
        scheduler.flush();
      }
      expect(values, switch (mode) {
        ThemeMode.system => [light, dark, light],
        ThemeMode.light => [light],
        ThemeMode.dark => [dark],
      });
      root.deactivate();
      root.unmount();
    });
  }
  test(
    'dark fallback keeps supplied palette; absent themes synthesize null tokens',
    () {
      final scheduler = DeterministicScheduler();
      final values = <ThemeData>[];
      final root = MediaQuery(
        data: const MediaQueryData(),
        child: _Selection(
          const NativeApp(
            home: SizedBox(),
            theme: light,
            themeMode: ThemeMode.dark,
          ),
          values.add,
        ),
      ).createElement();
      root.assignScheduler(scheduler);
      root.mount(null, null);
      expect(values.single, light);
      root.update(
        MediaQuery(
          data: const MediaQueryData(),
          child: _Selection(
            const NativeApp(home: SizedBox(), themeMode: ThemeMode.dark),
            values.add,
          ),
        ),
      );
      scheduler.flush();
      expect(values.last, const ThemeData(brightness: Brightness.dark));
    },
  );
}
