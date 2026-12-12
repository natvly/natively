import 'dart:io';

import 'common.dart';

Future<void> main(List<String> args) => entry(() async {
  require(
    args.isEmpty || (args.length == 1 && args.single == '--include-timeout'),
    'Usage: android_support_test.dart [--include-timeout]',
  );
  final tmp = Directory.systemTemp.createTempSync('evidence-android-support-');
  final root = tmp.path;
  var checks = 0;
  try {
    final fake = File('$root/fake.dart')
      ..writeAsStringSync(r'''
import 'dart:async';
import 'dart:io';
Future<void> main(List<String> args) async {
  if(args.join('|')!='-s|emulator-9998|shell|am|wait-for-broadcast-idle')exit(8);
  switch(Platform.environment['FAKE_MODE']) {
    case 'ok': stdout.writeln('All broadcast queues are idle!');
    case 'bad': stdout.writeln('not idle');
    case 'failed': exit(7);
    case 'timeout':
      File('${Platform.environment['FAKE_ROOT']}/pid').writeAsStringSync('$pid');
      await Future<void>.delayed(const Duration(minutes: 3));
  }
}
''');
    final shim = File('$root/adb')
      ..writeAsStringSync(
        '#!/bin/sh\nexec "${Platform.resolvedExecutable}" "${fake.path}" "\$@"\n',
      );
    await command(['chmod', '+x', shim.path]);
    for (final mode in [
      'ok',
      'bad',
      'failed',
      if (args.isNotEmpty) 'timeout',
    ]) {
      final result = await Process.run(
        Platform.resolvedExecutable,
        ['run', 'tool/evidence/android_support.dart', 'idle', 'emulator-9998'],
        environment: {'ADB': shim.path, 'FAKE_ROOT': root, 'FAKE_MODE': mode},
      );
      require(
        mode == 'ok' ? result.exitCode == 0 : result.exitCode != 0,
        'Idle readiness $mode',
      );
      if (mode == 'timeout') {
        require(
          result.stderr.toString().contains('broadcast timeout'),
          'Readiness timeout reason',
        );
        final alive = await Process.run('/bin/kill', [
          '-0',
          File('$root/pid').readAsStringSync(),
        ]);
        require(alive.exitCode != 0, 'Timed-out readiness process survived');
      }
      checks++;
    }
    final reports = Directory('$root/report/android-selections/one')
      ..createSync(recursive: true);
    File('${reports.path}/TEST-a.xml').writeAsStringSync(
      '<testsuite tests="2" failures="1" errors="0" skipped="0"/>',
    );
    File('${reports.path}/TEST-b.xml').writeAsStringSync(
      '<testsuite tests="3" failures="0" errors="1" skipped="1"/>',
    );
    final result = await Process.run(Platform.resolvedExecutable, [
      'run',
      'tool/evidence/android_support.dart',
      'report',
      '$root/report',
      'failed',
      'instrumentation',
      '7',
    ]);
    require(result.exitCode == 0, 'Report command: ${result.stderr}');
    final counts =
        readJson('$root/report/android-acceptance-outcome.json') as Map;
    require(
      counts['passed'] == 2 &&
          counts['failed'] == 2 &&
          counts['skipped'] == 1 &&
          counts['exit'] == 7 &&
          counts['status'] == 'failed',
      'Report counts/status changed',
    );
    checks++;
    File('${reports.path}/TEST-b.xml').writeAsStringSync('not XML');
    final bad = await Process.run(Platform.resolvedExecutable, [
      'run',
      'tool/evidence/android_support.dart',
      'report',
      '$root/report',
      'passed',
      'instrumentation',
      '0',
    ]);
    require(bad.exitCode != 0, 'Malformed report accepted');
    checks++;
    stdout.writeln(
      'PASS: $checks generated-Android idle/readiness/report checks${args.isNotEmpty ? "; actual 120-second timeout killed its fake process" : ""}; no target operated',
    );
  } finally {
    tmp.deleteSync(recursive: true);
  }
});
