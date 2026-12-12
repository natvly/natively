import 'dart:io';
import 'dart:isolate';

import '../command_runner.dart';

/// Upgrade the shared CLI and native hosts independently of project packages.
class UpgradeCommand extends NativelyCommand {
  const UpgradeCommand();

  @override
  String get name => 'upgrade';

  @override
  String get description =>
      'Upgrade the installed Natively SDK from GitHub Releases.';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String)? onOut,
    void Function(String)? onErr,
  }) async {
    if (args.isNotEmpty) {
      (onErr ?? print)('Usage: natively upgrade');
      return 64;
    }
    final library = await Isolate.resolvePackageUri(
      Uri.parse('package:natively_cli/natively_cli.dart'),
    );
    if (library == null) throw StateError('Missing CLI package.');
    final script = library.resolve('../bin/install.dart').toFilePath();
    final process = await Process.start(NativelyCommand.developmentDart(), [
      script,
    ], mode: ProcessStartMode.inheritStdio);
    return process.exitCode;
  }
}
