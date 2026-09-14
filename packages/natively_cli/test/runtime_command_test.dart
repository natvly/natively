import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

void main() {
  group('RuntimeCommand', () {
    late Directory tempDir;
    late RuntimeCache cache;
    late RuntimeManifest manifest;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('runtime_cmd_test_');
      cache = RuntimeCache(cacheRoot: tempDir.path);
      manifest = RuntimeManifest.canonical;
    });

    tearDown(() {
      try {
        tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });

    void createIncompleteRuntime(RuntimeManifest m) {
      final rtDir = cache.getRuntimeDir(m)..createSync(recursive: true);
      final fzDir = Directory('${rtDir.path}/flutter-zero/bin')
        ..createSync(recursive: true);
      File('${fzDir.path}/flutter').writeAsStringSync('#!/bin/sh\n');
      File('${rtDir.path}/metadata.json').writeAsStringSync('''{
        "status": "ready",
        "flutterZeroRevision": "${m.flutterZeroRevision}"
      }''');
    }

    test('info displays active runtime details', () async {
      createIncompleteRuntime(manifest);
      final cmd = RuntimeCommand(cache: cache, manifest: manifest);
      final outLines = <String>[];

      final code = await cmd.run(['info'], onOut: outLines.add);
      expect(code, equals(0));

      final text = outLines.join('\n');
      expect(text, contains('Active Natively Managed Runtime:'));
      expect(text, contains('Runtime ID:             ${manifest.runtimeId}'));
      expect(
        text,
        contains('Flutter Zero Revision:  ${manifest.flutterZeroRevision}'),
      );
      expect(text, contains('Installed:              Yes'));
      expect(
        text,
        contains('Integrity Status:       Corrupted/Unverified [✗]'),
      );
    });

    test(
      'verify rejects missing runtime and metadata-only installation',
      () async {
        final cmd = RuntimeCommand(cache: cache, manifest: manifest);
        final errLines = <String>[];
        final outLines = <String>[];

        // Missing runtime
        var code = await cmd.run(
          ['verify'],
          onOut: outLines.add,
          onErr: errLines.add,
        );
        expect(code, equals(1));
        expect(errLines.join('\n'), contains('is not installed'));

        // Valid runtime
        createIncompleteRuntime(manifest);
        outLines.clear();
        errLines.clear();
        code = await cmd.run(
          ['verify'],
          onOut: outLines.add,
          onErr: errLines.add,
        );
        expect(code, equals(1));
        expect(errLines.join('\n'), contains('failed integrity checks'));
      },
    );

    test('list lists cached runtimes and marks active one', () async {
      createIncompleteRuntime(manifest);
      // Create another inactive runtime directory
      Directory(
        '${cache.cacheRoot}/old_runtime_123',
      ).createSync(recursive: true);

      final cmd = RuntimeCommand(cache: cache, manifest: manifest);
      final outLines = <String>[];

      final code = await cmd.run(['list'], onOut: outLines.add);
      expect(code, equals(0));

      final text = outLines.join('\n');
      expect(text, contains('* (active) ${manifest.runtimeId}'));
      expect(text, contains('old_runtime_123'));
    });

    test(
      'prune removes inactive runtimes and preserves active runtime',
      () async {
        createIncompleteRuntime(manifest);
        final oldDir = Directory('${cache.cacheRoot}/old_runtime_123')
          ..createSync(recursive: true);

        final cmd = RuntimeCommand(cache: cache, manifest: manifest);
        final outLines = <String>[];

        final code = await cmd.run(['prune'], onOut: outLines.add);
        expect(code, equals(0));

        expect(oldDir.existsSync(), isFalse);
        expect(cache.getRuntimeDir(manifest).existsSync(), isTrue);

        final text = outLines.join('\n');
        expect(text, contains('Pruned 1 inactive runtime(s)'));
        expect(
          text,
          contains('active runtime "${manifest.runtimeId}" was preserved'),
        );
      },
    );

    test('prune --force removes active runtime', () async {
      createIncompleteRuntime(manifest);

      final cmd = RuntimeCommand(cache: cache, manifest: manifest);
      final outLines = <String>[];

      final code = await cmd.run(['prune', '--force'], onOut: outLines.add);
      expect(code, equals(0));

      expect(cache.getRuntimeDir(manifest).existsSync(), isFalse);
      final text = outLines.join('\n');
      expect(text, contains('WARNING: "--force" specified'));
      expect(text, contains('Pruned 1 cached runtime(s)'));
    });
  });
}
