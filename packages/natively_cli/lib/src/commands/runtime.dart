import 'dart:convert';
import 'dart:io';

import '../cache/runtime_cache.dart';
import '../command_runner.dart';
import '../manifest/runtime_manifest.dart';
import '../terminal/runtime_progress_renderer.dart';

/// Shows information about the active Natively managed runtime.
class RuntimeInfoCommand extends NativelyCommand {
  const RuntimeInfoCommand({this.cache, this.manifest});

  final RuntimeCache? cache;
  final RuntimeManifest? manifest;

  @override
  String get name => 'info';

  @override
  String get description =>
      'Show details of the active pinned runtime and cache status.';

  @override
  String get usage => 'natively runtime info [--machine [--ensure]]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    final machine = args.contains('--machine');
    final ensure = args.contains('--ensure');
    if (args.any((arg) => arg != '--machine' && arg != '--ensure') ||
        args.toSet().length != args.length ||
        (ensure && !machine)) {
      (onErr ?? print)('Usage: $usage');
      return 64;
    }
    final out = onOut ?? print;
    final activeCache = cache ?? RuntimeCache();
    final activeManifest = manifest ?? RuntimeManifest.canonical;

    if (machine) {
      final void Function(String) err = onErr ?? stderr.writeln;
      try {
        final sdk = ensure
            ? await activeCache.ensureRuntime(activeManifest, onProgress: err)
            : activeCache.runtimeDirectory(activeManifest).absolute.path;
        out(
          jsonEncode({
            'sdkPath': sdk,
            'verified': ensure || activeCache.verifyRuntime(activeManifest),
            'environment': {
              'FLUTTER_ROOT': sdk,
              'FLUTTER_STORAGE_BASE_URL': activeManifest.flutterStorageBaseUrl,
              'FLUTTER_PREBUILT_ENGINE_VERSION':
                  activeManifest.flutterEngineRevision,
              'FLUTTER_REALM': '',
            },
          }),
        );
        return 0;
      } catch (error) {
        err('Unable to resolve the Natively runtime: $error');
        return 1;
      }
    }

    final isInstalled = activeCache.isRuntimeInstalled(activeManifest);
    final isVerified = activeCache.verifyRuntime(activeManifest);

    out('Active Natively Managed Runtime:');
    out('  Runtime ID:             ${activeManifest.runtimeId}');
    out('  Natively Framework:     ${activeManifest.nativelyVersion}');
    out('  Flutter Zero Revision:  ${activeManifest.flutterZeroRevision}');
    out('  Engine Revision:        ${activeManifest.flutterEngineRevision}');
    out('  Compatible Dart SDK:    ${activeManifest.compatibleDartSdkVersion}');
    out(
      '  Cache Directory:        ${activeCache.getRuntimeDir(activeManifest).path}',
    );
    out('  Installed:              ${isInstalled ? 'Yes' : 'No'}');
    out(
      '  Integrity Status:       ${isVerified
          ? 'Verified [✓]'
          : isInstalled
          ? 'Corrupted/Unverified [✗]'
          : 'Not Provisioned [!]'}\n',
    );

    if (!isInstalled) {
      out(
        'The runtime will be automatically provisioned on the first "natively run" or "natively build".',
      );
      out('Run "natively runtime repair" to provision it manually.');
    } else if (!isVerified) {
      out(
        'Run "natively runtime repair" to re-provision and repair the corrupted runtime.',
      );
    }

    return 0;
  }
}

/// Verifies the integrity of the active managed runtime.
class RuntimeVerifyCommand extends NativelyCommand {
  const RuntimeVerifyCommand({this.cache, this.manifest});

  final RuntimeCache? cache;
  final RuntimeManifest? manifest;

  @override
  String get name => 'verify';

  @override
  String get description =>
      'Verify the integrity of the managed runtime in cache.';

  @override
  String get usage => 'natively runtime verify';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (args.isNotEmpty) {
      (onErr ?? print)('Usage: $usage');
      return 64;
    }
    final out = onOut ?? print;
    final err = onErr ?? print;
    final activeCache = cache ?? RuntimeCache();
    final activeManifest = manifest ?? RuntimeManifest.canonical;

    out('Verifying Natively runtime "${activeManifest.runtimeId}"...');

    if (!activeCache.isRuntimeInstalled(activeManifest)) {
      err('Runtime "${activeManifest.runtimeId}" is not installed.');
      err('Run "natively runtime repair" to install it.');
      return 1;
    }

    final isVerified = activeCache.verifyRuntime(activeManifest);
    if (isVerified) {
      out(
        '✓ Runtime "${activeManifest.runtimeId}" integrity verified successfully.',
      );
      return 0;
    } else {
      err('✗ Runtime "${activeManifest.runtimeId}" failed integrity checks.');
      err('Run "natively runtime repair" to safely rebuild the cache.');
      return 1;
    }
  }
}

/// Repairs or re-provisions the active managed runtime.
class RuntimeRepairCommand extends NativelyCommand {
  const RuntimeRepairCommand({this.cache, this.manifest});

  final RuntimeCache? cache;
  final RuntimeManifest? manifest;

  @override
  String get name => 'repair';

  @override
  String get description =>
      'Safely re-download and verify the managed runtime.';

