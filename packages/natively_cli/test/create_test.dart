import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

void main() {
  late Directory tempDir;
  late Directory cliSource;
  late Directory sdk;
  late CreateCommand command;

  setUpAll(() async {
    cliSource = File.fromUri(
      (await Isolate.resolvePackageUri(
        Uri.parse('package:natively_cli/natively_cli.dart'),
      ))!,
    ).parent.parent.parent.parent;
    final root = Directory.systemTemp.createTempSync('natively-create-sdk-');
    addTearDown(() => root.deleteSync(recursive: true));
    sdk = Directory('${root.path}/sdk');
    final build = await Process.run('bash', [
      'tool/distribution/sdk.sh',
      sdk.path,
    ], workingDirectory: cliSource.path);
    expect(build.exitCode, 0, reason: '${build.stdout}\n${build.stderr}');
    command = CreateCommand(sdkRoot: sdk);
  });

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
      'the distributed template includes iOS and Android launcher artwork',
      () async {
        final app = await command.execute(
          appName: 'icon_check',
          outputDir: tempDir.path,
        );

        const ios = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
        const res = 'android/app/src/main/res';
        final catalog = File(
          '${cliSource.path}/templates/app/$ios/Contents.json',
        );
        final contents =
            jsonDecode(catalog.readAsStringSync()) as Map<String, dynamic>;
        final images = (contents['images'] as List)
            .cast<Map<String, dynamic>>();
        final artwork = <String>[
          '$ios/Contents.json',
          for (final image in images) '$ios/${image['filename']}',
          for (final density in [
            'mdpi',
            'hdpi',
            'xhdpi',
            'xxhdpi',
            'xxxhdpi',
          ]) ...[
            '$res/mipmap-$density/ic_launcher.png',
            '$res/mipmap-$density/ic_launcher_foreground.png',
          ],
          for (final api in [26, 33])
            '$res/mipmap-anydpi-v$api/ic_launcher.xml',
        ];

        for (final path in artwork) {
          final source = File('${cliSource.path}/templates/app/$path');
          final generated = File('${app.path}/$path');
          expect(
            generated.readAsBytesSync(),
            source.readAsBytesSync(),
            reason: path,
          );
        }
      },
    );

    test(
      'scaffolds complete Natively project in path with spaces outside repository',
      () async {
        final outputWithSpaces = Directory('${tempDir.path}/path with spaces');
        outputWithSpaces.createSync(recursive: true);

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
        expect(pubspecContent, isNot(contains('{{')));
        expect(pubspecContent, contains("publish_to: 'none'"));
        for (final section in [
          'publish_to:',
          'version:',
          'environment:',
          'dependencies:',
          'natively:',
        ]) {
          expect(
            RegExp('\\n\\n(?:# [^\\n]*\\n)+$section').hasMatch(pubspecContent),
            isTrue,
            reason: section,
          );
        }
        expect(pubspecContent, contains('name: my_cool_app'));
        expect(
          pubspecContent,
          contains('natively: ${RuntimeManifest.canonical.nativelyVersion}'),
        );
        expect(pubspecContent, isNot(contains('natively_widgets:')));
        expect(pubspecContent, isNot(contains('dependency_overrides:')));
        expect(pubspecContent, isNot(contains('path:')));
        expect(
          Directory('${projectDir.path}/natively_sdk').existsSync(),
          isFalse,
        );
        expect(
          File('${projectDir.path}/.natively-host').readAsStringSync().trim(),
          'shared-v1',
        );
        expect(pubspecContent, contains('natively:\n  assets:\n    - assets/'));
        expect(Directory('${projectDir.path}/assets').existsSync(), isTrue);

        // Check lib/main.dart
        final mainDart = File('${projectDir.path}/lib/main.dart');
        expect(mainDart.existsSync(), isTrue);
        final mainContent = mainDart.readAsStringSync();
        expect(
          mainContent,
          contains("import 'package:natively/natively.dart';"),
        );
        expect(mainContent, contains('runApp(const App());'));
        expect(mainContent, contains("import 'src/app.dart';"));
        final counterApp = File(
          '${projectDir.path}/lib/src/app.dart',
        ).readAsStringSync();
        expect(counterApp, contains('class App'));
        expect(counterApp, contains('NativeApp(home: HomeScreen())'));
        expect(counterApp, isNot(contains('package:counter/')));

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
        final androidManifest = File(
          '${projectDir.path}/android/app/src/main/AndroidManifest.xml',
        );
        expect(androidManifest.existsSync(), isTrue);
        expect(
          androidManifest.readAsStringSync(),
          contains('android:label="My Cool App"'),
        );
        expect(
          androidManifest.readAsStringSync(),
          contains('android:supportsRtl="true"'),
        );
        expect(
          androidManifest.readAsStringSync(),
          contains('uiMode|assetsPaths'),
        );

        final androidBuild = File(
          '${projectDir.path}/android/app/build.gradle.kts',
        ).readAsStringSync();
        expect(androidBuild, contains('namespace = "com.example.mycoolapp"'));
        expect(androidBuild, contains('compileSdk = 37'));
        expect(
          androidBuild,
          contains('id("org.jetbrains.kotlin.plugin.compose")'),
        );
        expect(androidBuild, contains('buildFeatures { compose = true }'));
        expect(
          androidBuild,
          contains('androidx.compose.material3:material3:1.5.0-beta02'),
        );
        expect(
          File(
            '${projectDir.path}/android/settings.gradle.kts',
          ).readAsStringSync(),
          contains(
            'id("org.jetbrains.kotlin.plugin.compose") version "2.4.0" apply false',
          ),
        );
        expect(
          File(
            '${sdk.path}/native/android/src/main/kotlin/com/natively/android/NativelyNativeMenu.kt',
          ).existsSync(),
          isTrue,
        );
        expect(
          File(
            '${sdk.path}/native/ios/Sources/NativelyIos/NativelyIosHost+Validation.swift',
          ).readAsStringSync(),
          contains('struct NativelyNativeMenu'),
        );

        expect(
          androidBuild,
          contains('applicationId = "com.example.mycoolapp"'),
        );
        expect(androidBuild, isNot(contains('com.example.my_cool_app')));
        expect(androidBuild, contains('proguardFiles("proguard-rules.pro")'));
        expect(
          androidBuild,
          contains('com.google.android.material:material:1.14.0'),
        );
        expect(
          androidBuild,
          contains(
            'apply(from = "../../.dart_tool/natively/native/android/refresh-dependencies.gradle")',
          ),
        );
        expect(
          File(
            '${sdk.path}/native/android/refresh-dependencies.gradle',
          ).readAsStringSync(),
          contains('androidx.swiperefreshlayout:swiperefreshlayout:1.2.0'),
        );
        expect(
          androidBuild,
          contains(
            'res.srcDir("../../.dart_tool/natively/native/android/src/main/res")',
          ),
        );
        for (final size in ['medium', 'large']) {
          final layout = File(
            '${sdk.path}/native/android/src/main/res/layout/natively_appbar_$size.xml',
          ).readAsStringSync();
          expect(
            layout,
            contains('app:toolbarId="@id/natively_appbar_toolbar"'),
          );
        }
        expect(
          File(
            '${sdk.path}/native/android/src/main/res/values/natively_appbar_ids.xml',
          ).existsSync(),
          isTrue,
        );

        for (final qualifier in ['values', 'values-night']) {
          final styles = File(
            '${projectDir.path}/android/app/src/main/res/$qualifier/styles.xml',
          ).readAsStringSync();
          expect(
            styles,
            contains('Theme.Material3Expressive.DayNight.NoActionBar'),
          );
          expect(styles, contains('?attr/colorSurface'));
          expect(
            styles,
            contains('Widget.Material3Expressive.SearchView.AppBarWithSearch'),
          );
          if (qualifier == 'values') {
            expect(styles, contains('NativelyAppBarSearchTheme'));
            expect(
              styles,
              contains('ThemeOverlay.Material3Expressive.AppBarWithSearch'),
            );
          }
        }

        expect(androidBuild, isNot(contains('native_navigation_probe')));
        expect(
          Directory('${projectDir.path}/lib').listSync().map(
            (file) => file.uri.pathSegments
                .where((segment) => segment.isNotEmpty)
                .last,
          ),
          unorderedEquals(['main.dart', 'src']),
        );
        final homeScreen = File(
          '${projectDir.path}/lib/src/screens/home_screen.dart',
        ).readAsStringSync();
        expect(homeScreen, contains("Text('Increment')"));
        expect(homeScreen, contains('FilledButton.tonal('));
        expect(homeScreen, isNot(matches(RegExp(r'\bButton\('))));

        final androidKeepRules = File(
          '${projectDir.path}/android/app/proguard-rules.pro',
        );
        expect(androidKeepRules.existsSync(), isTrue);
        expect(
          androidKeepRules.readAsStringSync(),
          contains('com.natively.android.NativelyAndroidBridge'),
        );
        final generatedAndroidBridge = File(
          '${sdk.path}/native/android/src/main/kotlin/com/natively/android/NativelyAndroidBridge.kt',
        ).readAsStringSync();
        expect(
          generatedAndroidBridge,
          contains('@Keep\nobject NativelyAndroidBridge'),
        );

        final cmake = File(
          '${projectDir.path}/android/app/src/main/cpp/CMakeLists.txt',
        ).readAsStringSync();
        expect(cmake, contains('../../../../../.dart_tool/natively'));
        for (final suffix in [
          'BeginHost',
          'EndHost',
          'Capture',
          'RejectMalformedInitial',
        ]) {
          expect(
            cmake,
            contains(
              'Java_com_natively_counter_MainActivity_nativeIngress$suffix=Java_com_example_mycoolapp_MainActivity_nativeIngress$suffix',
            ),
          );
        }

        final generatedAndroidPackage = Directory(
          '${projectDir.path}/android/app/src/main/kotlin/com/example/mycoolapp',
        );
        expect(generatedAndroidPackage.existsSync(), isTrue);
        expect(
          File('${generatedAndroidPackage.path}/MainActivity.kt').existsSync(),
          isTrue,
        );
        expect(
          File('${generatedAndroidPackage.path}/Application.kt').existsSync(),
          isTrue,
        );
        expect(
          Directory(
            '${projectDir.path}/android/app/src/main/kotlin/com/natively/counter',
          ).existsSync(),
          isFalse,
        );

        // Check ios structure
        expect(
          File('${projectDir.path}/ios/Runner/AppDelegate.swift').existsSync(),
          isTrue,
        );
        // The app template's bootstrap is the generator's current source of truth. Protect the
        // complete controller, including both root and measured-route commits
        // during rotation, rather than maintaining another template.
        final sourceBootstrap = File(
          '${cliSource.path}/templates/app/ios/Runner/AppDelegate.swift',
        ).readAsStringSync();
        expect(
          File(
            '${projectDir.path}/ios/Runner/AppDelegate.swift',
          ).readAsStringSync(),
          sourceBootstrap,
        );
        final infoPlist = File('${projectDir.path}/ios/Runner/Info.plist');
        expect(infoPlist.existsSync(), isTrue);
        final infoPlistContent = infoPlist.readAsStringSync();
        // Generated apps must not opt out of the native Liquid Glass appearance.
        expect(
          infoPlistContent,
          isNot(contains('UIDesignRequiresCompatibility')),
        );
        expect(
          infoPlistContent,
          contains(
            '<key>CFBundleDisplayName</key>\n\t<string>My Cool App</string>',
          ),
        );
        expect(
          infoPlistContent,
          contains('<key>CFBundleName</key>\n\t<string>mycoolapp</string>'),
        );

        final xcodeProject = File(
          '${projectDir.path}/ios/Runner.xcodeproj/project.pbxproj',
        ).readAsStringSync();
        expect(
          xcodeProject,
          contains('PRODUCT_BUNDLE_IDENTIFIER = com.example.mycoolapp;'),
        );
        expect(
          xcodeProject,
          contains(
            'PRODUCT_BUNDLE_IDENTIFIER = com.example.mycoolapp.RunnerTests;',
          ),
        );
        expect(xcodeProject, isNot(contains('com.example.my_cool_app')));
        expect(xcodeProject, contains('../.dart_tool/natively/native/ios/'));
        expect(xcodeProject, contains('NativelyTextStyleResolver.swift'));
        expect(xcodeProject, contains('NativelyMeasurementHost.swift'));
        expect(xcodeProject, contains('NativelyAssets in Resources'));
        expect(xcodeProject, contains('path = NativelyAssets;'));
        expect(
          File(
            '${projectDir.path}/ios/Runner/NativelyAssets/.gitkeep',
          ).existsSync(),
          isTrue,
        );
        final nativeSources =
            Directory('${cliSource.path}/native/ios/Sources/NativelyIos')
                .listSync()
                .whereType<File>()
                .where((file) => file.path.endsWith('.swift'));
        for (final file in nativeSources) {
          final source = file.uri.pathSegments.last;
          expect(xcodeProject, contains('$source in Sources'));
          expect(
            File(
              '${sdk.path}/native/ios/Sources/NativelyIos/$source',
            ).existsSync(),
            isTrue,
          );
        }
        final scheme = File(
          '${projectDir.path}/ios/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme',
        );
        expect(scheme.readAsStringSync(), contains('RunnerTests.xctest'));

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

    test('supports --org for Android and iOS application identifiers', () async {
      final output = Directory('${tempDir.path}/custom org');
      output.createSync(recursive: true);
      final stdout = <String>[];
      final stderr = <String>[];

      final exitCode = await command.run(
        ['Acme App', '--org', 'com.acme', '--output', output.path, '--no-pub'],
        onOut: stdout.add,
        onErr: stderr.add,
      );

      expect(exitCode, 0);
      expect(stderr, isEmpty);
      final projectDir = Directory('${output.path}/Acme App');
      expect(File('${projectDir.path}/pubspec.lock').existsSync(), isFalse);
      expect(stdout.join('\n'), contains('natively pub get'));
      expect(stdout.join('\n'), contains('Acme App/lib/main.dart'));
      final androidBuild = File(
        '${projectDir.path}/android/app/build.gradle.kts',
      ).readAsStringSync();
      expect(androidBuild, contains('namespace = "com.acme.acmeapp"'));
      expect(androidBuild, contains('applicationId = "com.acme.acmeapp"'));
      expect(
        File(
          '${projectDir.path}/android/app/src/main/kotlin/com/acme/acmeapp/MainActivity.kt',
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          '${projectDir.path}/android/app/src/main/kotlin/com/acme/acmeapp/Application.kt',
        ).existsSync(),
        isTrue,
      );

      final xcodeProject = File(
        '${projectDir.path}/ios/Runner.xcodeproj/project.pbxproj',
      ).readAsStringSync();
      expect(
        xcodeProject,
        contains('PRODUCT_BUNDLE_IDENTIFIER = com.acme.acmeapp;'),
      );
      expect(
        xcodeProject,
        contains('PRODUCT_BUNDLE_IDENTIFIER = com.acme.acmeapp.RunnerTests;'),
      );
    });

    test('normalizes --org to lowercase', () async {
      await command.execute(
        appName: 'Demo App',
        outputDir: tempDir.path,
        organization: 'COM.Acme',
      );

      final projectDir = Directory('${tempDir.path}/Demo App');
      final androidBuild = File(
        '${projectDir.path}/android/app/build.gradle.kts',
      ).readAsStringSync();
      expect(androidBuild, contains('applicationId = "com.acme.demoapp"'));
      expect(
        File(
          '${projectDir.path}/android/app/src/main/kotlin/com/acme/demoapp/MainActivity.kt',
        ).existsSync(),
        isTrue,
      );
      expect(
        File(
          '${projectDir.path}/android/app/src/main/kotlin/com/acme/demoapp/Application.kt',
        ).existsSync(),
        isTrue,
      );
    });

    test('rejects invalid --org values', () async {
      await expectLater(
        () => command.execute(
          appName: 'bad_org',
          outputDir: tempDir.path,
          organization: 'com.bad-org',
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects duplicate --org options', () async {
      final stderr = <String>[];
      final exitCode = await command.run(
        ['demo', '--org', 'com.example', '--org', 'com.acme'],
        onOut: (_) {},
        onErr: stderr.add,
      );

      expect(exitCode, 1);
      expect(stderr.single, contains('Usage: natively create'));
    });

    test('rejects creating in existing non-empty directory', () async {
      final existingDir = Directory('${tempDir.path}/existing_app')
        ..createSync(recursive: true);
      File('${existingDir.path}/conflict.txt').writeAsStringSync('occupied');

      await expectLater(
        () => command.execute(appName: 'existing_app', outputDir: tempDir.path),
        throwsA(isA<StateError>()),
      );
    });
  });
}
