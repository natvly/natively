import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'audit.dart';
import 'capture.dart';
import 'common.dart';
import 'oracle.dart';

Future<void> main() => entry(() async {
  final tmp = Directory.systemTemp.createTempSync('evidence-protocol-');
  final root = tmp.path, dart = Platform.resolvedExecutable;
  var checks = 0;
  Future<ProcessResult> run(
    List<String> args, {
    bool fails = false,
    Map<String, String>? env,
  }) async {
    final p = await Process.run(
      args.first,
      args.skip(1).toList(),
      environment: env,
    );
    require(
      fails ? p.exitCode != 0 : p.exitCode == 0,
      '${args.join(' ')}: ${p.stdout} ${p.stderr}',
    );
    checks++;
    return p;
  }

  try {
    require(
      sdkDocument(
            'Building tooling...\n{"frameworkVersion":"3.44.8"}\n',
          )['frameworkVersion'] ==
          '3.44.8',
      'Cold SDK prefix',
    );
    for (final invalid in ['no JSON', '{} garbage', '[1]']) {
      var rejected = false;
      try {
        sdkDocument(invalid);
      } catch (_) {
        rejected = true;
      }
      require(rejected, 'Invalid SDK document accepted');
      checks++;
    }
    final cleanupOut = '$root/cleanup';
    var rejected = false;
    try {
      await capture({
        'output': cleanupOut,
        'test': ['/usr/bin/true'],
        'cleanup': [
          ['/bin/sh', '-c', 'exit 9'],
        ],
      });
    } catch (_) {
      rejected = true;
    }
    final cleanup = readJson('$cleanupOut/run.json') as Map;
    require(
      rejected &&
          (cleanup['failures'] as List).single.toString().contains(
            'failed (9)',
          ),
      'Cleanup failure missing from result',
    );
    checks++;
    const base = 'docs/tasks/phase_15_ios_keyboard_motion_evidence';
    final wrong = File('$root/timeline.txt')
      ..writeAsStringSync(
        File(
          '$base/timeline.txt',
        ).readAsStringSync().replaceFirst('0.111', '0.112'),
      );
    rejected = false;
    try {
      await audit({
        'keyboard': {
          'log': '$base/public-mounted.log',
          'trace': '$base/trace.jsonl',
          'timelineText': wrong.path,
          'records': 4510,
          'samples': 3996,
          'notifications': 4,
        },
      });
    } catch (_) {
      rejected = true;
    }
    require(rejected, 'Changed keyboard timeline accepted');
    checks++;

    // An executable fake ADB exercises process ownership, not an Android fixture.
    final fake = File('$root/fake.dart')
      ..writeAsStringSync(r'''
import 'dart:async';
import 'dart:io';
Future<void> main(List<String> args) async {
  final root = Platform.environment['FAKE_ROOT']!;
  File('$root/args').writeAsStringSync('${args.join("|")}\n', mode: FileMode.append);
  if (args.contains('kill')) {
    if (!args.join('|').endsWith('shell|kill|-2|4242')) exit(8);
    Process.killPid(int.parse(File('$root/pid').readAsStringSync()), ProcessSignal.sigint);
  } else if (args.last.contains('screenrecord')) {
    if (Platform.environment['FAKE_FAIL'] == '1') { stderr.writeln('encoder failed'); exit(5); }
    File('$root/pid').writeAsStringSync('$pid');
    ProcessSignal.sigint.watch().listen((_) => exit(130));
    stdout.writeln('4242');
    await Completer<void>().future;
  } else { exit(7); }
}
''');
    final shim = File('$root/adb')
      ..writeAsStringSync(
        '#!/bin/sh\nexec "${dart.replaceAll('"', '\\"')}" "${fake.path}" "\$@"\n',
      );
    await run(['chmod', '+x', shim.path]);
    final env = {'ADB': shim.path, 'FAKE_ROOT': root};
    final recorder = await Process.start(dart, [
      'tool/evidence/android_record.dart',
      'emulator-5582',
      '/sdcard/test.mp4',
    ], environment: env);
    final output = recorder.stdout.transform(utf8.decoder).join(),
        errors = recorder.stderr.transform(utf8.decoder).join();
    for (var i = 0; i < 100 && !File('$root/pid').existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    require(File('$root/pid').existsSync(), 'Recorder did not publish PID');
    recorder.kill(ProcessSignal.sigint);
    require(
      await recorder.exitCode.timeout(const Duration(seconds: 8)) == 0,
      'Owned recorder stop: ${await output} ${await errors}',
    );
    final calls = File('$root/args').readAsStringSync();
    require(
      calls.contains('shell|kill|-2|4242') && !calls.contains('pkill'),
      'Recorder stop ownership',
    );
    checks++;
    await run(
      [
        dart,
        'tool/evidence/android_record.dart',
        'emulator-5582',
        '/sdcard/test.mp4',
      ],
      env: {...env, 'FAKE_FAIL': '1'},
      fails: true,
    );

    // Copy trees and XCResult selection retain originals, detect ambiguity/missing inputs.
    Directory('$root/tree/sub').createSync(recursive: true);
    File('$root/tree/sub/source').writeAsStringSync('retained source');
    File('$root/image').writeAsStringSync('retained attachment');
    writeJson('$root/manifest.json', [
      {
        'attachments': [
          {
            'suggestedHumanReadableName': 'idle_0_uuid',
            'exportedFileName': 'image',
          },
        ],
      },
    ]);
    writeJson('$root/package.json', {
      'output': '$root/package',
      'trees': [
        {'source': '$root/tree', 'name': 'sources'},
      ],
      'attachments': [
        {
          'manifest': '$root/manifest.json',
          'names': {'idle': 'idle.png'},
        },
      ],
    });
    await run([dart, 'tool/evidence/package.dart', '$root/package.json']);
    require(
      File('$root/package/sources/sub/source').readAsStringSync() ==
              'retained source' &&
          File('$root/package/idle.png').readAsStringSync() ==
              'retained attachment',
      'Packaging tree/attachment content',
    );
    checks++;
    writeJson('$root/missing.json', {
      'output': '$root/missing',
      'attachments': [
        {
          'manifest': '$root/manifest.json',
          'names': {'absent': 'absent.png'},
        },
      ],
    });
    await run([
      dart,
      'tool/evidence/package.dart',
      '$root/missing.json',
    ], fails: true);
    writeJson('$root/manifest.json', [
      {
        'attachments': List.filled(2, {
          'suggestedHumanReadableName': 'idle_0_uuid',
          'exportedFileName': 'image',
        }),
      },
    ]);
    writeJson('$root/ambiguous.json', {
      'output': '$root/ambiguous',
      'attachments': [
        {
          'manifest': '$root/manifest.json',
          'names': {'idle': 'idle.png'},
        },
      ],
    });
    await run([
      dart,
      'tool/evidence/package.dart',
      '$root/ambiguous.json',
    ], fails: true);
    final nav = Directory('$root/nav')..createSync();
    File('${nav.path}/legacy-samples.log').writeAsStringSync(
      'commit-hold2 progress=0.2 top=none under[hidden=false tx=9dp alpha=0.8 vis=V]\ncommit-hold2 progress=0.5 top[hidden=false tx=5dp alpha=0.9 vis=V] under=none\n',
    );
    final summary = await run([
      dart,
      'tool/native_navigation_probe/summarize_page_transition_probe.dart',
      nav.path,
    ]);
    require(
      summary.stdout.toString().contains(
        'commit-hold2     0.50 | 5 0.9 | None None None',
      ),
      'Navigation last matching sample / null formatting',
    );
    checks++;
    stdout.writeln(
      'PASS: $checks oracle parsing, timeline rejection, cleanup, owned recorder, packaging and navigation protocol checks',
    );
  } finally {
    tmp.deleteSync(recursive: true);
  }
});
