import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../manifest/runtime_manifest.dart';

/// An installed CLI is self-contained. A path activation uses the installer's
/// current generation, never a snapshot of the framework checkout.
Future<({Directory sdk, Directory source, String version})> resolveSharedSdk({
  Directory? sdkRoot,
}) async {
  final package = await Isolate.resolvePackageUri(
    Uri.parse('package:natively_cli/natively_cli.dart'),
  );
  if (package == null) throw StateError('Missing Natively CLI package.');
  final source = File.fromUri(package).parent.parent.parent.parent;
  if (sdkRoot == null && File('${source.path}/templates.list').existsSync()) {
    return (
      sdk: source,
      source: source,
      version: RuntimeManifest.canonical.nativelyVersion,
    );
  }

  final active =
      sdkRoot ??
      Directory("${Platform.environment['HOME']}/.natively/sdk/current");
  if (!File('${active.path}/templates.list').existsSync()) {
    throw StateError(
      'Install the Natively SDK from https://github.com/natvly/natively/releases before creating or building shared projects.',
    );
  }
  final sdk = Directory(active.resolveSymbolicLinksSync());
  final result = await Process.run('${sdk.path}/bin/natively', ['--version']);
  final version = RegExp(
    r'^Natively framework version: (\S+)$',
    multiLine: true,
  ).firstMatch(result.stdout as String)?.group(1);
  if (result.exitCode != 0 || version == null) {
    throw StateError(
      'Cannot determine the installed framework version in ${sdk.path}.',
    );
  }
  return (sdk: sdk, source: source, version: version);
}

/// Bind only generated shared-host projects, after checking Pub's selection.
Future<void> bindSharedHost(Directory project, {Directory? sdkRoot}) async {
  final marker = File('${project.path}/.natively-host');
  if (!marker.existsSync()) return;
  if (marker.readAsStringSync().trim() != 'shared-v1') {
    throw StateError(
      'Unknown Natively host contract. Check natively --version.',
    );
  }
  final (sdk: sdk, version: version, source: _) = await resolveSharedSdk(
    sdkRoot: sdkRoot,
  );
  final config = File('${project.path}/.dart_tool/package_config.json');
  if (!config.existsSync()) throw StateError('Run natively pub get first.');
  final data = jsonDecode(config.readAsStringSync()) as Map<String, dynamic>;
  final packages = (data['packages'] as List).cast<Map<String, dynamic>>();
  final requiredPackages = File('${sdk.path}/framework.list').readAsLinesSync();
  for (final name in requiredPackages) {
    final entry = packages.singleWhere(
      (entry) => entry['name'] == name,
      orElse: () => throw StateError('Missing $name. Run natively pub get.'),
    );
    final root = Directory.fromUri(
      config.uri.resolve(entry['rootUri'] as String),
    );
    final lines = File('${root.path}/pubspec.yaml').readAsLinesSync();
    final resolved = lines
        .where((line) => line.startsWith('version:'))
        .singleOrNull;
    if (resolved != 'version: $version') {
      throw StateError(
        'The installed host requires $name $version. Check pubspec.yaml and run natively pub get.',
      );
    }
  }
  final link = Link('${config.parent.path}/natively');
  if (link.existsSync() && link.targetSync() == sdk.path) return;
  if (FileSystemEntity.typeSync(link.path, followLinks: false) ==
      FileSystemEntityType.link) {
    link.updateSync(sdk.path);
  } else {
    link.createSync(sdk.path);
  }
}
