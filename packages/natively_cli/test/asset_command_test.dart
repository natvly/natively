import 'dart:convert';
import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

class _FakeRuntimeCache extends RuntimeCache {
  _FakeRuntimeCache({required super.cacheRoot, required this.runtimePath});

  final String runtimePath;

  @override
  Future<String> ensureRuntime(
    RuntimeManifest manifest, {
    void Function(String message)? onProgress,
    RuntimeProgressCallback? onProgressEvent,
    String? localSourceOverride,
    bool replace = false,
  }) async {
    return runtimePath;
  }
}

void main() {
  group('run/build asset integration', () {
    late Directory tempDir;
    late Directory project;
    late String runtimePath;
    late _FakeRuntimeCache cache;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync(
        'natively_asset_command_test_',
      );
      project = Directory('${tempDir.path}/app')..createSync();
      File('${project.path}/pubspec.yaml').writeAsStringSync('''
name: asset_command_test
natively:
  assets:
    - assets/
''');
      File('${project.path}/assets/demo.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync('first');
      Directory('${project.path}/android/app').createSync(recursive: true);
      Directory('${project.path}/ios/Runner').createSync(recursive: true);

      final runtime = Directory('${tempDir.path}/runtime/bin')
        ..createSync(recursive: true);
      final flutter = File('${runtime.path}/flutter')
        ..writeAsStringSync('#!/bin/sh\nexit 0\n');
      Process.runSync('chmod', ['+x', flutter.path]);
      runtimePath = runtime.parent.path;
      cache = _FakeRuntimeCache(
        cacheRoot: '${tempDir.path}/cache',
        runtimePath: runtimePath,
      );
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test(
      'run syncs assets before launching the managed runtime',
      () async {
        final output = <String>[];
        final command = RunCommand(cache: cache);

        final exitCode = await command.execute(
          workingDirectory: project.path,
          onProgress: output.add,
        );

        expect(exitCode, 0);
        expect(
          File(
            '${project.path}/android/app/src/main/assets/natively_assets/assets/demo.txt',
          ).readAsStringSync(),
          'first',
        );
        expect(
          File(
            '${project.path}/ios/Runner/NativelyAssets/assets/demo.txt',
          ).readAsStringSync(),
          'first',
        );
        expect(output, isEmpty);
        await command.execute(
          workingDirectory: project.path,
          extraArgs: const ['--verbose'],
          onProgress: output.add,
        );
        expect(output, contains('✓ Synced 1 Natively asset.'));
      },
      skip: Platform.isWindows
          ? 'The fake managed runtime uses a POSIX shell script.'
          : false,
    );

    test(
      'build resynchronises changed assets before invoking the runtime',
      () async {
        final command = BuildCommand(cache: cache);
        expect(
          await command.execute(target: 'apk', workingDirectory: project.path),
          0,
        );

        File('${project.path}/assets/demo.txt').writeAsStringSync('second');

        expect(
          await command.execute(target: 'ios', workingDirectory: project.path),
          0,
        );

        expect(
          File(
            '${project.path}/android/app/src/main/assets/natively_assets/assets/demo.txt',
          ).readAsStringSync(),
          'second',
        );
        expect(
          File(
            '${project.path}/ios/Runner/NativelyAssets/assets/demo.txt',
          ).readAsStringSync(),
          'second',
        );
      },
      skip: Platform.isWindows
          ? 'The fake managed runtime uses a POSIX shell script.'
          : false,
    );

    for (final target in ['apk', 'appbundle', 'ios', 'ipa']) {
      test(
        '$target prepares assets/links and forwards arguments, environment and failures',
        () async {
          const links =
              '{"version":1,"https":[{"origin":"https://example.com","pathPrefix":"/app"}]}';
          File('${project.path}/natively_links.json').writeAsStringSync(links);
          File('${project.path}/android/app/src/main/AndroidManifest.xml')
            ..createSync(recursive: true)
            ..writeAsStringSync('''
<manifest><application><activity android:launchMode="singleTop">
</activity></application></manifest>
''');
          File('${project.path}/ios/Runner.xcodeproj/project.pbxproj')
            ..createSync(recursive: true)
            ..writeAsStringSync('''
INFOPLIST_FILE = Runner/Info.plist;
INFOPLIST_FILE = Runner/Info.plist;
INFOPLIST_FILE = Runner/Info.plist;
''');

          File('$runtimePath/bin/flutter').writeAsStringSync(r'''#!/bin/sh
set -eu
test "$(cat android/app/src/main/assets/natively_assets/assets/demo.txt)" = first
test "$(cat ios/Runner/NativelyAssets/assets/demo.txt)" = first
grep -q 'android:host="example.com"' android/app/src/main/AndroidManifest.xml
grep -q 'applinks:example.com' ios/Runner/NativelyLinks.entitlements
grep -q 'CODE_SIGN_ENTITLEMENTS' ios/Runner.xcodeproj/project.pbxproj
printf '%s\n' "$@" > invocation.txt
printf '%s\n' "$FLUTTER_ROOT" "$FLUTTER_STORAGE_BASE_URL" "$FLUTTER_PREBUILT_ENGINE_VERSION" "$FLUTTER_REALM" > environment.txt
pwd > working-directory.txt
exit 37
''');

          final extraArgs = [
            '--release',
            '--target',
            'lib/release entry.dart',
            '--flavor=production',
            '--build-name',
            '2.3.4',
            '--build-number=42',
            '--dart-define=LABEL=with spaces',
            if (target == 'ipa') ...[
              '--export-options-plist',
              'distribution/export options.plist',
            ],
            if (target == 'appbundle') '--target-platform=android-arm64',
            if (target == 'ios') '--simulator',
          ];
          final code = await BuildCommand(cache: cache).execute(
            target: target,
            workingDirectory: project.path,
            extraArgs: extraArgs,
          );

          expect(code, 37);
          expect(File('${project.path}/invocation.txt').readAsLinesSync(), [
            'build',
            target,
            '--dart-define=NATIVELY_LINKS_BASE64=${base64Url.encode(utf8.encode(links))}',
            ...extraArgs,
          ]);
          expect(File('${project.path}/environment.txt').readAsLinesSync(), [
            runtimePath,
            RuntimeManifest.canonical.flutterStorageBaseUrl,
            RuntimeManifest.canonical.flutterEngineRevision,
            '',
          ]);
          expect(
            Directory(
              File(
                '${project.path}/working-directory.txt',
              ).readAsStringSync().trim(),
            ).resolveSymbolicLinksSync(),
            project.resolveSymbolicLinksSync(),
          );
        },
        skip: Platform.isWindows
            ? 'The fake managed runtime uses a POSIX shell script.'
            : false,
      );
    }

    test(
      'unsupported build target fails before preparing the project',
      () async {
        await expectLater(
          BuildCommand(
            cache: cache,
          ).execute(target: 'web', workingDirectory: project.path),
          throwsA(
            isA<ArgumentError>().having(
              (error) => error.message,
              'message',
              'Unsupported build target: web',
            ),
          ),
        );
        expect(
          Directory(
            '${project.path}/android/app/src/main/assets/natively_assets',
          ).existsSync(),
          isFalse,
        );
      },
    );
  });
}
