// Runs every generated CounterAcceptanceTest selection against its fixture.
//
// Native/counter tests share a selection; each application flow gets its own
// `connectedDebugAndroidTest` process against its fixture APK. Gradle and the Android
// test runner own compilation and execution; this runner owns selection,
// per-selection artifacts and outcome classification.

import 'dart:convert';
import 'dart:io';

import 'src/android_acceptance_selection.dart';

const _usage =
    'Usage: dart run tool/test_generated_android.dart --app <generated-app> '
    '[--results <dir>] [--only <selection>]... [--list]\n'
    'NATIVELY_ACCEPTANCE_APP and RUNNER_TEMP supply defaults; ANDROID_SERIAL '
    'selects the device for Gradle.';

Future<void> main(List<String> args) async {
  final environment = Platform.environment;
  var appPath = environment['NATIVELY_ACCEPTANCE_APP'];
  var resultsPath = environment['RUNNER_TEMP'];
  final only = <String>[];
  var listOnly = false;

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--app':
        appPath = _next(args, ++i);
      case '--results':
        resultsPath = _next(args, ++i);
      case '--only':
        only.add(_next(args, ++i));
      case '--list':
        listOnly = true;
      default:
        _fail('Unknown argument: ${args[i]}');
    }
  }
  if (appPath == null) _fail('--app (or NATIVELY_ACCEPTANCE_APP) is required');

  final app = Directory(appPath).absolute;
  final source = File(
    '${app.path}/android/app/src/androidTest/kotlin/com/natively/android/'
    'CounterAcceptanceTest.kt',
  );
  List<AndroidSelection> groups;
  try {
    groups = selectAndroidGroups(source.readAsStringSync());
  } on FormatException catch (error) {
    _fail(error.message);
  }
  if (only.isNotEmpty) {
    final names = {
      for (final group in groups) ...[
        group.name,
        group.entrypoint.replaceAll('.dart', ''),
      ],
    };
    final unknown = only.where((name) => !names.contains(name)).toList()
      ..sort();
    if (unknown.isNotEmpty) _fail('Unknown selections: $unknown');
    groups = [
      for (final group in groups)
        if (only.contains(group.name) ||
            only.contains(group.entrypoint.replaceAll('.dart', '')))
          group,
    ];
  }
  for (final group in groups) {
    stdout.writeln(
      '${group.name}: lib/${group.entrypoint} (${group.methods.length} tests)',
    );
  }
  final deferred = only.isEmpty ? androidDeferred : const <String, String>{};
  for (final entry in deferred.entries) {
    stdout.writeln('DEFERRED ${entry.key}: lib/${entry.value} (not run in CI)');
  }
  if (listOnly) return;

  final results = Directory(
    '${resultsPath ?? '${app.path}/build'}/android-selections',
  ).absolute..createSync(recursive: true);
  final reports = Directory(
    '${app.path}/build/app/outputs/androidTest-results/connected',
  );
  final outcomes = <Map<String, Object?>>[];

  for (final group in groups) {
    // Reports from an earlier selection must not count towards this one.
    if (reports.existsSync()) reports.deleteSync(recursive: true);
    final artifacts = Directory('${results.path}/${group.name}')
      ..createSync(recursive: true);
    stdout.writeln('Running ${group.name}');
    final log = File('${artifacts.path}/gradle.log').openWrite();
    // Leave CPU and memory for SystemUI on the two-CPU, 8 GB private runner.
    final process = await Process.start('./gradlew', [
      'connectedDebugAndroidTest',
      '--no-daemon',
      '--max-workers=1',
      '-Dorg.gradle.jvmargs=-Xmx2G -XX:MaxMetaspaceSize=1G '
          '-XX:ReservedCodeCacheSize=256m -XX:+HeapDumpOnOutOfMemoryError',
      '-Ptarget=lib/${group.entrypoint}',
      '-Pandroid.testInstrumentationRunnerArguments.class=${group.classArgument}',
    ], workingDirectory: '${app.path}/android');
    await Future.wait([
      process.stdout.listen((chunk) {
        log.add(chunk);
        stdout.add(chunk);
      }).asFuture<void>(),
      process.stderr.listen((chunk) {
        log.add(chunk);
        stderr.add(chunk);
      }).asFuture<void>(),
    ]);
    final status = await process.exitCode;
    await log.close();

    final xml = reports.existsSync()
        ? reports
              .listSync(recursive: true)
              .whereType<File>()
              .where((file) => file.path.endsWith('.xml'))
              .toList()
        : <File>[];
    for (final file in xml) {
      file.copySync('${artifacts.path}/${file.uri.pathSegments.last}');
    }
    final outcome = androidSelectionOutcome(
      selection: group,
      exitCode: status,
      counts: xml.isEmpty
          ? null
          : countAndroidReports(xml.map((file) => file.readAsStringSync())),
    );
    outcomes.add(outcome);
    stdout.writeln(outcome);
  }
  for (final entry in deferred.entries) {
    outcomes.add({
      'selection': entry.key,
      'status': 'DEFERRED',
      'entrypoint': entry.value,
      'reason': 'Fixture-dependent; not wired into CI',
    });
  }

  File('${results.path}/outcomes.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(outcomes)}\n',
  );
  final executed = outcomes.where((item) => item['status'] != 'DEFERRED');
  final passed =
      executed.length == groups.length &&
      executed.every(
        (item) => item['status'] == 'PASS' || item['status'] == 'SKIP',
      );
  stdout.writeln('\nFinal Android acceptance outcomes:');
  for (final item in outcomes) {
    stdout.writeln(
      '${item['status']}: ${item['selection']} (pass=${item['passed']}, '
      'fail=${item['failed']}, skip=${item['skipped']}) ${item['reason'] ?? ''}',
    );
  }
  stdout.writeln(
    'Android acceptance ${passed ? 'PASS' : 'FAIL'}; results: ${results.path}',
  );
  exitCode = passed ? 0 : 1;
}

String _next(List<String> args, int index) {
  if (index >= args.length) _fail('${args[index - 1]} requires a value');
  return args[index];
}

Never _fail(String message) {
  stderr
    ..writeln(message)
    ..writeln(_usage);
  exit(64);
}
