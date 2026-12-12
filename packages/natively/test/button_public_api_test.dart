import 'dart:io';

import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  test(
    'public AppBar grouping and hosted styling compose without a new widget',
    () {
      const bar = AppBar(
        ios: IOSAppBarStyle(
          actionGroups: [
            IOSBarActionGroup([ValueKey('save')]),
          ],
        ),
        actions: [
          IconButton(
            key: ValueKey('save'),
            onPressed: null,
            icon: Icon(null),
            ios: IOSBarItemStyle.prominent(fill: Colors.blue),
          ),
        ],
      );
      expect(bar.ios!.actionGroups!.single.keys.single, const ValueKey('save'));
      expect(
        (bar.actions!.single as IconButton).ios,
        const IOSBarItemStyle.prominent(fill: Colors.blue),
      );
    },
  );

  test('public iOS icon styling exposes the sole control-size API', () {
    const style = IOSButtonStyle(
      controlSize: IOSControlSize.large,
      appearance: IOSButtonAppearance.glass,
      cornerStyle: IOSButtonCornerStyle.capsule,
      foregroundStateColors: IOSButtonStateColors(),
    );
    const button = IconButton(onPressed: null, icon: Icon(null), ios: style);
    expect(button.ios, same(style));
    expect((button.ios! as IOSButtonStyle).controlSize, IOSControlSize.large);
  });

  test('canonical Button fields accept a required nullable callback', () {
    const disabled = Button(label: 'Save', onPressed: null);
    void save() {}
    final enabled = Button(label: 'Save', onPressed: save);

    expect(disabled.label, 'Save');
    expect(disabled.onPressed, isNull);
    expect(enabled.onPressed, same(save));
  });

  test('canonical Button admits only the approved constructor', () async {
    var directory = Directory.current;
    File packageConfig;
    while (true) {
      packageConfig = File('${directory.path}/.dart_tool/package_config.json');
      if (packageConfig.existsSync()) break;
      if (directory.parent.path == directory.path) {
        fail('Cannot locate the workspace package configuration.');
      }
      directory = directory.parent;
    }

    final temporary = Directory.systemTemp.createTempSync(
      'natively-button-api-',
    );
    addTearDown(() => temporary.deleteSync(recursive: true));
    final fixtures = <String, String>{
      'positive':
          "const a = Button(label: 'Save', onPressed: null);\n"
          "final b = Button(label: 'Save', onPressed: () {});\n"
          "const IOSIconButtonConfiguration legacy = IOSIconButtonStyle(appearance: IOSIconButtonAppearance.glass);",
      'old-icon-control-size':
          'final a = IconButton(onPressed: null, icon: const Icon(null), iosControlSize: IOSControlSize.large);',
      'missing-label': 'final a = Button(onPressed: null);',
      'missing-callback': "final a = Button(label: 'Save');",
      'old-title': "final a = Button(title: 'Save', onPressed: null);",
      'extra-enabled':
          "final a = Button(label: 'Save', onPressed: null, enabled: false);",
      'wrong-label': 'final a = Button(label: 1, onPressed: null);',
      'extra-child':
          "final a = Button(label: 'Save', onPressed: null, child: const Text('Save'));",
    };
    for (final fixture in fixtures.entries) {
      final probe = File('${temporary.path}/${fixture.key}.dart')
        ..writeAsStringSync(
          "import 'package:natively/natively.dart';\n${fixture.value}\nvoid main() {}\n",
        );
      final result = await Process.run(Platform.resolvedExecutable, [
        'compile',
        'kernel',
        '--packages=${packageConfig.path}',
        probe.path,
        '-o',
        '${temporary.path}/${fixture.key}.dill',
      ]);
      final diagnostics = '${result.stdout}\n${result.stderr}';
      expect(
        result.exitCode,
        fixture.key == 'positive' ? 0 : isNot(0),
        reason: '${fixture.key}: $diagnostics',
      );
      if (fixture.key != 'positive') {
        expect(diagnostics, contains('Error:'), reason: fixture.key);
      }
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
