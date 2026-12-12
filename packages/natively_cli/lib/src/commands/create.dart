import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../command_runner.dart';
import '../manifest/runtime_manifest.dart';

/// Generates a hosted project from an installed SDK or a checkout snapshot.
class CreateCommand extends NativelyCommand {
  const CreateCommand();

  static const _androidTemplatePackage = 'com.natively.counter';

  @override
  String get name => 'create';
  @override
  String get description => 'Create a self-contained Natively Counter project.';
  @override
  String get usage =>
      'natively create <directory> [--output <parent>] [--org <reverse-dns>]';

  @override
  Future<int> run(
    List<String> args, {
    void Function(String)? onOut,
    void Function(String)? onErr,
  }) async {
    final parsed = _parseArguments(args);
    if (parsed == null) {
      (onErr ?? print)('Usage: $usage');
      return 1;
    }
    await execute(
      appName: parsed.appName,
      outputDir: parsed.outputDir,
      organization: parsed.organization,
    );
    (onOut ?? print)(
      'Created ${parsed.appName}. Run natively pub get, then natively run.',
    );
    return 0;
  }

  Future<void> execute({
    required String appName,
    String? outputDir,
    String organization = 'com.example',
  }) async {
    final target = Directory(
      outputDir == null ? appName : '$outputDir/$appName',
    ).absolute;
    final basename = target.uri.pathSegments.where((s) => s.isNotEmpty).last;
    var name = basename.toLowerCase().replaceAll(RegExp('[^a-z0-9_]'), '_');
    if (!RegExp('^[a-z]').hasMatch(name)) name = 'app_$name';

    // Dart package names and native application identifiers have different
    // grammars. Keep the snake_case Dart package name, but derive an
    // underscore-free reverse-DNS identifier for Android and iOS.
    final identifierSegment = name.replaceAll('_', '');
    final normalizedOrganization = _validateOrganization(organization);
    final applicationId = '$normalizedOrganization.$identifierSegment';
    final displayName = _displayName(basename);
    if (target.existsSync() && target.listSync().isNotEmpty) {
      throw StateError('Target directory is not empty: ${target.path}');
    }
    final package = await Isolate.resolvePackageUri(
      Uri.parse('package:natively_cli/natively_cli.dart'),
    );
    if (package == null || package.scheme != 'file') {
      throw StateError('Natively CLI source distribution is unavailable.');
    }
    final source = File.fromUri(package).parent.parent.parent.parent;
    final templates = File('${source.path}/templates.list');
    final hosted = templates.existsSync();
    final sdk = hosted ? '.dart_tool/natively' : 'natively_sdk';
    final inventory = hosted
        ? null
        : Process.runSync('git', [
            'ls-files',
            '-z',
            '--cached',
            '--others',
            '--exclude-standard',
            'examples/counter/ios',
            'examples/counter/android',
            'native',
            'tool/native_navigation_probe/shared',
          ], workingDirectory: source.path);
    if (inventory != null &&
        (inventory.exitCode != 0 || inventory.stdout.toString().isEmpty)) {
      throw StateError(
        'This pre-release CLI requires its matching Natively source distribution.',
      );
    }
    target.parent.createSync(recursive: true);
    final staging = target.parent.createTempSync('.natively-create-');
    try {
      for (final path
          in hosted
              ? templates.readAsLinesSync()
              : inventory!.stdout
                    .toString()
                    .split('\u0000')
                    .where((p) => p.isNotEmpty)) {
        if (path.endsWith('natively_spike_jni.cpp')) continue;
        final sourceFile = File('${source.path}/$path');

        // `git ls-files --cached` can still report an index entry after the
        // working-tree file has been renamed but before that rename is staged.
        // The local source distribution intentionally snapshots the working
        // tree, so ignore stale index entries and include untracked replacements.
        if (!sourceFile.existsSync()) continue;

        final destination = path.startsWith('examples/counter/')
            ? path.substring('examples/counter/'.length)
            : 'natively_sdk/$path';
        _copy(sourceFile, File('${staging.path}/$destination'));
      }
      if (hosted) {
        final version = RuntimeManifest.canonical.nativelyVersion;
        File('${staging.path}/pubspec.yaml').writeAsStringSync('''name: $name
publish_to: none
version: 0.1.0+1
environment:
  sdk: ^3.12.0
dependencies:
  natively: $version
  natively_widgets: $version

natively:
  assets:
    - assets/
''');
        File('${staging.path}/.natively-host').writeAsStringSync('shared-v1\n');
      } else {
        final packages = <String>[];
        for (final directory in Directory(
          '${source.path}/packages',
        ).listSync().whereType<Directory>()) {
          final packageName = directory.uri.pathSegments
              .where((s) => s.isNotEmpty)
              .last;
          if (packageName == 'natively_cli' ||
              packageName == 'natively_plugins') {
            continue;
          }
          packages.add(packageName);

          // A package's pubspec may declare bundled files under `assets/`
          // (fonts, `natively.assets`); they ship with its sources.
          for (final root in ['lib', 'assets']) {
            final sources = Directory('${directory.path}/$root');
            if (!sources.existsSync()) continue;
            for (final file
                in sources
                    .listSync(recursive: true, followLinks: false)
                    .whereType<File>()) {
              _copy(
                file,
                File(
                  '${staging.path}/natively_sdk/packages/$packageName/${file.path.substring(directory.path.length + 1)}',
                ),
              );
            }
          }
          for (final file in directory.listSync().whereType<File>()) {
            final name = file.uri.pathSegments.last;
            if (RegExp(r'^(LICENSE|NOTICE|THIRD_PARTY)').hasMatch(name)) {
              _copy(
                file,
                File(
                  '${staging.path}/natively_sdk/packages/$packageName/$name',
                ),
              );
            }
          }
          final manifest = File(
            '${staging.path}/natively_sdk/packages/$packageName/pubspec.yaml',
          );
          manifest.writeAsStringSync(
            File(
              '${directory.path}/pubspec.yaml',
            ).readAsStringSync().replaceAll('resolution: workspace\n', ''),
          );
        }
        packages.sort();
        File('${staging.path}/pubspec.yaml').writeAsStringSync('''name: $name
publish_to: none
version: 0.1.0+1
environment:
  sdk: ^3.12.0
dependencies:
  natively: any
  natively_widgets: any
dependency_overrides:
${packages.map((p) => '  $p:\n    path: natively_sdk/packages/$p').join('\n')}

natively:
  assets:
    - assets/
''');
      }
      Directory('${staging.path}/assets').createSync(recursive: true);
      final iosAssetBundle = Directory(
        '${staging.path}/ios/Runner/NativelyAssets',
      )..createSync(recursive: true);
      File('${iosAssetBundle.path}/.gitkeep').writeAsStringSync('');
      for (final file in Directory(
        '${source.path}/examples/counter/lib',
      ).listSync().whereType<File>()) {
        _copy(file, File('${staging.path}/lib/${file.uri.pathSegments.last}'));
      }
      // The interactive example may launch a development surface. Generated
      // applications retain the canonical Counter acceptance entry point.
      File(
        '${staging.path}/lib/main.dart',
      ).renameSync('${staging.path}/lib/counter_app.dart');
      final counterEntry = File(
        '${staging.path}/lib/counter_acceptance_main.dart',
      ).readAsStringSync().replaceAll("'main.dart'", "'counter_app.dart'");
      File('${staging.path}/lib/main.dart').writeAsStringSync(
        "export 'counter_app.dart' show CounterApp;\n$counterEntry",
      );
      for (final file in Directory(
        '${staging.path}/lib',
      ).listSync().whereType<File>()) {
        file.writeAsStringSync(
          file.readAsStringSync().replaceAll(
            'package:counter/',
            'package:$name/',
          ),
        );
      }
      for (final file in staging.listSync(recursive: true).whereType<File>()) {
        if (!RegExp(
          r'\.(swift|kt|kts|xml|plist|pbxproj|txt|cpp)$',
        ).hasMatch(file.path)) {
          continue;
        }
        var text = file.readAsStringSync();
        text = text
            .replaceAll('../../../native/ios', '../$sdk/native/ios')
            .replaceAll(
              '../../../../native/android',
              '../../$sdk/native/android',
            )
            .replaceAll(
              '../../../../tool/native_navigation_probe/shared',
              '../../$sdk/tool/native_navigation_probe/shared',
            )
            .replaceAll(_androidTemplatePackage, applicationId)
            .replaceAll('com.natively.example.counter', applicationId)
            .replaceAll(RegExp(r'\s*DEVELOPMENT_TEAM = [^;]+;'), '');
        if (file.path.endsWith('/natively_android_jni.cpp')) {
          text = text.replaceAll(
            'Java_com_natively_counter_MainActivity_',
            'Java_${applicationId.replaceAll('.', '_')}_MainActivity_',
          );
        }
        if (file.path.endsWith('/AndroidManifest.xml')) {
          text = text.replaceFirst(
            'android:label="Counter"',
            'android:label="${_xmlEscape(displayName)}"',
          );
        }
        if (file.path.endsWith('/Runner/Info.plist')) {
          text = text
              .replaceFirst(
                '<key>CFBundleDisplayName</key>\n\t<string>Counter</string>',
                '<key>CFBundleDisplayName</key>\n\t<string>${_xmlEscape(displayName)}</string>',
              )
              .replaceFirst(
                '<key>CFBundleName</key>\n\t<string>counter</string>',
                '<key>CFBundleName</key>\n\t<string>$identifierSegment</string>',
              );
        }
        if (file.path.endsWith('/cpp/CMakeLists.txt')) {
          text = text.replaceAll('../../../../../../..', '../../../../../$sdk');
        }
        if (hosted && file.path.endsWith('/cpp/CMakeLists.txt')) {
          final prefix =
              'Java_${applicationId.replaceAll(".", "_")}_MainActivity_';
          text += '\ntarget_compile_definitions(natively_android PRIVATE\n';
          for (final suffix in [
            'BeginHost',
            'EndHost',
            'Capture',
            'RejectMalformedInitial',
          ]) {
            text +=
                '  Java_com_natively_counter_MainActivity_nativeIngress$suffix=${prefix}nativeIngress$suffix\n';
          }
          text += ')\n';
        }
        file.writeAsStringSync(text);
      }

      _relocateAndroidLauncherPackage(
        staging: staging,
        applicationId: applicationId,
      );

      File('${staging.path}/.gitignore').writeAsStringSync(
        'build/\n'
        '.dart_tool/\n'
        'android/local.properties\n'
        'android/.gradle/\n'
        'android/app/src/main/assets/natively_assets/\n'
        'ios/Flutter/Generated.xcconfig\n'
        'ios/Flutter/flutter_export_environment.sh\n'
        'ios/Runner/NativelyAssets/*\n'
        '!ios/Runner/NativelyAssets/.gitkeep\n',
      );
      if (hosted) {
        File('${staging.path}/README.md').writeAsStringSync(
          '# $basename\n\nRun `natively pub get`, then `natively run`.\n',
        );
      } else {
        File('${staging.path}/analysis_options.yaml').writeAsStringSync(
          'analyzer:\n  exclude:\n    - natively_sdk/**/hot_restart_real.dart\n',
        );
        final revision = Process.runSync('git', [
          'rev-parse',
          'HEAD',
        ], workingDirectory: source.path);
        File('${staging.path}/natively_sdk/provenance.json').writeAsStringSync(
          jsonEncode({
            'sourceRevision': revision.stdout.toString().trim(),
            'kind': 'local-source-snapshot',
            'note': 'Includes the local working tree; not a published release.',
          }),
        );
        File('${staging.path}/README.md').writeAsStringSync(
          '# $basename\n\n'
          'Local Natively source snapshot (ADR-0010).\n\n'
          'Run `natively pub get`, then `natively build apk` or '
          '`natively build ios --simulator`.\n\n'
          'Declare bundled files under `natively.assets` in pubspec.yaml. '
          '`natively run` and `natively build` sync them to both native targets.\n',
        );
        for (final file in source.listSync().whereType<File>()) {
          if (RegExp(
            r'^(LICENSE|NOTICE|THIRD_PARTY)',
          ).hasMatch(file.uri.pathSegments.last)) {
            _copy(
              file,
              File(
                '${staging.path}/natively_sdk/${file.uri.pathSegments.last}',
              ),
            );
          }
        }
      }
      if (target.existsSync()) target.deleteSync();
      staging.renameSync(target.path);
    } finally {
      if (staging.existsSync()) staging.deleteSync(recursive: true);
    }
  }

