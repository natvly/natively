import 'dart:io';

import '../command_runner.dart';

/// Analyzes Dart code in the project for errors, warnings, and linter issues.
class AnalyzeCommand extends NativelyCommand {
  const AnalyzeCommand();

  @override
  String get name => 'analyze';

  @override
  String get description =>
      'Analyze Dart source code for errors and style violations.';

  @override
  String get usage => 'natively analyze [path] [options]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    final targets = args.isEmpty ? ['.'] : args;
    final process = await Process.start(NativelyCommand.developmentDart(), [
      'analyze',
      ...targets,
    ], mode: ProcessStartMode.inheritStdio);
    return process.exitCode;
  }
}
