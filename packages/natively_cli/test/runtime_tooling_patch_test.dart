import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:natively_cli/src/runtime/runtime_tooling_patch.dart';
import 'package:test/test.dart';

import 'support/runtime_fixture.dart';

void main() {
  late Directory temp;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('runtime patch tests ');
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test('embedded patch bytes match the declared Git blob digest', () {
    final patch = File('${temp.path}/correction.patch')
      ..writeAsStringSync(runtimeToolingPatch);
    final result = Process.runSync('git', ['hash-object', patch.path]);
    expect(result.exitCode, 0);
    expect(result.stdout.toString().trim(), runtimeToolingPatchDigest);
    expect(
      RuntimeManifest.canonical.toolingPatchDigest,
      runtimeToolingPatchDigest,
    );
  });

  test('interactive run help identifies the Natively command', () {
    final additions = runtimeToolingPatch
        .split('\n')
        .where((line) => line.startsWith('+'))
        .join('\n');
    expect(
      additions,
      contains("logger.printStatus('Natively run key commands.')"),
    );
    expect(
      additions,
      contains(
        'Detach (terminate "natively run" but leave application running).',
      ),
    );
    expect(additions, isNot(contains('Flutter run key commands.')));
    expect(additions, isNot(contains('terminate "flutter run"')));
    expect(additions, contains('The DevTools debugger and profiler'));
    expect(additions, contains('Open DevTools.'));
    expect(additions, contains('natively config --clear-ios-signing-settings'));
    expect(additions, isNot(contains('flutter config ')));
    expect(additions, isNot(contains('Flutter DevTools')));
  });

  for (final settings in [
    {'diff.noprefix': 'true'},
    {'diff.mnemonicPrefix': 'true'},
    {'diff.relative': 'true'},
    {'color.diff': 'always'},
    {'diff.context': '0', 'diff.interHunkContext': '20'},
    {
      'diff.noprefix': 'true',
      'diff.mnemonicPrefix': 'true',
      'diff.relative': 'true',
      'color.diff': 'always',
      'diff.algorithm': 'histogram',
      'diff.indentHeuristic': 'false',
      'diff.suppressBlankEmpty': 'true',
    },
  ]) {
    test('patch verification ignores presentation settings $settings', () {
      final source = Directory('${temp.path}/sdk');
      createRuntimeFixture(source);
      final patch = _syntheticPatch(source);
      final digest = _patchDigest(temp, patch);
      for (final entry in settings.entries) {
        _git(source, ['config', entry.key, entry.value]);
      }

      applyRuntimeToolingPatch(source, patch: patch, expectedDigest: digest);
      expect(runtimeToolingDiff(source.path), patch);
      expect(File('${temp.path}/tooling.patch').existsSync(), isFalse);

      // Already-patched sources are accepted, without leaving a patch artefact.
      applyRuntimeToolingPatch(source, patch: patch, expectedDigest: digest);
      expect(File('${temp.path}/tooling.patch').existsSync(), isFalse);

      File(
        '${source.path}/.gitignore',
      ).writeAsStringSync('unexpected tracked edit\n', mode: FileMode.append);
      expect(runtimeToolingDiff(source.path), isNot(patch));
      expect(
        () => applyRuntimeToolingPatch(
          source,
          patch: patch,
          expectedDigest: digest,
        ),
        throwsStateError,
      );
    });
  }

  for (final fixture in [
    (name: 'algorithm', setting: 'diff.algorithm', value: 'histogram'),
    (name: 'indent', setting: 'diff.indentHeuristic', value: 'false'),
  ]) {
    test('${fixture.setting} fixture detects unpinned diff output', () {
      final source = Directory('${temp.path}/sdk');
      createRuntimeFixture(source);
      final file = File('${source.path}/repeated-blocks.txt');
      const fixtureDirectory = 'test/fixtures/runtime_diff';
      final directory = Directory(fixtureDirectory).existsSync()
          ? fixtureDirectory
          : 'packages/natively_cli/$fixtureDirectory';
      final before = File(
        '$directory/${fixture.name}.before.txt',
      ).readAsStringSync();
      final after = File(
        '$directory/${fixture.name}.after.txt',
      ).readAsStringSync();
      file.writeAsStringSync(before);
      _git(source, ['add', 'repeated-blocks.txt']);
      _git(source, [
        '-c',
        'user.name=Test',
        '-c',
        'user.email=test@example.invalid',
        'commit',
        '-m',
        'Repeated-line diff fixture',
      ]);
      file.writeAsStringSync(after);

      // Capture an independent oracle, explicitly selecting the approved
      // algorithm and hunk placement before installing conflicting settings.
      final arguments = [
        'diff',
        '--no-color',
        '--no-ext-diff',
        '--no-textconv',
        '--src-prefix=a/',
        '--dst-prefix=b/',
        '--no-relative',
        '--full-index',
        '--binary',
        '--unified=3',
        'HEAD',
        '--',
      ];
      final patch = _git(source, [
        '-c',
        'diff.algorithm=myers',
        '-c',
        'diff.indentHeuristic=true',
        ...arguments,
      ]);
      _git(source, ['config', fixture.setting, fixture.value]);
      expect(
        _git(source, arguments),
        isNot(patch),
        reason: 'The fixture must expose this setting without the safeguard.',
      );
      expect(runtimeToolingDiff(source.path), patch);

      file.writeAsStringSync(before);
      final digest = _patchDigest(temp, patch);
      applyRuntimeToolingPatch(source, patch: patch, expectedDigest: digest);
      expect(file.readAsStringSync(), after);
      expect(runtimeToolingDiff(source.path), patch);
      applyRuntimeToolingPatch(source, patch: patch, expectedDigest: digest);
      expect(File('${temp.path}/tooling.patch').existsSync(), isFalse);
    });
  }

  test('temporary patch is removed on digest and application failures', () {
    final source = Directory('${temp.path}/sdk');
    createRuntimeFixture(source);
    final patch = _syntheticPatch(source);
    expect(
      () => applyRuntimeToolingPatch(
        source,
        patch: patch,
        expectedDigest: 'wrong',
      ),
      throwsStateError,
    );
    expect(File('${temp.path}/tooling.patch').existsSync(), isFalse);
    expect(runtimeToolingDiff(source.path), isEmpty);

    final inapplicable = patch.replaceAll('exit 0', 'absent context');
    expect(
      () => applyRuntimeToolingPatch(
        source,
        patch: inapplicable,
        expectedDigest: _patchDigest(temp, inapplicable),
      ),
      throwsStateError,
    );
    expect(File('${temp.path}/tooling.patch').existsSync(), isFalse);
    expect(runtimeToolingDiff(source.path), isEmpty);
  });

  test('unknown patch identities fail before provisioning', () {
    final manifest = RuntimeManifest.fromJson({
      ...RuntimeManifest.canonical.toJson(),
      'toolingPatchDigest': '0000000000000000000000000000000000000000',
    });
    expect(manifest.validate, throwsStateError);
  });

  test('patched and unpatched generations have distinct identities', () {
    final original = RuntimeManifest.fromJson({
      ...RuntimeManifest.canonical.toJson(),
      'toolingPatchDigest': null,
    });
    expect(original.runtimeId, isNot(RuntimeManifest.canonical.runtimeId));
    expect(original.toJson(), isNot(contains('toolingPatchDigest')));
  });

  for (final dirtySource in [false, true]) {
    test(
      'patch failure preserves active generation (dirty: $dirtySource)',
      () async {
        final source = Directory('${temp.path}/source');
        final original = createRuntimeFixture(source);
        final cache = RuntimeCache(cacheRoot: '${temp.path}/cache');
        final active = await cache.ensureRuntime(
          original,
          localSourceOverride: source.path,
        );
        final patched = RuntimeManifest.fromJson({
          ...original.toJson(),
          'toolingPatchDigest': runtimeToolingPatchDigest,
        });
        if (dirtySource) {
          File(
            '${source.path}/bin/flutter',
          ).writeAsStringSync('# unrelated edit\n', mode: FileMode.append);
        }

        // This synthetic SDK intentionally lacks the pinned source files.
        // Neither an inapplicable patch nor an unrelated edit may be activated.
        await expectLater(
          cache.ensureRuntime(patched, localSourceOverride: source.path),
          throwsA(
            isA<StateError>().having(
              (error) => error.message,
              'failure cause',
              dirtySource
                  ? equals(
                      'Runtime source has changes outside the approved tooling patch.',
                    )
                  : startsWith('Cannot apply approved runtime tooling patch:'),
            ),
          ),
        );
        expect(cache.verifyRuntime(original), isTrue);
        expect(
          cache.getFlutterZeroDir(original).resolveSymbolicLinksSync(),
          active,
        );
        expect(Directory(active).existsSync(), isTrue);
        expect(cache.verifyRuntime(patched), isFalse);
      },
    );
  }
}

String _git(Directory source, List<String> arguments) {
  final result = Process.runSync(
    'git',
    arguments,
    workingDirectory: source.path,
  );
  expect(result.exitCode, 0, reason: result.stderr.toString());
  return result.stdout.toString();
}

String _syntheticPatch(Directory source) {
  final file = File('${source.path}/bin/flutter');
  final original = file.readAsStringSync();
  file.writeAsStringSync(original.replaceFirst('exit 0', 'exit 1'));
  // Independent Git output captured before hostile configuration is installed.
  final patch = _git(source, [
    '-c',
    'color.diff=false',
    '-c',
    'diff.noprefix=false',
    '-c',
    'diff.mnemonicPrefix=false',
    'diff',
    '--full-index',
    '--binary',
    'HEAD',
  ]);
  file.writeAsStringSync(original);
  return patch;
}

String _patchDigest(Directory temp, String patch) {
  final file = File('${temp.path}/digest-input.patch')
    ..writeAsStringSync(patch);
  final result = Process.runSync('git', ['hash-object', file.path]);
  expect(result.exitCode, 0);
  return result.stdout.toString().trim();
}
