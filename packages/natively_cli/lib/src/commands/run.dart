import 'dart:io';

import '../assets/asset_sync.dart';
import '../cache/runtime_cache.dart';
import '../command_runner.dart';
import '../links/link_sync.dart';
import '../manifest/runtime_manifest.dart';
import '../runtime/runtime_progress.dart';
import '../terminal/runtime_progress_renderer.dart';
import 'shared_host.dart';

/// Prepares and launches a Natively application using the managed toolchain.
class RunCommand extends NativelyCommand {
  RunCommand({RuntimeCache? cache, RuntimeManifest? manifest})
    : cache = cache ?? RuntimeCache(),
      manifest = manifest ?? RuntimeManifest.canonical;

  final RuntimeCache cache;
  final RuntimeManifest manifest;

  @override
  String get name => 'run';

  @override
  String get description =>
      'Run a Natively app on a connected device or simulator.';

  @override
  String get usage => 'natively run [-d <device>] [arguments]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    String? device;
    final extraArgs = <String>[];
    for (var i = 0; i < args.length; i++) {
      if ((args[i] == '-d' || args[i] == '--device') && i + 1 < args.length) {
        device = args[i + 1];
        i++;
      } else {
        extraArgs.add(args[i]);
      }
    }
    final out = onOut ?? print;
    final writesDirectlyToTerminal = onOut == null;
    final renderer = RuntimeProgressRenderer(
      onLine: out,
      useColor: writesDirectlyToTerminal ? null : false,
      interactive: writesDirectlyToTerminal && stdout.hasTerminal,
    );
    try {
      return await execute(
        device: device,
        extraArgs: extraArgs,
        onProgress: out,
        onRuntimeProgress: renderer.render,
      );
    } finally {
      renderer.finish();
    }
  }

  Future<int> execute({
    String? workingDirectory,
    String? device,
    String? targetPlatform,
    List<String> extraArgs = const [],
    void Function(String message)? onProgress,
    RuntimeProgressCallback? onRuntimeProgress,
  }) async {
    final projectDir = Directory(workingDirectory ?? Directory.current.path);
    final pubspecFile = File('${projectDir.path}/pubspec.yaml');
    if (!pubspecFile.existsSync()) {
      throw StateError(
        'No pubspec.yaml found in ${projectDir.path}. '
        'Run this command from a Natively project directory.',
      );
    }

    final verbose = extraArgs.contains('--verbose') || extraArgs.contains('-v');
    final detail = verbose ? onProgress : null;

    detail?.call('Syncing Natively assets...');
    await bindSharedHost(projectDir);
    final assetSync = syncNativelyAssets(projectDir);
    if (!assetSync.configured) {
      detail?.call('✓ No Natively assets declared.');
    } else {
      final noun = assetSync.assetCount == 1 ? 'asset' : 'assets';
      detail?.call('✓ Synced ${assetSync.assetCount} Natively $noun.');
    }

    final linkDefine = syncNativelyLinks(projectDir);

    detail?.call('Resolving Natively runtime...');
    final runtimePath = await cache.ensureRuntime(
      manifest,
      onProgress: onRuntimeProgress == null ? onProgress : null,
      onProgressEvent: onRuntimeProgress == null
          ? null
          : (event) {
              if (verbose || event.kind != RuntimeProgressKind.cacheHit) {
                onRuntimeProgress(event);
              }
            },
    );

    final args = ['run', ?linkDefine, ...extraArgs];
    if (device != null) {
      args.addAll(['-d', device]);
    }
    final command = RuntimeCache.flutterCommand(runtimePath, args);

    detail?.call('Launching application via managed runtime...');
    final process = await Process.start(
      command.executable,
      command.arguments,
      workingDirectory: projectDir.path,
      mode: ProcessStartMode.inheritStdio,
      environment: {
        'FLUTTER_ROOT': runtimePath,
        'FLUTTER_STORAGE_BASE_URL': manifest.flutterStorageBaseUrl,
        'FLUTTER_PREBUILT_ENGINE_VERSION': manifest.flutterEngineRevision,
        'FLUTTER_REALM': '',
      },
    );

    return process.exitCode;
  }
}
