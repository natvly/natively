import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

import 'support/runtime_fixture.dart';

class _FailingActivationCache extends RuntimeCache {
  _FailingActivationCache({required super.cacheRoot});
  bool failActivation = false;
  @override
  void activateRuntimeLink(Link replacement, String target) {
    if (failActivation) {
      throw const FileSystemException('injected atomic rename failure');
    }
    super.activateRuntimeLink(replacement, target);
  }
}

void main() {
  late Directory temp;
  late Directory source;
  late RuntimeManifest manifest;
  late _FailingActivationCache cache;
  setUp(() {
    temp = Directory.systemTemp.createTempSync('runtime transactions ');
    source = Directory('${temp.path}/source');
    manifest = createRuntimeFixture(source);
    cache = _FailingActivationCache(cacheRoot: '${temp.path}/cache');
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test(
    'verified generation is reused, repair switches link and retains old SDK',
    () async {
      final first = await cache.ensureRuntime(
        manifest,
        localSourceOverride: source.path,
      );
      expect(cache.verifyRuntime(manifest), isTrue);
      final warm = await cache.ensureRuntime(
        manifest,
        localSourceOverride: '/does/not/exist',
      );
      expect(warm, first);
      final second = await cache.repairRuntime(
        manifest,
        localSourceOverride: source.path,
      );
      expect(second, isNot(first));
      expect(Directory(first).existsSync(), isTrue);
      expect(
        cache.getFlutterZeroDir(manifest).resolveSymbolicLinksSync(),
        second,
      );
      expect(cache.verifyRuntime(manifest), isTrue);
      cache.pruneRuntimes(activeManifest: manifest);
      expect(Directory(first).existsSync(), isFalse);
      expect(Directory(second).existsSync(), isTrue);
    },
  );

  test(
    'failed atomic rename preserves a verified runtime and selected path',
    () async {
      final previous = await cache.ensureRuntime(
        manifest,
        localSourceOverride: source.path,
      );
      cache.failActivation = true;
      await expectLater(
        cache.repairRuntime(manifest, localSourceOverride: source.path),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        cache.getFlutterZeroDir(manifest).resolveSymbolicLinksSync(),
        previous,
      );
      expect(cache.verifyRuntime(manifest), isTrue);
    },
  );

  for (final damaged in [
    '.git',
    'bin/cache/engine.stamp',
    'bin/cache/engine_stamp.json',
    'bin/cache/dart-sdk/version',
    'bin/cache/flutter_tools.snapshot',
    'bin/cache/artifacts/engine/common/flutter_patched_sdk/platform_strong.dill',
  ]) {
    test(
      'missing or incorrect $damaged is rejected without replacing valid runtime',
      () async {
        final previous = await cache.ensureRuntime(
          manifest,
          localSourceOverride: source.path,
        );
        if (damaged == '.git') {
          Directory('${source.path}/.git').deleteSync(recursive: true);
        } else {
          File('${source.path}/$damaged').writeAsStringSync('');
        }
        await expectLater(
          cache.repairRuntime(manifest, localSourceOverride: source.path),
          throwsStateError,
        );
        expect(
          cache.getFlutterZeroDir(manifest).resolveSymbolicLinksSync(),
          previous,
        );
        expect(cache.verifyRuntime(manifest), isTrue);
      },
    );
  }

  test(
    'toolchain provisioning failure preserves verified installation',
    () async {
      final previous = await cache.ensureRuntime(
        manifest,
        localSourceOverride: source.path,
      );
      File(
        '${source.path}/bin/flutter',
      ).writeAsStringSync('#!/bin/sh\nexit 12\n');
      await expectLater(
        cache.repairRuntime(manifest, localSourceOverride: source.path),
        throwsStateError,
      );
      expect(
        cache.getFlutterZeroDir(manifest).resolveSymbolicLinksSync(),
        previous,
      );
      expect(cache.verifyRuntime(manifest), isTrue);
    },
  );

  test('clone failure preserves the existing verified generation', () async {
    final previous = await cache.ensureRuntime(
      manifest,
      localSourceOverride: source.path,
    );
    source.renameSync('${source.path}.removed');
    await expectLater(cache.repairRuntime(manifest), throwsStateError);
    expect(
      cache.getFlutterZeroDir(manifest).resolveSymbolicLinksSync(),
      previous,
    );
    expect(cache.verifyRuntime(manifest), isTrue);
  });

  test('checkout failure preserves the existing verified generation', () async {
    final previous = await cache.ensureRuntime(
      manifest,
      localSourceOverride: source.path,
    );
    Directory('${source.path}/.git').deleteSync(recursive: true);
    File('${source.path}/different').writeAsStringSync('different history');
    createRuntimeFixture(source);
    await expectLater(
      cache.repairRuntime(manifest),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'checkout error',
          contains('Failed to checkout'),
        ),
      ),
    );
    expect(
      cache.getFlutterZeroDir(manifest).resolveSymbolicLinksSync(),
      previous,
    );
    expect(cache.verifyRuntime(manifest), isTrue);
  });

  test(
    'metadata write failure preserves the existing verified generation',
    () async {
      final previous = await cache.ensureRuntime(
        manifest,
        localSourceOverride: source.path,
      );
      await expectLater(
        cache.repairRuntime(
          manifest,
          localSourceOverride: source.path,
          onProgress: (message) {
            if (message == 'Writing runtime metadata...') {
              final staging = Directory(cache.cacheRoot)
                  .listSync()
                  .whereType<Directory>()
                  .singleWhere(
                    (d) => d.path.split('/').last.startsWith('.tmp_'),
                  );
              Directory('${staging.path}/metadata.json').createSync();
            }
          },
        ),
        throwsA(isA<FileSystemException>()),
      );
      expect(
        cache.getFlutterZeroDir(manifest).resolveSymbolicLinksSync(),
        previous,
      );
      expect(cache.verifyRuntime(manifest), isTrue);
    },
  );

  test(
    'retained legacy backup does not block later corruption recovery',
    () async {
      final initial = await cache.ensureRuntime(
        manifest,
        localSourceOverride: source.path,
      );
      Link(cache.getRuntimeDir(manifest).path).deleteSync();
      Directory(initial).parent.renameSync(cache.getRuntimeDir(manifest).path);
      await cache.repairRuntime(manifest, localSourceOverride: source.path);
      cache
          .getMetadataFile(manifest)
          .writeAsStringSync('corrupt after migration');
      await cache.ensureRuntime(manifest, localSourceOverride: source.path);
      expect(cache.verifyRuntime(manifest), isTrue);
      expect(
        Directory(
          '${cache.cacheRoot}/.previous_${manifest.runtimeId}',
        ).existsSync(),
        isTrue,
      );
    },
  );

  test(
    'corrupt active metadata is recovered through verified replacement',
    () async {
      final previous = await cache.ensureRuntime(
        manifest,
        localSourceOverride: source.path,
      );
      cache.getMetadataFile(manifest).writeAsStringSync('corrupt metadata');
      expect(cache.verifyRuntime(manifest), isFalse);
      final recovered = await cache.ensureRuntime(
        manifest,
        localSourceOverride: source.path,
      );
      expect(recovered, isNot(previous));
      expect(cache.verifyRuntime(manifest), isTrue);
      expect(Directory(previous).existsSync(), isTrue);
    },
  );

  test('concurrent requests select the same completed generation', () async {
    final paths = await Future.wait([
      cache.ensureRuntime(manifest, localSourceOverride: source.path),
      cache.ensureRuntime(manifest, localSourceOverride: source.path),
    ]);
    expect(paths[0], paths[1]);
    expect(cache.verifyRuntime(manifest), isTrue);
  });
}
