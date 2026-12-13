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
  final cli =
      environment['NATIVELY_ACCEPTANCE_CLI'] ??
      '${Directory(appPath).absolute.parent.path}/sdk/bin/natively';
  final app = Directory(appPath).absolute;
  final source = File('${app.path}/ios/RunnerTests/RunnerTests.swift');

  List<IosSelection> groups;
  try {
    groups = selectIosGroups(source.readAsStringSync());
  } on FormatException catch (error) {
    _fail(error.message);
  }
  final fixtures = environment['NATIVELY_IOS_FIXTURES'];
  if (fixtures != null) {
    final selected = <IosSelection>[];
    for (final fixture in fixtures.trim().split(RegExp(r'\s+'))) {
      final matching = groups.where((group) => group.entrypoint == fixture);
      if (matching.isEmpty) _fail('Unknown iOS fixture: $fixture');
      selected.addAll(matching);
    }
    groups = selected;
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
    final driver = entry.value.driver;
    final setup = driver == null
        ? ' + manual VM-service reload/restart'
        : ' + ControlTests/$driver';
    stdout.writeln(
      'DEFERRED ${entry.key}: lib/${entry.value.entrypoint}$setup (not run in CI)',
    );
  }
  if (listOnly) return;

  final results = Directory(
    resultsPath ?? '${app.path}/build/ios-acceptance',
  ).absolute..createSync(recursive: true);
  // URI tests deliver NSUserActivity directly; no live domain association is
  // claimed. Supply the existing fixture's app-owned allowlist through the CLI.
  final links = File(
    '${repo.path}/test/fixtures/native_acceptance/natively_links.json',
  );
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
    Map<String, String>? environment,
  }) async {
    stdout.writeln('Running $name');
    final log = File('${results.path}/$name.log');
    final sink = log.openWrite();
    final process = await Process.start(
      executable,
      arguments,
      workingDirectory: workingDirectory ?? app.path,
      environment: environment,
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

  Future<String> simulatorUi(String setting, [String? value]) async {
    final result = await Process.run('xcrun', [
      'simctl',
      'ui',
      simulator!,
      setting,
      ?value,
    ]);
    final output = result.stdout.toString().trim();
    if (result.exitCode != 0 ||
        (value == null &&
            const {'', 'unknown', 'unsupported'}.contains(output))) {
      throw StateError(
        'Cannot access simulator setting $setting: $output ${result.stderr}',
      );
    }
    return output;
  }

  Future<void> waitForOutput(
    File log,
    Future<int> done,
    String marker,
    Duration timeout,
  ) async {
    var exited = false;
    unawaited(done.then((_) => exited = true));
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (log.existsSync() && log.readAsStringSync().contains(marker)) return;
      if (exited) break;
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    throw StateError('${log.uri.pathSegments.last} did not report $marker.');
  }

  Future<int> runThemeObserver(List<String> arguments, String name) async {
    const steps = [
      ('appearance', 'dark', 'PHASE15_UIKIT_OBSERVED_DARK'),
      ('appearance', 'light', 'PHASE15_UIKIT_OBSERVED_LIGHT'),
      ('increase_contrast', 'enabled', 'PHASE15_UIKIT_OBSERVED_CONTRAST'),
      (
        'content_size',
        'accessibility-large',
        'PHASE15_UIKIT_OBSERVED_TEXT_SCALE',
      ),
    ];
    final settings = {
      for (final setting in ['appearance', 'increase_contrast', 'content_size'])
        setting: await simulatorUi(setting),
    };
    try {
      await simulatorUi('appearance', 'light');
      await simulatorUi('increase_contrast', 'disabled');
      await simulatorUi('content_size', 'large');
      final observer = await launch('xcodebuild', arguments, name);
      try {
        await waitForOutput(
          observer.log,
          observer.done,
          'PHASE15_UIKIT_READY_FOR_SYSTEM_CHANGES',
          const Duration(minutes: 2),
        );
        for (final (setting, value, marker) in steps) {
          await simulatorUi(setting, value);
          final applied = await simulatorUi(setting);
          stdout.writeln(
            "Simulator $setting requested $value, observed $applied",
          );
          await waitForOutput(
            observer.log,
            observer.done,
            marker,
            const Duration(seconds: 15),
          );
        }
      } on StateError catch (error) {
        stdout.writeln('Simulator theme input failed: $error');
        await observer.done;
        return 1;
      }
      return await observer.done;
    } finally {
      for (final entry in settings.entries) {
        await simulatorUi(entry.key, entry.value);
      }
    }
  }

  Future<int> runAvatarLifecycleObserver(
    List<String> arguments,
    IosSelection group,
  ) async {
    final fixture = File('${app.path}/lib/${group.entrypoint}');
    final original = fixture.readAsStringSync();
    const before = "'Update content and callback'";
    const after = "'Updated content and callback'";
    if (before.allMatches(original).length != 1) {
      throw StateError(
        'Cannot locate the avatar reload label in ${fixture.path}.',
      );
    }
    final edited = original.replaceFirst(before, after);

    final runtime = await Process.run(cli, [
      'runtime',
      'info',
      '--machine',
    ], workingDirectory: app.path);
    if (runtime.exitCode != 0) {
      throw StateError('Cannot resolve the managed runtime: ${runtime.stderr}');
    }
    final info = jsonDecode(runtime.stdout as String) as Map<String, dynamic>;
    if (info['verified'] != true) {
      throw StateError(
        'The managed runtime must be verified before attaching.',
      );
    }
    final sdk = info['sdkPath'] as String;
    final runtimeEnvironment = (info['environment'] as Map)
        .cast<String, String>();
    final config = File('${app.path}/ios/Flutter/Generated.xcconfig');
    final trackWidgetCreation = RegExp(
      r'^TRACK_WIDGET_CREATION=(true|false)$',
      multiLine: true,
    ).firstMatch(config.readAsStringSync())?.group(1);
    if (trackWidgetCreation == null) {
      throw StateError(
        'Missing widget creation tracking setting in ${config.path}.',
      );
    }

    final observer = await launch('xcodebuild', arguments, group.name);
    const timeout = Duration(seconds: 60);
    ({Process process, Future<int> done, File log})? attach;
    try {
      // Cold simulator startup precedes the app's live reload deadline.
      await waitForOutput(
        observer.log,
        observer.done,
        'The Dart VM service is listening on',
        const Duration(minutes: 5),
      );
      await waitForOutput(
        observer.log,
        observer.done,
        'AVATAR_VM READY',
        timeout,
      );
      final service = RegExp(
        r'The Dart VM service is listening on (https?://\S+)',
      ).firstMatch(observer.log.readAsStringSync())?.group(1);
      if (service == null) {
        throw StateError('XCTest did not report a Dart VM service URL.');
      }
      attach = await launch(
        '$sdk/bin/flutter',
        [
          'attach',
          '-d',
          simulator!,
          '-t',
          'lib/${group.entrypoint}',
          '--debug-url',
          service,
          // Reload must use the same compiler transform as the running app.
          if (trackWidgetCreation == 'true')
            '--track-widget-creation'
          else
            '--no-track-widget-creation',
        ],
        '${group.name}-attach',
        environment: runtimeEnvironment,
      );
      await waitForOutput(
        attach.log,
        attach.done,
        'Natively run key commands.',
        timeout,
      );

      fixture.writeAsStringSync(edited);
      attach.process.stdin.write('r');
      await attach.process.stdin.flush();
      await waitForOutput(
        observer.log,
        observer.done,
        'AVATAR_VM RELOAD_RETAINED',
        timeout,
      );

      fixture.writeAsStringSync(original);
      attach.process.stdin.write('R');
      await attach.process.stdin.flush();
      await waitForOutput(
        observer.log,
        observer.done,
        'AVATAR_VM RESTART_RELEASED',
        timeout,
      );
      return await observer.done;
    } on StateError catch (error) {
      stdout.writeln('Avatar lifecycle input failed: $error');
      await observer.done;
      return 1;
    } finally {
      if (fixture.readAsStringSync() == edited) {
        fixture.writeAsStringSync(original);
      }
      if (attach != null) {
        attach.process.kill();
        await attach.done;
      }
    }
  }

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
      var status = await run(cli, [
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
    final observerArguments = [
      'test-without-building',
      ...common,
      for (final test in group.tests)
        '-only-testing:RunnerTests/RunnerTests/$test()',
      '-resultBundlePath',
      bundle,
    ];
    if (group.name == 'testThemeFoundationMountedUIKit') {
      final status = await runThemeObserver(observerArguments, group.name);
      await record(
        group.name,
        group.entrypoint,
        group.tests.length,
        status,
        bundle,
      );
      continue;
    }
    if (group.name == 'testAppBarAvatarLifecycleInspection') {
      final status = await runAvatarLifecycleObserver(observerArguments, group);
      await record(
        group.name,
        group.entrypoint,
        group.tests.length,
        status,
        bundle,
      );
      continue;
    }
    final observer = await launch(
      'xcodebuild',
      observerArguments,
      group.name,
      environment: {
        if (group.name ==
            'testCircularProgressVisibilityAcrossNativePresentation')
          'TEST_RUNNER_NATIVELY_PROGRESS_VISIBILITY': '1',
      },
    );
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
