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

  test('public entry points omit the generic Button', () async {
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
          "const a = FilledButton(onPressed: null, child: Text('Save'));\n"
          "const IOSIconButtonConfiguration legacy = IOSIconButtonStyle(appearance: IOSIconButtonAppearance.glass);",
      'old-icon-control-size':
          'final a = IconButton(onPressed: null, icon: const Icon(null), iosControlSize: IOSControlSize.large);',
      "removed": "const a = Button(label: 'Save', onPressed: null);",
      "removed-widgets": "const a = Button(label: 'Save', onPressed: null);",
    };
    for (final fixture in fixtures.entries) {
      final package = fixture.key == 'removed-widgets'
          ? 'natively_widgets'
          : 'natively';
      final probe = File('${temporary.path}/${fixture.key}.dart')
        ..writeAsStringSync(
          "import 'package:$package/$package.dart';\n${fixture.value}\nvoid main() {}\n",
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
        if (fixture.key.startsWith('removed')) {
          expect(diagnostics, contains("Method not found: 'Button'"));
        }
      }
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
