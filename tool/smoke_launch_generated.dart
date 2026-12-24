import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// Launches a generated Natively application through the public CLI or checks
/// that an Android release APK reaches an expected Dart-built view.
///
/// This is an acceptance helper, not part of the public Natively CLI surface.
Future<void> main(List<String> args) async {
  String? appPath;
  String? cliPath;
  String? device;
  String? releaseApk;
  String? activity;
  String? expectedText;
  var timeout = const Duration(minutes: 3);

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--app':
        appPath = _next(args, ++i, '--app');
        break;
      case '--cli':
        cliPath = _next(args, ++i, '--cli');
        break;
      case '--device':
        device = _next(args, ++i, '--device');
        break;
      case '--android-release-apk':
        releaseApk = _next(args, ++i, '--android-release-apk');
        break;
      case '--activity':
        activity = _next(args, ++i, '--activity');
        break;
      case '--expect-text':
        expectedText = _next(args, ++i, '--expect-text');
        break;
      case '--timeout-seconds':
        final value = int.tryParse(_next(args, ++i, '--timeout-seconds'));
        if (value == null || value <= 0) {
          stderr.writeln('--timeout-seconds must be a positive integer.');
          exitCode = 64;
          return;
        }
        timeout = Duration(seconds: value);
        break;
      default:
        stderr.writeln('Unknown argument: ${args[i]}');
        _usage();
        exitCode = 64;
        return;
    }
  }

  if (releaseApk != null) {
    if (appPath != null ||
        cliPath != null ||
        device == null ||
        activity == null ||
        !RegExp(r'^[\w.]+/[\w.]+$').hasMatch(activity) ||
        expectedText == null ||
        expectedText.isEmpty) {
      _usage();
      exitCode = 64;
      return;
    }
    await _smokeAndroidRelease(
      apk: File(releaseApk).absolute,
      device: device,
      activity: activity,
      expectedText: expectedText,
      timeout: timeout,
    );
    return;
  }

  if (appPath == null ||
      cliPath == null ||
      device == null ||
      activity != null ||
      expectedText != null) {
    _usage();
    exitCode = 64;
    return;
  }

  final app = Directory(appPath);
  final cli = File(cliPath);
  if (!app.existsSync()) {
    stderr.writeln('Generated app directory does not exist: ${app.path}');
    exitCode = 66;
    return;
  }
  if (!cli.existsSync()) {
    stderr.writeln('Natively CLI does not exist: ${cli.path}');
    exitCode = 66;
    return;
  }

  stdout.writeln('Smoke-launching generated app on $device...');
  final process = await Process.start(
    cli.path,
    ['run', '-d', device],
    workingDirectory: app.path,
    runInShell: Platform.isWindows && cli.path.toLowerCase().endsWith('.bat'),
    mode: ProcessStartMode.normal,
  );

  var launched = false;
  final launchSignal = Completer<void>();

  void inspectLine(String line, IOSink sink) {
    sink.writeln(line);
    if (!launched &&
        (line.contains('A Dart VM Service on') ||
            line.contains('Natively run key commands.'))) {
      launched = true;
      if (!launchSignal.isCompleted) launchSignal.complete();
    }
  }

  final stdoutSub = process.stdout
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) => inspectLine(line, stdout));
  final stderrSub = process.stderr
      .transform(utf8.decoder)
      .transform(const LineSplitter())
      .listen((line) => inspectLine(line, stderr));

  final earlyExit = process.exitCode.then((code) {
    if (!launchSignal.isCompleted) {
      launchSignal.completeError(
        StateError('natively run exited with code $code before launch.'),
      );
    }
    return code;
  });

  try {
    await launchSignal.future.timeout(timeout);
    // Give the platform one short scheduling turn after the VM service becomes
    // available so this proves application launch rather than only build/install.
    await Future<void>.delayed(const Duration(seconds: 2));
    process.stdin.writeln('q');
    await process.stdin.flush();
    await process.stdin.close();

    final code = await earlyExit.timeout(const Duration(seconds: 30));
    if (code != 0) {
      throw StateError('natively run exited with code $code after launch.');
    }
    stdout.writeln('Generated app launch smoke test passed on $device.');
  } on TimeoutException {
    process.kill(ProcessSignal.sigterm);
    throw StateError(
      'Timed out after ${timeout.inSeconds}s waiting for generated app launch.',
    );
  } finally {
    await stdoutSub.cancel();
    await stderrSub.cancel();
  }
}

Future<void> _smokeAndroidRelease({
  required File apk,
  required String device,
  required String activity,
  required String expectedText,
  required Duration timeout,
}) async {
  final package = activity.split('/').first;
  final nodes = RegExp(r'<node\b[^>]*>');
  final textAttribute =
      'text="${const HtmlEscape(HtmlEscapeMode.attribute).convert(expectedText)}"';

  Future<String> adb(List<String> args, {bool allowFailure = false}) async {
    final result = await Process.run('adb', [
      '-s',
      device,
      ...args,
    ]).timeout(timeout);
    if (result.exitCode != 0 && !allowFailure) {
      throw StateError(
        'adb ${args.join(' ')} failed\n${result.stdout}${result.stderr}',
      );
    }
    return result.stdout as String;
  }

  await adb(['install', '-r', apk.path]);
  await adb(['shell', 'am', 'force-stop', package]);
  try {
    final launch = await adb(['shell', 'am', 'start', '-W', '-n', activity]);
    if (!launch.contains('Status: ok')) {
      throw StateError('Android could not launch $activity\n$launch');
    }

    final elapsed = Stopwatch()..start();
    while (elapsed.elapsed < timeout) {
      final pid = await adb([
        'shell',
        'pidof',
        '-s',
        package,
      ], allowFailure: true);
      if (pid.trim().isEmpty) {
        throw StateError(
          'Android release exited before showing "$expectedText".',
        );
      }
      final hierarchy = await adb([
        'exec-out',
        'uiautomator',
        'dump',
        '/dev/tty',
      ], allowFailure: true);
      if (nodes.allMatches(hierarchy).any((node) {
        final attributes = node.group(0)!;
        return attributes.contains('package="$package"') &&
            attributes.contains(textAttribute);
      })) {
        stdout.writeln('Android release showed "$expectedText" on $device.');
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 250));
    }
    throw StateError('Timed out waiting for "$expectedText" in $activity.');
  } finally {
    await adb(['shell', 'am', 'force-stop', package], allowFailure: true);
  }
}

String _next(List<String> args, int index, String flag) {
  if (index >= args.length) {
    throw FormatException('$flag requires a value.');
  }
  return args[index];
}

void _usage() {
  stderr.writeln(
    'Usage: dart tool/smoke_launch_generated.dart '
    '--app <generated-app> --cli <natively-cli> --device <device-id-or-name> '
    '[--timeout-seconds <seconds>]\n'
    '   or: dart tool/smoke_launch_generated.dart --android-release-apk <apk> '
    '--device <serial> --activity <package>/<activity> --expect-text <text> '
    '[--timeout-seconds <seconds>]',
  );
}
