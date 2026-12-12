import 'dart:convert';
import 'dart:io';

import 'package:yaml/yaml.dart';

/// Produces standalone package directories in dependency-first order.
/// Never publishes or modifies the workspace manifests.
void main(List<String> args) {
  if (args.length != 1) {
    throw ArgumentError('Expected a new staging directory');
  }
  final output = Directory(args.single);
  if (FileSystemEntity.typeSync(output.path, followLinks: false) !=
      FileSystemEntityType.notFound) {
    throw StateError('Staging destination already exists');
  }
  final root = File.fromUri(Platform.script).parent.parent.parent;
  final license = File('${root.path}/LICENSE');
  final runtime = File(
    '${root.path}/packages/natively_cli/lib/src/manifest/runtime_manifest.json',
  );
  final version =
      (jsonDecode(runtime.readAsStringSync())
              as Map<String, dynamic>)['nativelyVersion']
          as String;
  final manifests = <String, Map<String, dynamic>>{};
  final visiting = <String>{};

  void visit(String name) {
    if (manifests.containsKey(name)) return;
    if (!visiting.add(name)) throw StateError('Dependency cycle at $name');
    final source = File('${root.path}/packages/$name/pubspec.yaml');
    final manifest =
        jsonDecode(jsonEncode(loadYaml(source.readAsStringSync())))
            as Map<String, dynamic>;
    if (manifest['name'] != name || manifest['version'] != version) {
      throw StateError('Expected $name at SDK version $version');
    }
    final platforms = manifest['platforms'];
    if (platforms is! Map ||
        platforms.length != 2 ||
        !platforms.containsKey('ios') ||
        !platforms.containsKey('android')) {
      throw StateError('$name must declare only Android and iOS.');
    }
    final description = manifest['description'];
    if (description is! String ||
        description.trim().length < 50 ||
        description.trim().length > 180) {
      throw StateError('$name needs a description of 50 to 180 characters.');
    }
    manifest.remove('resolution');
    manifest.remove('dev_dependencies');
    if (manifest.containsKey('publish_to') ||
        manifest['repository'] != 'https://github.com/natvly/natively') {
      throw StateError('Missing hosted repository metadata for $name.');
    }
    if (!license.existsSync()) manifest['publish_to'] = 'none';
    final deps = manifest['dependencies'] as Map<String, dynamic>?;
    for (final dep in deps?.keys.toList() ?? <String>[]) {
      if (dep.startsWith('natively_')) {
        visit(dep);
        deps![dep] = "^${manifests[dep]!['version']}";
      } else if (dep == 'material_color_utilities' && deps![dep] == '0.13.0') {
        deps[dep] = '^0.13.0';
      } else if (deps![dep] is! String) {
        throw StateError('Review non-hosted dependency $name -> $dep');
      }
    }
    visiting.remove(name);
    manifests[name] = manifest;
  }

  visit('natively');
  output.createSync(recursive: true);
  for (final entry in manifests.entries) {
    final source = Directory('${root.path}/packages/${entry.key}');
    final target = Directory('${output.path}/${entry.key}')..createSync();
    for (final file
        in source
            .listSync(recursive: true, followLinks: false)
            .whereType<File>()) {
      final path = file.path.substring(source.path.length + 1);
      if (!RegExp(
        r'^(lib/|example/example\.dart$|assets/|README\.md$|CHANGELOG\.md$|LICENSE|NOTICE|THIRD_PARTY|FLUTTER_LICENSE)',
      ).hasMatch(path)) {
        continue;
      }
      if (path.split('/').any((part) => part.startsWith('.'))) continue;
      final dest = File('${target.path}/$path');
      dest.parent.createSync(recursive: true);
      file.copySync(dest.path);
    }
    if (license.existsSync()) license.copySync('${target.path}/LICENSE');
    final notice = File("${root.path}/NOTICE");
    if (notice.existsSync()) notice.copySync("${target.path}/NOTICE");
    final deps = entry.value['dependencies'] as Map<String, dynamic>?;
    final yaml = File('${source.path}/pubspec.yaml')
        .readAsStringSync()
        .replaceFirst('resolution: workspace\n', '')
        .replaceFirst(
          RegExp(r'^dev_dependencies:\n(?:  .*\n)*', multiLine: true),
          '',
        )
        .replaceAllMapped(
          RegExp(
            r'^  (natively_\w+|material_color_utilities):[^\n]*$',
            multiLine: true,
          ),
          (m) => '  ${m[1]}: ${deps![m[1]]}',
        );
    final release = license.existsSync()
        ? yaml
        : "${yaml.trimRight()}\npublish_to: none\n";
    if (jsonEncode(loadYaml(release)) != jsonEncode(entry.value)) {
      throw StateError('Unexpected manifest structure in ${entry.key}');
    }
    File('${target.path}/pubspec.yaml').writeAsStringSync(release);
    if (entry.key == 'natively') {
      // Preserve the workspace's standalone Dart boundary. The UI adapter
      // is compiled and checked by both managed native builds.
      File('${target.path}/analysis_options.yaml').writeAsStringSync(
        'analyzer:\n  exclude:\n    - lib/src/hot_restart_real.dart\n',
      );
    }
    if (!File("${target.path}/example/example.dart").existsSync()) {
      throw StateError("Missing hosted example for ${entry.key}");
    }
    final changes = File('${target.path}/CHANGELOG.md');
    if (!changes.existsSync() ||
        !changes.readAsLinesSync().contains('## ${entry.value["version"]}')) {
      throw StateError('Missing changelog entry for ${entry.key}.');
    }
    stdout.writeln(entry.key);
  }
  if (!license.existsSync()) {
    stderr.writeln('Private rehearsal only. Missing LICENSE.');
  }
}
