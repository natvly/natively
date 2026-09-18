import 'dart:convert';
import 'dart:io';

void main(List<String> args) async {
  var flutterPath = '/Users/binemmanuel/development/flutter/bin/flutter';
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--flutter' && i + 1 < args.length) {
      flutterPath = args[i + 1];
    }
  }

  stdout.writeln('Checking Flutter binary: $flutterPath');
  final versionProcess = await Process.run(flutterPath, [
    '--version',
    '--machine',
  ]);
  if (versionProcess.exitCode != 0) {
    stderr.writeln('Failed to run flutter --version: ${versionProcess.stderr}');
    exit(1);
  }

  final versionJson =
      jsonDecode(versionProcess.stdout as String) as Map<String, dynamic>;
  final frameworkVersion =
      versionJson['frameworkVersion'] ?? versionJson['flutterVersion'];
  final dartVersion = (versionJson['dartSdkVersion'] as String)
      .split(' ')
      .first;
  final frameworkRevision = versionJson['frameworkRevision'] as String;
  final engineRevision = versionJson['engineRevision'] as String;

  stdout.writeln(
    'Oracle Flutter Version: $frameworkVersion (rev: $frameworkRevision)',
  );
  stdout.writeln(
    'Oracle Dart Version: $dartVersion (engine rev: $engineRevision)',
  );

  if (frameworkVersion != '3.44.8' ||
      dartVersion != '3.12.2' ||
      frameworkRevision != '058e0af2c2b57e369d905a03ac9748b0ebf543c6' ||
      engineRevision != '0cd610717bde95fd88343c64f81c11ba4e5c0010') {
    stderr.writeln(
      'Wrong oracle SDK provenance. Required 3.44.8 / 3.12.2 with pinned revisions.',
    );
    exit(1);
  }

  final tempDir = await Directory.systemTemp.createTemp(
    'natively_container_oracle_',
  );
  stdout.writeln('Created disposable project at ${tempDir.path}');

  try {
    final testDir = Directory('${tempDir.path}/test');
    await testDir.create(recursive: true);

    final pubspec = File('${tempDir.path}/pubspec.yaml');
    await pubspec.writeAsString('''name: natively_container_oracle
environment:
  sdk: ^3.12.0

dependencies:
  flutter:
    sdk: flutter

dev_dependencies:
  flutter_test:
    sdk: flutter
''');

    final sdkJsonFile = File('${tempDir.path}/sdk.json');
    await sdkJsonFile.writeAsString(jsonEncode(versionJson));

    final templateFile = File(
      'tool/flutter_container_oracle/oracle_test.dart.template',
    );
    final targetTestFile = File('${tempDir.path}/test/oracle_test.dart');
    await templateFile.copy(targetTestFile.path);

    // Staging copy of fixtures
    final stagingDir = Directory('${tempDir.path}/fixtures');
    await stagingDir.create();
    final repoFixturesDir = Directory('tool/conformance/fixtures');
    for (final file in repoFixturesDir.listSync().whereType<File>()) {
      if (file.path.endsWith('.json')) {
        final filename = file.uri.pathSegments.last;
        await file.copy('${stagingDir.path}/$filename');
      }
    }

    stdout.writeln('Running flutter pub get...');
    final pubGet = await Process.run(flutterPath, [
      'pub',
      'get',
    ], workingDirectory: tempDir.path);
    if (pubGet.exitCode != 0) {
      stderr.writeln('flutter pub get failed: ${pubGet.stderr}');
      exit(1);
    }

    stdout.writeln('Running flutter test...');
    final testRun = await Process.run(
      flutterPath,
      ['test', '--reporter', 'expanded'],
      workingDirectory: tempDir.path,
      environment: {'CONTAINER_FIXTURES_DIR': stagingDir.path},
    );
    stdout.writeln(testRun.stdout);
    if (testRun.exitCode != 0) {
      stderr.writeln('flutter test failed:\n${testRun.stderr}');
      exit(1);
    }

    // Copy validated container fixtures back to repo
    stdout.writeln('Updating repository container fixtures...');
    for (final file in stagingDir.listSync().whereType<File>()) {
      if (file.path.endsWith('.json')) {
        final content =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        if (content['category'] == 'container') {
          final filename = file.uri.pathSegments.last;
          await file.copy('${repoFixturesDir.path}/$filename');
          stdout.writeln('  Updated $filename');
        }
      }
    }
    stdout.writeln('Container oracle generation completed successfully.');
  } finally {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  }
}
