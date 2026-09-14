import 'dart:io';

import '../command_runner.dart';

/// Manages packages and dependencies for a Natively project.
class PubCommand extends NativelyCommand {
  const PubCommand();

  @override
  String get name => 'pub';

  @override
  String get description =>
      'Manage dependencies and packages in a Natively project.';

  @override
  String get usage => 'natively pub <get|upgrade|add|remove> [options]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    final sub = args.isEmpty ? ['get'] : args;
    final process = await Process.start(NativelyCommand.developmentDart(), [
      'pub',
      ...sub,
    ], mode: ProcessStartMode.inheritStdio);
    return process.exitCode;
  }
}
