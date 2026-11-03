// Runs every generated RunnerTest with its app fixture and runtime ownership.
//
// Native-only tests share one launch; application tests each get a fresh
// launch. Selections partition the full source inventory, so no test is
// silently omitted. The public CLI owns Dart compilation and link
// configuration; xcodebuild owns native compilation and XCTest execution.
// Result bundles are kept on failure.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'src/ios_acceptance_selection.dart';

const _usage =
    'Usage: dart run tool/test_generated_ios.dart --app <generated-app> '
    '--simulator <udid> [--results <dir>] [--only <selection>]... [--list]\n'
    'NATIVELY_ACCEPTANCE_APP, NATIVELY_IOS_SIMULATOR and NATIVELY_IOS_RESULTS '
    'supply defaults.';

Future<void> main(List<String> args) async {
  final environment = Platform.environment;
  var appPath = environment['NATIVELY_ACCEPTANCE_APP'];
  var simulator = environment['NATIVELY_IOS_SIMULATOR'];
  var resultsPath = environment['NATIVELY_IOS_RESULTS'];
  final only = <String>[];
  var listOnly = false;

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--app':
        appPath = _next(args, ++i);
      case '--simulator':
        simulator = _next(args, ++i);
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
  if (appPath == null || (!listOnly && simulator == null)) {
    _fail(
      '--app and --simulator (or their environment variables) are required',
    );
  }

  final repo = File.fromUri(Platform.script).parent.parent;
  final app = Directory(appPath).absolute;
  final source = File('${app.path}/ios/RunnerTests/RunnerTests.swift');

  List<IosSelection> groups;
  try {
    groups = selectIosGroups(source.readAsStringSync());
  } on FormatException catch (error) {
    _fail(error.message);
  }
  if (only.isNotEmpty) {
    final names = {for (final group in groups) group.name};
    final unknown = only.where((name) => !names.contains(name)).toList()
      ..sort();
    if (unknown.isNotEmpty) _fail('Unknown selections: $unknown');
    groups = [
      for (final group in groups)
        if (only.contains(group.name)) group,
    ];
  }
  for (final group in groups) {
    final driver = group.driver == null
        ? ''
        : ' + ControlTests/${group.driver}';
    stdout.writeln(
      '${group.name}: lib/${group.entrypoint} (${group.tests.length} tests)$driver',
    );
  }
  // Fixture-dependent tests not yet wired are listed on every run, never run
  // against main.dart and never reported as passes.
  final deferred = only.isEmpty
      ? iosDeferredTests
      : const <String, DeferredIosTest>{};
  for (final entry in deferred.entries) {
    stdout.writeln(
      'DEFERRED ${entry.key}: lib/${entry.value.entrypoint} + '
      'ControlTests/${entry.value.driver} (not run in CI)',
    );
  }
  if (listOnly) return;

  final results = Directory(
    resultsPath ?? '${app.path}/build/ios-acceptance',
  ).absolute..createSync(recursive: true);
  // URI tests deliver NSUserActivity directly; no live domain association is
  // claimed. Supply the existing fixture's app-owned allowlist through the CLI.
  final links = File('${repo.path}/examples/counter/natively_links.json');
  final appLinks = File('${app.path}/natively_links.json');
  // The example app already owns this file; copying onto itself would empty it.
  if (links.absolute.resolveSymbolicLinksSync() !=
      (appLinks.existsSync() ? appLinks.resolveSymbolicLinksSync() : '')) {
    links.copySync(appLinks.path);
  }
  final common = [
    '-workspace',
    '${app.path}/ios/Runner.xcworkspace',
    '-scheme',
    'Runner',
    '-destination',
    'platform=iOS Simulator,id=$simulator',
    '-parallel-testing-enabled',
    'NO',
  ];

  // Streams a process into one log (both streams interleaved, as a shell
  // redirection would) and reports its exit code once it finishes.
  Future<({Process process, Future<int> done, File log})> launch(
    String executable,
    List<String> arguments,
    String name, {
    String? workingDirectory,
  }) async {
    stdout.writeln('Running $name');
    final log = File('${results.path}/$name.log');
    final sink = log.openWrite();
    final process = await Process.start(
      executable,
      arguments,
      workingDirectory: workingDirectory ?? app.path,
    );
    final done =
        Future.wait([
          process.stdout.listen(sink.add).asFuture<void>(),
          process.stderr.listen(sink.add).asFuture<void>(),
        ]).then((_) async {
          final status = await process.exitCode;
          await sink.close();
          if (status != 0) {
            final lines = const LineSplitter().convert(log.readAsStringSync());
            stdout.writeln(
              lines.skip(lines.length > 35 ? lines.length - 35 : 0).join('\n'),
            );
          }
          return status;
        });
    return (process: process, done: done, log: log);
  }

  Future<int> run(
    String executable,
    List<String> arguments,
    String name, {
    String? workingDirectory,
  }) async => (await launch(
    executable,
    arguments,
    name,
    workingDirectory: workingDirectory,
  )).done;

  final outcomes = <Map<String, Object?>>[];
  Future<void> record(
    String name,
    String entrypoint,
    int expected,
    int status,
    String bundle,
  ) async {
    final summary = await Process.run('xcrun', [
      'xcresulttool',
      'get',
      'test-results',
      'summary',
      '--path',
      bundle,
    ]);
    String? summaryError;
    var data = <String, Object?>{};
    if (summary.exitCode != 0) {
      final message = (summary.stderr as String).trim();
      summaryError = message.isEmpty
          ? 'xcresulttool exited ${summary.exitCode}'
          : message;
    } else {
      try {
        final decoded = jsonDecode(summary.stdout as String);
        if (decoded is! Map<String, Object?>) {
          throw const FormatException('XCTest summary is not a JSON object');
        }
        data = decoded;
      } on FormatException catch (error) {
        summaryError = error.message;
      }
    }
    File('${results.path}/$name.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(data)}\n',
    );
    final outcome = iosSelectionOutcome(
      name: name,
      entrypoint: entrypoint,
      expected: expected,
      exitCode: status,
      data: data,
      summaryError: summaryError,
    );
    outcomes.add(outcome);
    stdout.writeln(outcome);
    for (final failure in (data['testFailures'] as List? ?? const [])) {
      if (failure is Map) {
        stdout.writeln(
          'FAIL ${failure['testIdentifierString']}: ${failure['failureText']}',
        );
      }
    }
  }

  String? built;
  String? preparedDriver;
  var expectedOutcomes = 0;
  for (final group in groups) {
    expectedOutcomes += group.driver == null ? 1 : 2;
    // Recovery instrumentation is already owned by the retirement fixture.
    final define = group.entrypoint == 'navigation_retirement_main.dart'
        ? ['--dart-define=NATIVELY_GATE_E_RECOVERY=true']
        : const <String>[];
    if (built != group.entrypoint) {
      var status = await run('${repo.path}/bin/natively', [
        'build',
        'ios',
        '--debug',
        '--simulator',
        '-t',
        'lib/${group.entrypoint}',
        ...define,
      ], 'build-${group.entrypoint}');
      if (status == 0) {
        status = await run('xcodebuild', [
          'build-for-testing',
          ...common,
        ], 'build-tests-${group.entrypoint}');
      }
      if (status != 0) {
        outcomes.add({
          'selection': group.name,
          'status': 'FAIL',
          'phase': 'build',
          'exit': status,
          'reason': 'Fixture build failed',
        });
        break;
      }
      built = group.entrypoint;
    }

    // Read the built product, not the example's identifier or a guessed name.
    // The driver project lives in this repo and is not rewritten by create.
    var driverArguments = <String>[];
    if (group.driver != null) {
      final identifier = await Process.run('plutil', [
        '-extract',
        'CFBundleIdentifier',
        'raw',
        '-o',
        '-',
        '${app.path}/build/ios/iphonesimulator/Runner.app/Info.plist',
      ]);
      final driverBundleIdentifier = identifier.stdout.toString().trim();
      if (identifier.exitCode != 0 || driverBundleIdentifier.isEmpty) {
        outcomes.add({
          'selection': group.name,
          'status': 'FAIL',
          'reason':
              'Cannot read built app bundle identifier: ${identifier.stderr}',
        });
        break;
      }
      stdout.writeln('Driver target: $driverBundleIdentifier');
      driverArguments = [
        '-project',
        '${repo.path}/tool/ios_navigation_control/Control.xcodeproj',
        '-scheme',
        'Control',
        'NATIVELY_ACCEPTANCE_BUNDLE_ID=$driverBundleIdentifier',
        '-destination',
        'platform=iOS Simulator,id=$simulator',
        '-parallel-testing-enabled',
        'NO',
      ];
      // The observer has a bounded interaction window. Compile its UI driver
      // first, rather than spending that window building another test target.
      if (preparedDriver != driverBundleIdentifier) {
        final status = await run(
          'xcodebuild',
          ['build-for-testing', ...driverArguments],
          'build-driver',
          workingDirectory: repo.path,
        );
        if (status != 0) {
          outcomes.add({
            'selection': group.name,
            'status': 'FAIL',
            'reason': 'Interaction driver build failed',
          });
          break;
        }
        preparedDriver = driverBundleIdentifier;
      }
    }

    final bundle = '${results.path}/${group.name}.xcresult';
    final observer = await launch('xcodebuild', [
      'test-without-building',
      ...common,
      for (final test in group.tests)
        '-only-testing:RunnerTests/RunnerTests/$test()',
      '-resultBundlePath',
      bundle,
    ], group.name);
    final driver = group.driver;
    if (driver != null) {
      // The hosted observer must be running before its driver supplies input.
      final started = "RunnerTests.RunnerTests ${group.tests.single}]' started";
      var exited = false;
      unawaited(observer.done.then((_) => exited = true));
      final deadline = DateTime.now().add(const Duration(minutes: 15));
      while (!exited &&
          DateTime.now().isBefore(deadline) &&
          !(observer.log.existsSync() &&
              observer.log.readAsStringSync().contains(started))) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
      final driverName = '${group.name}-driver';
      final driverBundle = '${results.path}/$driverName.xcresult';
      if (exited || !observer.log.readAsStringSync().contains(started)) {
        observer.process.kill();
        outcomes.add({
          'selection': driverName,
          'status': 'FAIL',
          'phase': 'pairing',
          'reason': 'Observer did not start; driver not run',
        });
      } else {
        final driverStatus = await run(
          'xcodebuild',
          [
            'test-without-building',
            ...driverArguments,
            '-only-testing:ControlTests/ControlTests/$driver()',
            '-resultBundlePath',
            driverBundle,
          ],
          driverName,
          workingDirectory: repo.path,
        );
        await record(driverName, 'ControlTests', 1, driverStatus, driverBundle);
      }
    }
    final status = await observer.done;
    await record(
      group.name,
      group.entrypoint,
      group.tests.length,
      status,
      bundle,
    );
  }
  for (final entry in deferred.entries) {
    outcomes.add({
      'selection': entry.key,
      'status': 'DEFERRED',
      'entrypoint': entry.value.entrypoint,
      'driver': entry.value.driver,
      'reason': 'Fixture-dependent; not wired into CI',
    });
  }

  File('${results.path}/outcomes.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(outcomes)}\n',
  );
  final executed = outcomes.where((item) => item['status'] != 'DEFERRED');
  final complete = executed.length == expectedOutcomes;
  final successful = executed.every(
    (item) => item['status'] == 'PASS' || item['status'] == 'SKIP',
  );
  stdout.writeln('\nFinal acceptance outcomes:');
  for (final item in outcomes) {
    stdout.writeln(
      '${item['status']}: ${item['selection']} (pass=${item['passed']}, '
      'fail=${item['failed']}, skip=${item['skipped']}) ${item['reason'] ?? ''}',
    );
  }
  final passed = complete && successful;
  stdout.writeln(
    'Acceptance ${passed ? 'PASS' : 'FAIL'}; results: ${results.path}',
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
