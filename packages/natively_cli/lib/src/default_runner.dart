import 'cache/runtime_cache.dart';
import 'command_runner.dart';
import 'commands/analyze.dart';
import 'commands/build.dart';
import 'commands/clean.dart';
import 'commands/config.dart';
import 'commands/create.dart';
import 'commands/devices.dart';
import 'commands/doctor.dart';
import 'commands/format.dart';
import 'commands/pub.dart';
import 'commands/run.dart';
import 'commands/runtime.dart';
import 'commands/test.dart';
import 'commands/upgrade.dart';
import 'commands/version.dart';
import 'manifest/runtime_manifest.dart';

/// Creates and configures the default Natively CLI command runner.
NativelyCommandRunner createDefaultCommandRunner({
  RuntimeCache? cache,
  RuntimeManifest? manifest,
}) {
  final runner = NativelyCommandRunner();
  runner.addCommand(const CreateCommand());
  runner.addCommand(ConfigCommand(cache: cache, manifest: manifest));
  runner.addCommand(const UpgradeCommand());
  runner.addCommand(RunCommand(cache: cache, manifest: manifest));
  runner.addCommand(BuildCommand(cache: cache, manifest: manifest));
  runner.addCommand(DoctorCommand(cache: cache, manifest: manifest));
  runner.addCommand(const DevicesCommand());
  runner.addCommand(const CleanCommand());
  runner.addCommand(const TestCommand());
  runner.addCommand(RuntimeCommand(cache: cache, manifest: manifest));
  runner.addCommand(VersionCommand(manifest: manifest));
  runner.addCommand(const FormatCommand());
  runner.addCommand(const AnalyzeCommand());
  runner.addCommand(const PubCommand());
  return runner;
}
