import 'dart:convert';
import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

import 'support/runtime_fixture.dart';

class _ProgressRuntimeCache extends RuntimeCache {
  _ProgressRuntimeCache({required super.cacheRoot});

  @override
  Future<String> repairRuntime(
    RuntimeManifest manifest, {
    void Function(String message)? onProgress,
    RuntimeProgressCallback? onProgressEvent,
    String? localSourceOverride,
  }) async {
    onProgressEvent?.call(
      const RuntimeProgressEvent(
        kind: RuntimeProgressKind.stage,
        message: 'Downloading Flutter Zero',
        stage: 1,
        totalStages: 5,
      ),
    );
    onProgressEvent?.call(
      const RuntimeProgressEvent(
        kind: RuntimeProgressKind.process,
        message: 'Receiving objects: 50% (5/10)',
        source: 'git',
      ),
    );
    onProgressEvent?.call(
      const RuntimeProgressEvent(
        kind: RuntimeProgressKind.success,
        message: 'Natively runtime ready',
      ),
    );
    return '/tmp/natively-runtime/flutter-zero';
  }
}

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

    test('config only forwards an explicit signing reset', () async {
      final source = Directory('${tempDir.path}/source');
      final fixture = createRuntimeFixture(
        source,
        flutterScript:
            '''#!/bin/sh
if [ "\$1" = config ]; then
  echo "\$@" >> "${tempDir.path}/calls"
  exit 17
fi
exit 0
''',
      );
      await cache.ensureRuntime(fixture, localSourceOverride: source.path);
      final runner = createDefaultCommandRunner(
        cache: cache,
        manifest: fixture,
      );
      final calls = File('${tempDir.path}/calls');
      const reset = '--clear-ios-signing-settings';

      expect(await runner.run(['config', '--help']), 0);
      expect(await runner.run(['config']), 64);
      expect(await runner.run(['config', reset, '--extra']), 64);
      expect(calls.existsSync(), isFalse);

      expect(await runner.run(['config', reset]), 17);
      expect(calls.readAsLinesSync(), ['config $reset']);
    }, skip: Platform.isWindows);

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
      'machine info distinguishes an absent runtime from a verified SDK',
      () async {
        final source = Directory('${tempDir.path}/source');
        final fixture = createRuntimeFixture(source);
        final cmd = RuntimeCommand(cache: cache, manifest: fixture);
        final outLines = <String>[];
        final errLines = <String>[];

        expect(await cmd.run(['info', '--machine'], onOut: outLines.add), 0);
        final missingInfo = jsonDecode(outLines.single) as Map<String, dynamic>;
        expect(missingInfo['verified'], isFalse);
        expect(cache.isRuntimeInstalled(fixture), isFalse);

        final sdk = await cache.ensureRuntime(
          fixture,
          localSourceOverride: source.path,
        );
        outLines.clear();
        expect(
          await cmd.run(
            ['info', '--machine', '--ensure'],
            onOut: outLines.add,
            onErr: errLines.add,
          ),
          0,
        );
        final info = jsonDecode(outLines.single) as Map<String, dynamic>;
        expect(info['verified'], isTrue);
        expect(info['sdkPath'], sdk);
        final environment = info['environment'] as Map<String, dynamic>;
        expect(environment['FLUTTER_ROOT'], sdk);
        expect(
          environment['FLUTTER_PREBUILT_ENGINE_VERSION'],
          fixture.flutterEngineRevision,
        );
        expect(errLines, anyElement(contains('verified cached runtime')));
      },
    );

    test('info rejects ensure without machine output', () async {
      final errors = <String>[];
      final cmd = RuntimeCommand(cache: cache, manifest: manifest);
      expect(await cmd.run(['info', '--ensure'], onErr: errors.add), 64);
      expect(errors.single, contains('--machine'));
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

    test('repair supports deterministic no-colour progress output', () async {
      final progressCache = _ProgressRuntimeCache(cacheRoot: tempDir.path);
      final cmd = RuntimeCommand(cache: progressCache, manifest: manifest);
      final outLines = <String>[];
      final errLines = <String>[];

      final code = await cmd.run(
        ['repair', '--no-color'],
        onOut: outLines.add,
        onErr: errLines.add,
      );

      expect(code, 0);
      expect(errLines, isEmpty);
      final text = outLines.join('\n');
      expect(text, contains('Natively Runtime Setup'));
      expect(text, contains('[1/5] Downloading Flutter Zero'));
      expect(text, contains('Receiving objects: 50%'));
      expect(text, contains('Runtime successfully repaired and verified'));
      expect(text, isNot(contains('\x1B[')));
    });

    test('repair rejects unknown presentation flags', () async {
      final cmd = RuntimeCommand(cache: cache, manifest: manifest);
      final errLines = <String>[];

      final code = await cmd.run(
        ['repair', '--rainbow'],
        onOut: (_) {},
        onErr: errLines.add,
      );

      expect(code, 64);
      expect(errLines.single, contains('natively runtime repair'));
    });
  });
}
