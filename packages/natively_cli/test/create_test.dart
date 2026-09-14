import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('natively_create_test_');
  });

  tearDown(() {
    try {
      tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });

  group('CreateCommand', () {
    test(
      'scaffolds complete Natively project in path with spaces outside repository',
      () async {
        final outputWithSpaces = Directory('${tempDir.path}/path with spaces');
        outputWithSpaces.createSync(recursive: true);

        const command = CreateCommand();
        await command.execute(
          appName: 'My Cool App',
          outputDir: outputWithSpaces.path,
        );

        final projectDir = Directory('${outputWithSpaces.path}/My Cool App');
        expect(projectDir.existsSync(), isTrue);

        // Check pubspec.yaml
        final pubspec = File('${projectDir.path}/pubspec.yaml');
        expect(pubspec.existsSync(), isTrue);
        final pubspecContent = pubspec.readAsStringSync();
        expect(pubspecContent, contains('name: my_cool_app'));
        expect(
          pubspecContent,
          contains('path: natively_sdk/packages/natively'),
        );

        // Check lib/main.dart
        final mainDart = File('${projectDir.path}/lib/main.dart');
        expect(mainDart.existsSync(), isTrue);
        final mainContent = mainDart.readAsStringSync();
        expect(
          mainContent,
          contains("import 'package:natively/natively.dart';"),
        );
        expect(mainContent, contains('runApp(const CounterApp());'));

        // Check android structure
        expect(
          File('${projectDir.path}/android/settings.gradle.kts').existsSync(),
          isTrue,
        );
        expect(
          File('${projectDir.path}/android/build.gradle.kts').existsSync(),
          isTrue,
        );
        expect(
          File('${projectDir.path}/android/app/build.gradle.kts').existsSync(),
          isTrue,
        );
        expect(
          File(
            '${projectDir.path}/android/app/src/main/AndroidManifest.xml',
          ).existsSync(),
          isTrue,
        );

        // Check ios structure
        expect(
          File('${projectDir.path}/ios/Runner/AppDelegate.swift').existsSync(),
          isTrue,
        );
        expect(
          File('${projectDir.path}/ios/Runner/Info.plist').existsSync(),
          isTrue,
        );
        expect(
          File('${projectDir.path}/ios/Flutter/Debug.xcconfig').existsSync(),
          isTrue,
        );

        // Check .gitignore
        final gitignore = File('${projectDir.path}/.gitignore');
        expect(gitignore.existsSync(), isTrue);
        expect(gitignore.readAsStringSync(), contains('local.properties'));
      },
    );

    test('rejects creating in existing non-empty directory', () async {
      final existingDir = Directory('${tempDir.path}/existing_app')
        ..createSync(recursive: true);
      File('${existingDir.path}/conflict.txt').writeAsStringSync('occupied');

      const command = CreateCommand();
      await expectLater(
        () => command.execute(appName: 'existing_app', outputDir: tempDir.path),
        throwsA(isA<StateError>()),
      );
    });
  });
}
