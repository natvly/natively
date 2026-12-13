import 'dart:io';

import '../command_runner.dart';
import 'shared_host.dart';

/// Manages packages and dependencies for a Natively project.
class PubCommand extends NativelyCommand {
  const PubCommand({this.project, this.sdkRoot});

  final Directory? project;
  final Directory? sdkRoot;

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
    final dart = NativelyCommand.developmentDart();
    final arguments = ['pub', ...sub];
    final int status;
    if (project case final directory?) {
      // Creation reports one summary. Preserve Pub warnings and failure details.
      final result = await Process.run(
        dart,
        arguments,
        workingDirectory: directory.path,
      );
      status = result.exitCode;
      final void Function(String) report = onErr ?? stderr.writeln;
      if (status != 0 && result.stdout.toString().trim().isNotEmpty) {
        report(result.stdout.toString().trimRight());
      }
      if (result.stderr.toString().trim().isNotEmpty) {
        report(result.stderr.toString().trimRight());
      }
    } else {
      final process = await Process.start(
        dart,
        arguments,
        mode: ProcessStartMode.inheritStdio,
      );
      status = await process.exitCode;
    }
    if (status == 0 &&
        const {
          "get",
          "add",
          "upgrade",
          "remove",
          "downgrade",
        }.contains(sub.first)) {
      await bindSharedHost(project ?? Directory.current, sdkRoot: sdkRoot);
    }
    return status;
  }
}
