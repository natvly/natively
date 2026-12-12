import '../command_runner.dart';
import '../manifest/runtime_manifest.dart';

/// Prints Natively version and pinned runtime metadata.
class VersionCommand extends NativelyCommand {
  const VersionCommand({this.manifest});

  final RuntimeManifest? manifest;

  @override
  String get name => 'version';

  @override
  String get description =>
      'Print version and toolchain provenance information.';

  @override
  String get usage => 'natively version';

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
    final activeManifest = manifest ?? RuntimeManifest.canonical;

    out('Natively CLI version ${RuntimeManifest.canonical.nativelyVersion}');
    out('Natively framework version: ${activeManifest.nativelyVersion}');
    out('Pinned Flutter Zero revision: ${activeManifest.flutterZeroRevision}');
    out(
      'Pinned engine revision:       ${activeManifest.flutterEngineRevision}',
    );
    out(
      'Compatible Dart SDK version:  ${activeManifest.compatibleDartSdkVersion}',
    );
    return 0;
  }
}
