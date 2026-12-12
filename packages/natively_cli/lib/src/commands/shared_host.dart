import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../manifest/runtime_manifest.dart';

/// Bind only generated shared-host projects, after checking Pub's selection.
Future<void> bindSharedHost(Directory project) async {
  final marker = File('${project.path}/.natively-host');
  if (!marker.existsSync()) return;
  if (marker.readAsStringSync().trim() != 'shared-v1') {
    throw StateError(
      'Unknown Natively host contract. Check natively --version.',
    );
  }
  final package = await Isolate.resolvePackageUri(
    Uri.parse('package:natively_cli/natively_cli.dart'),
  );
  if (package == null) throw StateError('Missing Natively CLI package.');
  final sdk = File.fromUri(package).parent.parent.parent.parent;
  if (!File('${sdk.path}/templates.list').existsSync()) {
    throw StateError('This project requires the installed Natively SDK.');
  }
  final config = File('${project.path}/.dart_tool/package_config.json');
  if (!config.existsSync()) throw StateError('Run natively pub get first.');
  final data = jsonDecode(config.readAsStringSync()) as Map<String, dynamic>;
  final packages = (data['packages'] as List).cast<Map<String, dynamic>>();
  final version = RuntimeManifest.canonical.nativelyVersion;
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
    // This specific patch changed documentation without changing the host ABI.
    final priorPatch = version == '0.1.1' && resolved == 'version: 0.1.0';
    if (resolved != 'version: $version' && !priorPatch) {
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
