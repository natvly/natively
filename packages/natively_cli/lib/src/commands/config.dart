import 'dart:io';

import '../cache/runtime_cache.dart';
import '../command_runner.dart';
import '../manifest/runtime_manifest.dart';

/// Resets the signing choices used by the managed iOS build tool.
class ConfigCommand extends NativelyCommand {
  ConfigCommand({RuntimeCache? cache, RuntimeManifest? manifest})
    : cache = cache ?? RuntimeCache(),
      manifest = manifest ?? RuntimeManifest.canonical;

  final RuntimeCache cache;
  final RuntimeManifest manifest;

  @override
  String get name => 'config';

  @override
  String get description =>
      'Clear the saved iOS signing certificate and provisioning profile '
      'choices shared with Flutter. Installed credentials are preserved.';

  @override
  String get usage => 'natively config --clear-ios-signing-settings';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String line)? onOut,
    void Function(String line)? onErr,
  }) async {
    if (args.singleOrNull != '--clear-ios-signing-settings') {
      (onErr ?? print)('Usage: $usage');
      return 64;
    }

    if (Platform.isWindows) {
      (onErr ?? print)('iOS signing settings are available on macOS.');
      return 1;
    }
    final sdk = await cache.ensureRuntime(manifest, onProgress: onErr);
    final process = await Process.start(
      '$sdk/bin/flutter',
      ['config', ...args],
      mode: ProcessStartMode.inheritStdio,
      environment: {
        'FLUTTER_ROOT': sdk,
        'FLUTTER_STORAGE_BASE_URL': manifest.flutterStorageBaseUrl,
        'FLUTTER_PREBUILT_ENGINE_VERSION': manifest.flutterEngineRevision,
        'FLUTTER_REALM': '',
      },
    );
    return process.exitCode;
  }
}
