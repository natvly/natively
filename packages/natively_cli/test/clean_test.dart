import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

void main() {
  group('CleanCommand', () {
    late Directory projectDir;
    late Directory runtimeCacheDir;

    setUp(() {
      projectDir = Directory.systemTemp.createTempSync('natively_clean_proj_');
      runtimeCacheDir = Directory.systemTemp.createTempSync('natively_cache_');

      // Create a mock Natively project with artifact directories
      File(
        '${projectDir.path}/pubspec.yaml',
      ).writeAsStringSync('name: clean_test\n');
      Directory('${projectDir.path}/build').createSync(recursive: true);
      Directory('${projectDir.path}/.dart_tool').createSync(recursive: true);
      Directory('${projectDir.path}/ios/Pods').createSync(recursive: true);
      Directory(
        '${projectDir.path}/android/.gradle',
      ).createSync(recursive: true);

      // Create mock runtime cache
      Directory(
        '${runtimeCacheDir.path}/some_runtime_id',
      ).createSync(recursive: true);
    });

    tearDown(() {
      try {
        projectDir.deleteSync(recursive: true);
        runtimeCacheDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    test('deletes project build artifacts and preserves runtime cache', () async {
      const command = CleanCommand();
      final outLines = <String>[];

      // Execute with current directory set to projectDir
      final prevDir = Directory.current;
      try {
        Directory.current = projectDir;
        final code = await command.run([], onOut: outLines.add);
        expect(code, equals(0));

        // Artifact directories must be deleted
        expect(Directory('${projectDir.path}/build').existsSync(), isFalse);
        expect(
          Directory('${projectDir.path}/.dart_tool').existsSync(),
          isFalse,
        );
        expect(Directory('${projectDir.path}/ios/Pods').existsSync(), isFalse);
        expect(
          Directory('${projectDir.path}/android/.gradle').existsSync(),
          isFalse,
        );

        // Runtime cache MUST be completely preserved
        expect(
          Directory('${runtimeCacheDir.path}/some_runtime_id').existsSync(),
          isTrue,
        );

        final text = outLines.join('\n');
        expect(text, contains('Cleaned 4 artifact directories successfully.'));
        expect(
          text,
          contains(
            'The managed Natively runtime cache (~/.natively/runtimes) was preserved.',
          ),
        );
      } finally {
        Directory.current = prevDir;
      }
    });

    test('reports error when executed outside a Natively project', () async {
      final emptyDir = Directory.systemTemp.createTempSync('empty_dir_');
      const command = CleanCommand();
      final errLines = <String>[];

      final prevDir = Directory.current;
      try {
        Directory.current = emptyDir;
        final code = await command.run([], onErr: errLines.add);
        expect(code, equals(1));
        expect(errLines.join('\n'), contains('No pubspec.yaml found'));
      } finally {
        Directory.current = prevDir;
        emptyDir.deleteSync(recursive: true);
      }
    });
  });
}
