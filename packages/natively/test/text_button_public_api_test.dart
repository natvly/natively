import 'dart:io';

import 'package:natively/natively.dart';
import 'package:test/test.dart';

void main() {
  test('canonical TextButton fields accept a required nullable callback', () {
    const key = ValueKey('action');
    const content = Text('Save');
    const disabled = TextButton(key: key, child: content, onPressed: null);
    void save() {}
    final enabled = TextButton(child: content, onPressed: save);

    Widget? inheritedChild = disabled.child;
    expect(inheritedChild, same(content));
    expect(disabled.key, same(key));
    expect(disabled.enabled, isFalse);
    expect(enabled.enabled, isTrue);
    expect(disabled.onPressed, isNull);
    expect(enabled.onPressed, same(save));
  });

  for (final press in [false, true]) {
    for (final long in [false, true]) {
      test('enabled OR: press=$press longPress=$long', () {
        final button = TextButton(
          onPressed: press ? () {} : null,
          onLongPress: long ? () {} : null,
          child: const Text('Save'),
        );
        expect(button.enabled, press || long);
        expect(button.callbacks.keys, [
          if (press) 'onPressed',
          if (long) 'onLongPress',
        ]);
      });
    }
  }

  test('ButtonStyle merge fills gaps, copyWith and structural equality', () {
    const red = WidgetStatePropertyAll<Color?>(Color(0xffff0000));
    const blue = WidgetStatePropertyAll<Color?>(Color(0xff0000ff));
    const padding = WidgetStatePropertyAll<EdgeInsetsGeometry?>(
      EdgeInsets.all(4),
    );
    const style = ButtonStyle(foregroundColor: red);
    final merged = style.merge(
      const ButtonStyle(foregroundColor: blue, padding: padding),
    );
    expect(merged.foregroundColor, same(red));
    expect(merged.padding, same(padding));
    expect(style.merge(null), same(style));
    expect(
      style.copyWith(foregroundColor: blue),
      const ButtonStyle(foregroundColor: blue),
    );
    expect(
      const TextButtonThemeData(style: style),
      const TextButtonThemeData(style: style),
    );
  });

  test(
    'state maps, constraints, controller notifications and overlay precedence',
    () {
      final property = WidgetStateProperty<int>.fromMap({
        WidgetState.pressed & ~WidgetState.disabled: 1,
        WidgetState.hovered | WidgetState.focused: 2,
        WidgetState.any: 3,
      });
      expect(property.resolve({WidgetState.pressed}), 1);
      expect(property.resolve({WidgetState.focused}), 2);
      expect(property.resolve({}), 3);
      final controller = WidgetStatesController({WidgetState.selected});
      var notifications = 0;
      controller.addListener(() => notifications++);
      controller.update(WidgetState.pressed, true);
      controller.update(WidgetState.pressed, true);
      controller.update(WidgetState.pressed, false);
      expect(notifications, 2);
      final style = TextButton.styleFrom(
        foregroundColor: const Color(0xff007aff),
        disabledForegroundColor: const Color(0xff8e8e93),
      );
      expect(
        style.foregroundColor!.resolve({WidgetState.disabled}),
        const Color(0xff8e8e93),
      );
      expect(
        style.overlayColor!.resolve({WidgetState.pressed}),
        const Color(0x1a007aff),
      );
      expect(
        style.overlayColor!.resolve({WidgetState.hovered}),
        const Color(0x14007aff),
      );
      expect(style.overlayColor!.resolve({}), isNull);
      final transparent = TextButton.styleFrom(overlayColor: const Color(0));
      expect(
        transparent.overlayColor!.resolve({WidgetState.pressed}),
        const Color(0),
      );
      controller.dispose();
    },
  );

  test('null icon uses the text path; non-null icon composes icon content', () {
    const label = Text('Save');
    final button = TextButton.icon(onPressed: null, icon: null, label: label);
    expect(button.child, same(label));

    // H4 admits the icon/title pair. Ineligible icon content fails when the
    // native content is resolved, not at construction.
    final iconButton = TextButton.icon(
      onPressed: null,
      icon: const Icon(Icons.save),
      label: label,
    );
    expect(iconButton.child, isNot(isA<Text>()));
  });

  test(
    'oracle counterpart: eleven admitted styleFrom inputs resolve independently',
    () {
      final style = TextButton.styleFrom(
        foregroundColor: const Color(0xffff0000),
        disabledForegroundColor: const Color(0xff808080),
        backgroundColor: const Color(0xffffffff),
        disabledBackgroundColor: const Color(0xff000000),
        overlayColor: const Color(0),
        textStyle: const TextStyle(fontSize: 18),
        padding: const EdgeInsets.all(7),
        minimumSize: const Size(60, 30),
        fixedSize: const Size(90, 40),
        maximumSize: const Size(120, 60),
        alignment: AlignmentDirectional.centerEnd,
      );
      expect(style.foregroundColor!.resolve({}), const Color(0xffff0000));
      expect(
        style.foregroundColor!.resolve({WidgetState.disabled}),
        const Color(0xff808080),
      );
      expect(style.backgroundColor!.resolve({}), const Color(0xffffffff));
      expect(
        style.backgroundColor!.resolve({WidgetState.disabled}),
        const Color(0xff000000),
      );
      expect(
        style.overlayColor!.resolve({WidgetState.pressed}),
        const Color(0),
      );
      expect(style.textStyle!.resolve({})!.fontSize, 18);
      expect(style.padding!.resolve({}), const EdgeInsets.all(7));
      expect(style.minimumSize!.resolve({}), const Size(60, 30));
      expect(style.fixedSize!.resolve({}), const Size(90, 40));
      expect(style.maximumSize!.resolve({}), const Size(120, 60));
      expect(style.alignment, AlignmentDirectional.centerEnd);
      expect(
        style.copyWith(foregroundColor: null).foregroundColor,
        same(style.foregroundColor),
      );
    },
  );

  test('TextButton exposes approved ordinary fields and rejects unavailable fields', () async {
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
      'natively-text-button-api-',
    );
    addTearDown(() => temporary.deleteSync(recursive: true));
    final fixtures = <String, String>{
      'positive':
          "const a = TextButton(key: ValueKey('x'), child: Text('Save'), onPressed: null);\nfinal b = TextButton(child: const Text('Save'), onPressed: () {});\nWidget? child = a.child;\nbool enabled = a.enabled;",
      'missing-child': 'final a = TextButton(onPressed: null);',
      'missing-callback': "final a = TextButton(child: const Text('Save'));",
      'null-child': 'final a = TextButton(child: null, onPressed: null);',
      'wrong-child': "final a = TextButton(child: 'Save', onPressed: null);",
      'extra-enabled':
          "final a = TextButton(child: const Text('Save'), onPressed: null, enabled: false);",
      'positive-style':
          "final a = TextButton(child: const Text('Save'), onPressed: null, onLongPress: () {}, onHover: (_) {}, onFocusChange: (_) {}, focusNode: FocusNode(), autofocus: true, statesController: WidgetStatesController(), style: TextButton.styleFrom(foregroundColor: const Color(0xff007aff), disabledForegroundColor: const Color(0xff8e8e93), textStyle: const TextStyle(fontSize: 18), padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12)));",
      'positive-icon-null':
          "final a = TextButton.icon(icon: null, label: const Text('Save'), onPressed: null);",
      'positive-clip':
          "final a = TextButton(child: const Text('Save'), onPressed: null, clipBehavior: Clip.hardEdge);",
      'positive-icon':
          "final a = TextButton.icon(icon: const Icon(Icons.save), label: const Text('Save'), onPressed: null, iconAlignment: IconAlignment.end);",
      'positive-icon-omitted':
          "final a = TextButton.icon(label: const Text('Save'), onPressed: null);",
      'label-alias': "final a = TextButton(label: 'Save', onPressed: null);",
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
        fixture.key.startsWith('positive') ? 0 : isNot(0),
        reason: '${fixture.key}: $diagnostics',
      );
      if (!fixture.key.startsWith('positive')) {
        expect(diagnostics, contains('Error:'), reason: fixture.key);
      }
    }
  }, timeout: const Timeout(Duration(minutes: 2)));
}
