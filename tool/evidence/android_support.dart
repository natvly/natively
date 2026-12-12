import 'dart:convert';
import 'dart:io';
import '../src/android_acceptance_selection.dart';
import 'common.dart';

Future<void> main(List<String> args) => entry(() async {
  require(
    args.isNotEmpty,
    'Usage: android_support.dart idle SERIAL | report DIRECTORY STATUS PHASE EXIT',
  );
  if (args.first == 'idle') {
    require(args.length == 2, 'idle requires an explicit serial');
    final process = await Process.start(executable('adb'), [
      '-s',
      args[1],
      'shell',
      'am',
      'wait-for-broadcast-idle',
    ]);
    final output = process.stdout.transform(utf8.decoder).join();
    final errors = process.stderr.transform(utf8.decoder).join();
    final code = await process.exitCode.timeout(
      const Duration(seconds: 120),
      onTimeout: () {
        process.kill();
        throw StateError('BLOCKED: emulator boot broadcast timeout');
      },
    );
    final text = await output;
    require(
      code == 0 && text.contains('All broadcast queues are idle!'),
      'BLOCKED: emulator broadcasts: $text ${await errors}',
    );
    stdout.write(text);
    return;
  }
  require(
    args.length == 5 && args.first == 'report',
    'Usage: android_support.dart report DIRECTORY STATUS PHASE EXIT | idle SERIAL',
  );
  final directory = Directory('${args[1]}/android-selections');
  final reports = directory.existsSync()
      ? directory
            .listSync(recursive: true)
            .whereType<File>()
            .where(
              (f) =>
                  f.uri.pathSegments.last.startsWith('TEST-') &&
                  f.path.endsWith('.xml'),
            )
            .toList()
      : <File>[];
  final result = <String, Object>{
    'status': args[2],
    'phase': args[3],
    'exit': int.parse(args[4]),
  };
  if (reports.isNotEmpty && args[3] != 'emulator readiness') {
    final texts = reports.map((f) => f.readAsStringSync()).toList();
    require(
      texts.every((s) => RegExp(r'<testsuite\b').hasMatch(s)),
      'Invalid JUnit report',
    );
    final counts = countAndroidReports(texts);
    result.addAll({
      'passed': counts.passed,
      'failed': counts.failures + counts.errors,
      'skipped': counts.skipped,
    });
  }
  writeJson('${args[1]}/android-acceptance-outcome.json', result);
  stdout.writeln(jsonEncode(result));
});