  _CreateArguments? _parseArguments(List<String> args) {
    if (args.isEmpty || args.first.startsWith('--')) return null;

    String? outputDir;
    var organization = 'com.example';
    var organizationSeen = false;
    var index = 1;
    while (index < args.length) {
      final option = args[index];
      if (option != '--output' && option != '--org') return null;
      if (index + 1 >= args.length || args[index + 1].startsWith('--')) {
        return null;
      }
      final value = args[index + 1];
      if (option == '--output') {
        if (outputDir != null) return null;
        outputDir = value;
      } else {
        if (organizationSeen) return null;
        organizationSeen = true;
        organization = value;
      }
      index += 2;
    }

    return _CreateArguments(
      appName: args.first,
      outputDir: outputDir,
      organization: organization,
    );
  }

  String _validateOrganization(String value) {
    final organization = value.trim().toLowerCase();
    final reverseDns = RegExp(r'^[a-z][a-z0-9]*(?:\.[a-z][a-z0-9]*)+$');
    if (!reverseDns.hasMatch(organization)) {
      throw ArgumentError.value(
        value,
        'organization',
        'Expected reverse-DNS notation such as com.example or com.acme',
      );
    }
    return organization;
  }

  String _displayName(String basename) {
    final words = basename
        .trim()
        .split(RegExp(r'[\s_-]+'))
        .where((word) => word.isNotEmpty);
    final display = words
        .map(
          (word) => '${word.substring(0, 1).toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
    return display.isEmpty ? 'Natively App' : display;
  }

  String _xmlEscape(String value) => value
      .replaceAll('&', '&amp;')
      .replaceAll('"', '&quot;')
      .replaceAll("'", '&apos;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');

  void _relocateAndroidLauncherPackage({
    required Directory staging,
    required String applicationId,
  }) {
    final sourcePackagePath = _androidTemplatePackage.replaceAll('.', '/');
    final targetPackagePath = applicationId.replaceAll('.', '/');
    if (sourcePackagePath == targetPackagePath) return;

    final sourceDirectory = Directory(
      '${staging.path}/android/app/src/main/kotlin/$sourcePackagePath',
    );
    if (!sourceDirectory.existsSync()) {
      throw StateError(
        'Android launcher template package is missing: '
        '${sourceDirectory.path}',
      );
    }

    final targetDirectory = Directory(
      '${staging.path}/android/app/src/main/kotlin/$targetPackagePath',
    )..createSync(recursive: true);

    for (final entity in sourceDirectory.listSync(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File) continue;
      final relativePath = entity.path.substring(
        sourceDirectory.path.length + 1,
      );
      _copy(entity, File('${targetDirectory.path}/$relativePath'));
    }

    sourceDirectory.deleteSync(recursive: true);
    _deleteEmptyParents(
      sourceDirectory.parent,
      stopAt: Directory('${staging.path}/android/app/src/main/kotlin'),
    );
  }

  void _deleteEmptyParents(Directory directory, {required Directory stopAt}) {
    var current = directory;
    while (current.path != stopAt.path &&
        current.existsSync() &&
        current.listSync().isEmpty) {
      final parent = current.parent;
      current.deleteSync();
      current = parent;
    }
  }

  void _copy(File source, File target) {
    target.parent.createSync(recursive: true);
    source.copySync(target.path);
  }
}

class _CreateArguments {
  const _CreateArguments({
    required this.appName,
    required this.outputDir,
    required this.organization,
  });

  final String appName;
  final String? outputDir;
  final String organization;
}
