import 'dart:io';

import '../command_runner.dart';

/// Formats Dart source files in the project.
class FormatCommand extends NativelyCommand {
  const FormatCommand();

  @override
  String get name => 'format';

  @override
  String get description =>
      'Format Dart source code using the standard code formatter.';

  @override
  String get usage => 'natively format [path] [options]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    final targets = args.isEmpty ? ['.'] : args;
    final process = await Process.start(NativelyCommand.developmentDart(), [
      'format',
      ...targets,
    ], mode: ProcessStartMode.inheritStdio);
    return process.exitCode;
  }
}
