import 'dart:io';

import '../assets/asset_sync.dart';
import '../cache/runtime_cache.dart';
import '../command_runner.dart';
import '../links/link_sync.dart';
import '../manifest/runtime_manifest.dart';
import '../runtime/runtime_progress.dart';
import '../terminal/runtime_progress_renderer.dart';
import 'shared_host.dart';

/// Builds platform application artifacts using the managed toolchain.
class BuildCommand extends NativelyCommand {
  BuildCommand({RuntimeCache? cache, RuntimeManifest? manifest})
    : cache = cache ?? RuntimeCache(),
      manifest = manifest ?? RuntimeManifest.canonical;

  final RuntimeCache cache;
  final RuntimeManifest manifest;

  @override
  String get name => 'build';

  @override
  String get description =>
      'Build platform application artifacts (apk, appbundle, ios, ipa).';

  @override
  String get usage => 'natively build <apk|appbundle|ios|ipa> [arguments]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    final err = onErr ?? print;

    if (args.isEmpty) {
      err('Usage: $usage');
      return 1;
    }

    final target = args.first;
    final out = onOut ?? print;
    final writesDirectlyToTerminal = onOut == null;
    final renderer = RuntimeProgressRenderer(
      onLine: out,
      useColor: writesDirectlyToTerminal ? null : false,
      interactive: writesDirectlyToTerminal && stdout.hasTerminal,
    );
    try {
      return await execute(
        target: target,
        extraArgs: args.sublist(1),
        onProgress: out,
        onRuntimeProgress: renderer.render,
      );
    } finally {
      renderer.finish();
    }
  }

  Future<int> execute({
    required String target,
    String? workingDirectory,
    List<String> extraArgs = const [],
    void Function(String message)? onProgress,
    RuntimeProgressCallback? onRuntimeProgress,
  }) async {
    if (!['apk', 'appbundle', 'ios', 'ipa'].contains(target)) {
      throw ArgumentError('Unsupported build target: $target');
    }
    if (Platform.isWindows && (target == 'ios' || target == 'ipa')) {
      throw UnsupportedError('iOS builds require macOS with Xcode.');
    }
    final projectDir = Directory(workingDirectory ?? Directory.current.path);
    final pubspecFile = File('${projectDir.path}/pubspec.yaml');
    if (!pubspecFile.existsSync()) {
      throw StateError(
        'No pubspec.yaml found in ${projectDir.path}. '
        'Run this command from a Natively project directory.',
      );
    }

    onProgress?.call('Syncing Natively assets...');
    await bindSharedHost(projectDir);
    final assetSync = syncNativelyAssets(projectDir);
    if (!assetSync.configured) {
      onProgress?.call('✓ No Natively assets declared.');
    } else {
      final noun = assetSync.assetCount == 1 ? 'asset' : 'assets';
      onProgress?.call('✓ Synced ${assetSync.assetCount} Natively $noun.');
    }

    final linkDefine = syncNativelyLinks(projectDir);

    onProgress?.call('Resolving Natively runtime...');
    final runtimePath = await cache.ensureRuntime(
      manifest,
      onProgress: onRuntimeProgress == null ? onProgress : null,
      onProgressEvent: onRuntimeProgress,
    );

    final command = RuntimeCache.flutterCommand(runtimePath, [
      'build',
      target,
      ?linkDefine,
      ...extraArgs,
    ]);

    onProgress?.call('Building $target via managed runtime...');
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
