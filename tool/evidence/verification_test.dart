import 'dart:io';
import 'capture.dart';
import 'common.dart';
import 'recipes.dart';

Future<void> main() => entry(() async {
  final tmp = Directory.systemTemp.createTempSync('evidence-verification-');
  var checks = 0;
  Future<void> rejects(Future<void> Function() body, String message) async {
    try {
      await body();
    } catch (error) {
      require(error.toString().contains(message), 'Wrong failure: $error');
      checks++;
      return;
    }
    throw StateError('Expected failure: $message');
  }

  try {
    final out = '${tmp.path}/existing';
    Directory(out).createSync();
    File('$out/stale.png').writeAsStringSync('stale');
    await rejects(
      () => capture({
        'output': out,
        'test': ['/usr/bin/true'],
        'requiredFiles': ['$out/stale.png'],
      }),
      'Output must not exist',
    );
    final timeout = '${tmp.path}/timeout';
    final pid = File('${tmp.path}/pid');
    await rejects(
      () => capture({
        'output': timeout,
        'test': ['/bin/sh', '-c', 'echo \$\$ > ${pid.path}; exec sleep 30'],
        'timeoutSeconds': 1,
        'cleanup': [
          ['/usr/bin/touch', '${tmp.path}/cleaned'],
        ],
      }),
      'TimeoutException',
    );
    require(
      File('${tmp.path}/cleaned').existsSync(),
      'Timeout skipped cleanup',
    );
    final alive = await Process.run('/bin/kill', [
      '-0',
      pid.readAsStringSync().trim(),
    ]);
    require(alive.exitCode != 0, 'Timed-out test still alive');
    checks++;
    await rejects(
      () => capture({
        'output': '${tmp.path}/trigger',
        'test': ['/bin/echo', 'READY'],
        'commandTimeoutSeconds': 1,
        'triggers': [
          {
            'pattern': 'READY',
            'command': ['/bin/sleep', '30'],
          },
        ],
      }),
      'TimeoutException',
    );
    await rejects(
      () => capture({
        'output': '${tmp.path}/failure',
        'test': ['/bin/sh', '-c', 'exit 7'],
        'cleanup': [
          ['/usr/bin/touch', '${tmp.path}/failed-cleaned'],
        ],
      }),
      'exited 7',
    );
    require(
      File('${tmp.path}/failed-cleaned').existsSync(),
      'Failure skipped cleanup',
    );
    checks++;
    final android = recipe('android', {
      'device': 'emulator-5554',
      'theme': 'light',
      'output': '/tmp/review',
    });
    require(
      !android.toString().contains('pkill'),
      'Recorder may kill another capture',
    );
    checks++;
    final range = recipe('range', {
      'device': 'FAKE-NOT-A-DEVICE',
      'output': '/tmp/not-executed-range',
      'project': '/tmp/probe/Control.xcodeproj',
      'scheme': 'Control',
      'configuration': 'Release',
      'buildAction': 'test-without-building',
      'derivedData': '/tmp/release-build',
      'test': 'ControlTests/RangeTouchTests/testRangeCounterFast',
      'physical': true,
      'collectionConfig': '/tmp/explicit-collection.json',
    });
    final test = (range['test'] as List).cast<String>();
    require(
      test[1] == 'test-without-building' &&
          test[test.indexOf('-configuration') + 1] == 'Release' &&
          test.contains(
            '-only-testing:ControlTests/RangeTouchTests/testRangeCounterFast',
          ),
      'Physical range build inputs',
    );
    checks++;
    stdout.writeln(
      'PASS: $checks capture isolation, timeout and cleanup checks',
    );
  } finally {
    tmp.deleteSync(recursive: true);
  }
});
