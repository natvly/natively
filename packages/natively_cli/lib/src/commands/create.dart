import 'dart:io';

import '../command_runner.dart';
import 'pub.dart';
import 'shared_host.dart';

/// Generates a hosted project using the installed SDK.
class CreateCommand extends NativelyCommand {
  const CreateCommand({this.sdkRoot});

  final Directory? sdkRoot;

  static const _androidTemplatePackage = 'com.natively.counter';

  @override
  String get name => 'create';
  @override
  String get description => 'Create a shared-SDK Natively project.';
  @override
  String get usage =>
      'natively create <directory> [--output <parent>] [--org <reverse-dns>] [--no-pub]';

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
    final write = onOut ?? print;
    write('Creating project ${parsed.appName}...');
    final project = await execute(
      appName: parsed.appName,
      outputDir: parsed.outputDir,
      organization: parsed.organization,
    );
    final count = project
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .length;
    final path = parsed.outputDir == null
        ? parsed.appName
        : '${parsed.outputDir}/${parsed.appName}';
    final shellPath = RegExp(r'^[a-zA-Z0-9_./-]+$').hasMatch(path)
        ? path
        : "'${path.replaceAll("'", "'\\''")}'";

    if (parsed.resolvePackages) {
      write('Resolving dependencies in `$path`...');
      final status = await PubCommand(
        project: project,
        sdkRoot: sdkRoot,
      ).run(['get'], onErr: onErr);
      if (status != 0) {
        (onErr ?? print)(
          'Project files are in $path. Retry with cd $shellPath && natively pub get.',
        );
        return status;
      }
      write('Got dependencies in `$path`.');
    }

    write('Wrote $count files.\n');
    write('All done!\n');
    write('To run your application:\n');
    write('  \$ cd $shellPath');
    if (!parsed.resolvePackages) write(r'  $ natively pub get');
    write(r'  $ natively run');
    write('\nYour application code is in $path/lib/main.dart.');
    return 0;
  }

  Future<Directory> execute({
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
    final installation = await resolveSharedSdk(sdkRoot: sdkRoot);
    final version = installation.version;
    const sdk = '.dart_tool/natively';
    final inventory = File('${installation.sdk.path}/templates.list');
    // 0.1.1 predates the standalone starter. Do not copy its demo inventory.
    final legacy =
        version == '0.1.1' &&
        !Directory('${installation.sdk.path}/templates/app').existsSync();
    final source = legacy ? installation.source : installation.sdk;
    final files = legacy
        ? Directory('${source.path}/templates/app')
              .listSync(recursive: true, followLinks: false)
              .whereType<File>()
              .map((file) => file.path.substring(source.path.length + 1))
        : inventory.readAsLinesSync();

    target.parent.createSync(recursive: true);
    final staging = target.parent.createTempSync('.natively-create-');
    try {
      const prefix = 'templates/app/';
      for (final path in files) {
        if (!path.startsWith(prefix) || path.split('/').contains('..')) {
          throw StateError('Unexpected SDK template path: $path');
        }
        final destination = path
            .substring(prefix.length)
            .replaceFirst(RegExp(r'\.tmpl$'), '');
        _copy(
          File('${source.path}/$path'),
          File('${staging.path}/$destination'),
        );
      }
      for (final required in [
        'pubspec.yaml',
        'lib/main.dart',
        'lib/src/app.dart',
        'ios/Runner.xcodeproj/project.pbxproj',
        'android/app/build.gradle.kts',
      ]) {
        if (!File('${staging.path}/$required').existsSync()) {
          throw StateError(
            'Incomplete Natively app template. Missing $required.',
          );
        }
      }

      final pubspec = File('${staging.path}/pubspec.yaml');
      pubspec.writeAsStringSync(
        pubspec
            .readAsStringSync()
            .replaceAll('{{projectName}}', name)
            .replaceAll('{{frameworkVersion}}', version),
      );
      File('${staging.path}/.natively-host').writeAsStringSync('shared-v1\n');
      Directory('${staging.path}/assets').createSync(recursive: true);
      final iosAssetBundle = Directory(
        '${staging.path}/ios/Runner/NativelyAssets',
      )..createSync(recursive: true);
      File('${iosAssetBundle.path}/.gitkeep').writeAsStringSync('');
      for (final file in staging.listSync(recursive: true).whereType<File>()) {
        final path = file.path.replaceAll('\\', '/');
        if (!RegExp(
          r'\.(swift|kt|kts|xml|plist|pbxproj|txt|cpp)$',
        ).hasMatch(path)) {
          continue;
        }
        var text = file.readAsStringSync();
        text = text
            .replaceAll('../../../native/ios', '../$sdk/native/ios')
            .replaceAll(
              '../../../../native/android',
              '../../$sdk/native/android',
            )
            .replaceAll(_androidTemplatePackage, applicationId)
            .replaceAll('com.natively.example.counter', applicationId)
            .replaceAll(RegExp(r'\s*DEVELOPMENT_TEAM = [^;]+;'), '');
        if (legacy && path.endsWith('/project.pbxproj')) {
          text = text
              .split('\n')
              .where((line) => !line.contains('NativelyColor.swift'))
              .join('\n');
        }
        if (legacy && path.endsWith('/app/build.gradle.kts')) {
          text = text
              .split('\n')
              .where((line) => !line.contains('refresh-dependencies.gradle'))
              .join('\n');
        }
        if (path.endsWith('/AndroidManifest.xml')) {
          text = text.replaceFirst(
            'android:label="Counter"',
            'android:label="${_xmlEscape(displayName)}"',
          );
        }
        if (path.endsWith('/Runner/Info.plist')) {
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
        if (path.endsWith('/cpp/CMakeLists.txt')) {
          text = text.replaceAll('../../../../../../..', '../../../../../$sdk');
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
      File('${staging.path}/README.md').writeAsStringSync(
        '# $basename\n\nRun `natively run` to start the app.\n\n'
        'After cloning or creating with `--no-pub`, run `natively pub get` first.\n',
      );
      if (target.existsSync()) target.deleteSync();
      return staging.renameSync(target.path);
    } finally {
      if (staging.existsSync()) staging.deleteSync(recursive: true);
    }
  }

  _CreateArguments? _parseArguments(List<String> args) {
    final resolvePackages = !args.contains('--no-pub');
    args = args.where((arg) => arg != '--no-pub').toList();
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
      resolvePackages: resolvePackages,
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
    required this.resolvePackages,
    required this.appName,
    required this.outputDir,
    required this.organization,
  });

  final String appName;
  final bool resolvePackages;
  final String? outputDir;
  final String organization;
}
