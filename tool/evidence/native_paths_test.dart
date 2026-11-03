import 'dart:io';

import 'common.dart';

/// Protocol tests use a fake xcrun; they never access a physical device.
Future<void> main() => entry(() async {
  final tmp = Directory.systemTemp.createTempSync('evidence-native-paths-');
  final root = tmp.path;
  var checks = 0;
  try {
    final fake = File('$root/xcrun')
      ..writeAsStringSync(r'''#!/bin/sh
printf '%s\n' "$*" >> "$FAKE_ROOT/calls"
case "$*" in
  *"info apps"*)
    printf '{"result":{"apps":[{"bundleIdentifier":"test.fixture","url":"/Applications/Fixture.app"}]}}' > "$8" ;;
  *"info processes"*)
    printf '{"result":{"runningProcesses":[{"executable":"/Applications/Other.app/Other","processIdentifier":99},{"executable":"/Applications/Fixture.app/Fixture","processIdentifier":42}]}}' > "$8" ;;
  *"xctrace record"*)
    [ "$FAKE_FAIL" = record ] && exit 7
    [ "$FAKE_MISSING" = record ] && exit 0
    while [ "$1" != --output ]; do shift; done
    mkdir -p "$2"; printf trace > "$2/data" ;;
  *"xctrace export"*)
    [ "$FAKE_FAIL" = export ] && exit 8
    [ "$FAKE_MISSING" = export ] && exit 0
    while [ "$1" != --output ]; do shift; done
    printf '<trace/>' > "$2" ;;
  *"copy from"*)
    [ "$FAKE_FAIL" = copy ] && exit 9
    [ "$FAKE_MISSING" = copy ] && exit 0
    while [ "$1" != --destination ]; do shift; done
    printf telemetry > "$2" ;;
  *) exit 10 ;;
esac
''');
    await command(['chmod', '+x', fake.path]);
    final env = {
      'PATH': '$root:${Platform.environment['PATH']}',
      'FAKE_ROOT': root,
    };
    Future<ProcessResult> run(
      List<String> args, {
      bool fails = false,
      Map<String, String> mode = const {},
    }) async {
      final result = await Process.run(
        Platform.resolvedExecutable,
        args,
        environment: {...env, ...mode},
      );
      require(
        fails ? result.exitCode != 0 : result.exitCode == 0,
        '${args.join(' ')}: ${result.stdout} ${result.stderr}',
      );
      checks++;
      return result;
    }

    for (final mode in [
      '',
      'record-failure',
      'record-missing',
      'copy-failure',
      'copy-missing',
      'unapproved',
    ]) {
      final out = '$root/$mode-run';
      final path = '$root/$mode.json';
      writeJson(path, {
        'device': 'FAKE-NOT-A-DEVICE',
        'bundle': 'test.fixture',
        'physical': mode != 'unapproved',
        'output': out,
        'files': ['display-probe.csv'],
      });
      if (mode.startsWith('copy')) {
        await run(
          ['tool/evidence/native_capture.dart', 'collect', path],
          fails: true,
          mode: mode.endsWith('failure')
              ? {'FAKE_FAIL': 'copy'}
              : {'FAKE_MISSING': 'copy'},
        );
      } else {
        await run(
          ['tool/evidence/native_capture.dart', 'trace', path],
          fails: mode.isNotEmpty,
          mode: mode.endsWith('failure')
              ? {'FAKE_FAIL': 'record'}
              : mode.endsWith('missing')
              ? {'FAKE_MISSING': 'record'}
              : {},
        );
      }
      if (mode.isEmpty) {
        require(
          (readJson('$out/attach.json') as Map)['pid'] == 42,
          'Wrong app process association',
        );
        await run(['tool/evidence/native_capture.dart', 'collect', path]);
        require(
          File('$out/display-probe.csv').readAsStringSync() == 'telemetry',
          'Collection output',
        );
        await run([
          'tool/evidence/native_capture.dart',
          'collect',
          path,
        ], fails: true);
        await run(['tool/evidence/export_trace.dart', out]);
        for (final name in [
          'toc',
          'hitches',
          'hitches-updates',
          'hitches-renders',
          'hitches-framewait',
          'hitches-gpu',
          'hitches-frame-lifetimes',
        ]) {
          require(
            File('$out/$name.xml').readAsStringSync() == '<trace/>',
            'Missing exported schema $name',
          );
        }
        await run(['tool/evidence/export_trace.dart', out], fails: true);
      }
    }
    for (final missing in [false, true]) {
      final out = '$root/export-$missing';
      Directory('$out/hitches.trace').createSync(recursive: true);
      await run(
        ['tool/evidence/export_trace.dart', out],
        fails: true,
        mode: missing ? {'FAKE_MISSING': 'export'} : {'FAKE_FAIL': 'export'},
      );
    }
    final calls = File('$root/calls').readAsStringSync();
    require(
      calls.contains('--attach 42 --time-limit 38s') &&
          calls.contains('table[@schema="hitches-gpu"]') &&
          calls.contains('--source Documents/display-probe.csv'),
      'Native command contract',
    );
    stdout.writeln(
      'PASS: $checks fake-native command, association, export, collection and missing-output/failure checks; no physical operations',
    );
  } finally {
    tmp.deleteSync(recursive: true);
  }
});