  @override
  String get usage => 'natively runtime repair [--verbose] [--no-color]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    final allowed = {'--verbose', '--no-color'};
    if (args.any((arg) => !allowed.contains(arg)) ||
        args.toSet().length != args.length) {
      (onErr ?? print)('Usage: $usage');
      return 64;
    }
    final out = onOut ?? print;
    final err = onErr ?? print;
    final activeCache = cache ?? RuntimeCache();
    final activeManifest = manifest ?? RuntimeManifest.canonical;
    final writesDirectlyToTerminal = onOut == null;
    final useColor =
        writesDirectlyToTerminal &&
        !args.contains('--no-color') &&
        !Platform.environment.containsKey('NO_COLOR') &&
        Platform.environment['TERM'] != 'dumb' &&
        stdout.supportsAnsiEscapes;
    final renderer = RuntimeProgressRenderer(
      onLine: out,
      verbose: args.contains('--verbose'),
      useColor: useColor,
      interactive: writesDirectlyToTerminal && stdout.hasTerminal,
    );

    out(_heading('Natively Runtime Setup', useColor: useColor));
    out('Runtime  ${activeManifest.runtimeId}');
    out('');

    try {
      final path = await activeCache.repairRuntime(
        activeManifest,
        onProgressEvent: renderer.render,
      );
      renderer.finish();
      out('');
      out(
        '${_successMark(useColor)} Runtime successfully repaired and verified',
      );
      out('  $path');
      return 0;
    } catch (e) {
      renderer.finish();
      err('\n${_failureMark(useColor)} Runtime repair failed: $e');
      return 1;
    }
  }
}

String _heading(String value, {required bool useColor}) {
  if (!useColor) return value;
  return '\x1B[1;36m$value\x1B[0m';
}

String _successMark(bool useColor) {
  if (!useColor) return '✓';
  return '\x1B[32m✓\x1B[0m';
}

String _failureMark(bool useColor) {
  if (!useColor) return '✗';
  return '\x1B[31m✗\x1B[0m';
}

/// Lists all installed Natively-managed runtimes in cache.
class RuntimeListCommand extends NativelyCommand {
  const RuntimeListCommand({this.cache, this.manifest});

  final RuntimeCache? cache;
  final RuntimeManifest? manifest;

  @override
  String get name => 'list';

  @override
  String get description =>
      'List all provisioned runtime versions in the local cache.';

  @override
  String get usage => 'natively runtime list';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (args.isNotEmpty) {
      (onErr ?? print)('Usage: $usage');
      return 64;
    }
    final out = onOut ?? print;
    final activeCache = cache ?? RuntimeCache();
    final activeManifest = manifest ?? RuntimeManifest.canonical;

    final runtimes = activeCache.listCachedRuntimes();

    out('Cached Natively runtimes in "${activeCache.cacheRoot}":\n');

    if (runtimes.isEmpty) {
      out('  (no runtimes installed)');
      return 0;
    }

    for (final dir in runtimes) {
      final id = dir.uri.pathSegments.reversed.skip(1).first;
      final isActive = id == activeManifest.runtimeId;
      final marker = isActive ? '* (active)' : ' ';
      out('  $marker $id');
    }

    return 0;
  }
}

/// Prunes old or unneeded cached runtimes.
class RuntimePruneCommand extends NativelyCommand {
  const RuntimePruneCommand({this.cache, this.manifest});

  final RuntimeCache? cache;
  final RuntimeManifest? manifest;

  @override
  String get name => 'prune';

  @override
  String get description =>
      'Remove inactive runtime caches to free disk space.';

  @override
  String get usage => 'natively runtime prune [--force]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (args.any((arg) => arg != '--force')) {
      (onErr ?? print)('Usage: $usage');
      return 64;
    }
    final out = onOut ?? print;
    final activeCache = cache ?? RuntimeCache();
    final activeManifest = manifest ?? RuntimeManifest.canonical;

    final force = args.contains('--force');

    if (force) {
      out(
        'WARNING: "--force" specified. Pruning ALL runtimes including the active one.',
      );
    }

    final count = activeCache.pruneRuntimes(
      activeManifest: activeManifest,
      force: force,
    );

    if (count == 0) {
      out('No unneeded runtimes found to prune.');
      if (!force) {
        out('The active runtime "${activeManifest.runtimeId}" was preserved.');
      }
    } else {
      out('✓ Pruned $count ${force ? 'cached' : 'inactive'} runtime(s).');
      if (!force) {
        out('The active runtime "${activeManifest.runtimeId}" was preserved.');
      }
    }

    return 0;
  }
}

/// Subcommand host for `natively runtime ...`.
class RuntimeCommand extends NativelySubcommandHost {
  RuntimeCommand({RuntimeCache? cache, RuntimeManifest? manifest})
    : subcommands = {
        'info': RuntimeInfoCommand(cache: cache, manifest: manifest),
        'verify': RuntimeVerifyCommand(cache: cache, manifest: manifest),
        'repair': RuntimeRepairCommand(cache: cache, manifest: manifest),
        'list': RuntimeListCommand(cache: cache, manifest: manifest),
        'prune': RuntimePruneCommand(cache: cache, manifest: manifest),
      };

  @override
  final Map<String, NativelyCommand> subcommands;

  @override
  String get name => 'runtime';

  @override
  String get description =>
      'Manage, inspect, verify, and repair Natively runtime toolchain caches.';

  @override
  String get usage => 'natively runtime <subcommand> [arguments]';
}
