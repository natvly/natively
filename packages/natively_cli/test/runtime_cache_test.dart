import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

import 'support/runtime_fixture.dart';

void main() {
  late Directory temp;
  late RuntimeCache cache;
  const manifest = RuntimeManifest.canonical;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('natively cache tests ');
    cache = RuntimeCache(cacheRoot: '${temp.path}/cache');
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test('cache environment precedence is explicit, cache, home, user home', () {
    const env = {
      'NATIVELY_CACHE_DIR': '/cache',
      'NATIVELY_HOME': '/natively',
      'HOME': '/user',
    };
    expect(RuntimeCache.resolveCacheRoot('/explicit', env), '/explicit');
    expect(RuntimeCache.resolveCacheRoot(null, env), '/cache');
    expect(
      RuntimeCache.resolveCacheRoot(null, {
        'NATIVELY_HOME': '/natively',
        'HOME': '/user',
      }),
      '/natively/runtimes',
    );
    expect(
      RuntimeCache.resolveCacheRoot(null, {'HOME': '/user'}, windows: false),
      '/user/.natively/runtimes',
    );
  });

  test('Windows uses the profile and passes arguments directly to Dart', () {
    const profile = r'C:\Users\Test User';
    expect(
      RuntimeCache.resolveCacheRoot(null, {
        'USERPROFILE': profile,
      }, windows: true),
      '$profile/.natively/runtimes',
    );

    const sdk = r'C:\Natively Runtime\flutter-zero';
    final command = RuntimeCache.flutterCommand(sdk, [
      'run',
      '-d',
      'device',
      '--dart-define=GREETING=a b & c',
    ], windows: true);
    expect(command.executable, '$sdk/bin/cache/dart-sdk/bin/dart.exe');
    expect(command.arguments, [
      '--packages=$sdk/packages/flutter_tools/.dart_tool/package_config.json',
      '$sdk/bin/cache/flutter_tools.snapshot',
      'run',
      '-d',
      'device',
      '--dart-define=GREETING=a b & c',
    ]);
  });

  test('metadata and a launcher do not establish runtime verification', () {
    final sdk = cache.getFlutterZeroDir(manifest)..createSync(recursive: true);
    Directory('${sdk.path}/bin').createSync();
    File('${sdk.path}/bin/flutter').writeAsStringSync('#!/bin/sh\n');
    cache
        .getMetadataFile(manifest)
        .writeAsStringSync(
          '{"status":"ready","flutterZeroRevision":"${manifest.flutterZeroRevision}"}',
        );
    expect(cache.verifyRuntime(manifest), isFalse);
    cache.getMetadataFile(manifest).writeAsStringSync('invalid json');
    expect(cache.verifyRuntime(manifest), isFalse);
  });

  test(
    'failed replacement preserves installed directory byte-for-byte',
    () async {
      final installed = cache.getRuntimeDir(manifest)
        ..createSync(recursive: true);
      final marker = File('${installed.path}/previous-runtime')
        ..writeAsStringSync('keep this runtime');
      final invalidSource = Directory('${temp.path}/incomplete-source')
        ..createSync();
      await expectLater(
        cache.repairRuntime(manifest, localSourceOverride: invalidSource.path),
        throwsStateError,
      );
      expect(marker.readAsStringSync(), 'keep this runtime');
      expect(cache.listCachedRuntimes().map((d) => d.path), [installed.path]);
    },
  );

  test(
    'wrong actual checkout is rejected even with expected metadata',
    () async {
      final source = Directory('${temp.path}/wrong revision')..createSync();
      Process.runSync('git', ['init', source.path]);
      File(
        '${source.path}/tracked',
      ).writeAsStringSync('independent wrong revision');
      Process.runSync('git', ['add', '.'], workingDirectory: source.path);
      Process.runSync('git', [
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.invalid',
        'commit',
        '-m',
        'fixture',
      ], workingDirectory: source.path);
      await expectLater(
        cache.ensureRuntime(manifest, localSourceOverride: source.path),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('revision mismatch'),
          ),
        ),
      );
      expect(cache.isRuntimeInstalled(manifest), isFalse);
    },
  );
  test('provisioning streams structured artefact progress', () async {
    final source = Directory('${temp.path}/progress-source');
    final progressManifest = createRuntimeFixture(
      source,
      flutterScript: '''#!/bin/sh
printf 'Downloading runtime artefact... 25%%\\r'
printf 'Downloading runtime artefact... 100%%\\n'
exit 0
''',
    );
    final events = <RuntimeProgressEvent>[];

    await cache.repairRuntime(
      progressManifest,
      localSourceOverride: source.path,
      onProgressEvent: events.add,
    );

    expect(
      events.where((event) => event.kind == RuntimeProgressKind.stage),
      isNotEmpty,
    );
    expect(
      events.any(
        (event) =>
            event.kind == RuntimeProgressKind.process &&
            event.message.contains('25%'),
      ),
      isTrue,
    );
    expect(
      events.any(
        (event) =>
            event.kind == RuntimeProgressKind.success &&
            event.message == 'Natively runtime ready',
      ),
      isTrue,
    );
  });
}
