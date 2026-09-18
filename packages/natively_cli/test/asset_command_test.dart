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
  });
}
