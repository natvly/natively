import 'dart:io';

import '../command_runner.dart';

/// Orchestrates testing for a Natively application or package.
class TestCommand extends NativelyCommand {
  const TestCommand();

  @override
  String get name => 'test';

  @override
  String get description =>
      'Run Dart framework and unit tests for the current project.';

  @override
  String get usage => 'natively test [options] [path]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    final out = onOut ?? print;
    final err = onErr ?? print;

    if (args.contains('--native')) {
      err(
        '--native is unsupported. Run connectedDebugAndroidTest or the simulator XCTest workflow explicitly. Dart tests do not prove native acceptance.',
      );
      return 64;
    }

    final projectDir = Directory.current;
    final pubspec = File('${projectDir.path}/pubspec.yaml');
    if (!pubspec.existsSync()) {
      err(
        'No pubspec.yaml found in ${projectDir.path}. Run this command in a Natively project or package.',
      );
      return 1;
    }

    final testDir = Directory('${projectDir.path}/test');
    if (!testDir.existsSync()) {
      err('No test directory found at ${testDir.path}.');
      return 1;
    }

    final forwardedArgs = args;

    out('Running Natively Dart test suite for "${projectDir.path}"...\n');

    final process = await Process.start(
      NativelyCommand.developmentDart(),
      ['test', ...forwardedArgs],
      workingDirectory: projectDir.path,
      mode: ProcessStartMode.inheritStdio,
    );

    final exitCode = await process.exitCode;

    return exitCode;
  }
}
