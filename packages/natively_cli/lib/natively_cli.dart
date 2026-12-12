/// Natively CLI library.
///
/// Architecturally owns the command-line tools, project generation, and developer workflow helpers.
///
/// See `docs/MODULE_BOUNDARIES.md` and `ARCHITECTURE.md`.
library;

export 'src/cache/runtime_cache.dart';
export 'src/command_runner.dart';
export 'src/commands/analyze.dart';
export 'src/commands/build.dart';
export 'src/commands/clean.dart';
export 'src/commands/create.dart';
export 'src/commands/devices.dart';
export 'src/commands/doctor.dart';
export 'src/commands/format.dart';
export 'src/commands/pub.dart';
export 'src/commands/run.dart';
export 'src/commands/runtime.dart';
export 'src/commands/test.dart';
export 'src/commands/upgrade.dart';
export 'src/commands/version.dart';
export 'src/default_runner.dart';
export 'src/manifest/runtime_manifest.dart';
export 'src/runtime/runtime_progress.dart';
