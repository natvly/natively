import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

void main() {
  group('NativelyCommandRunner', () {
    late NativelyCommandRunner runner;
    late List<String> outLines;
    late List<String> errLines;

    setUp(() {
      runner = createDefaultCommandRunner();
      outLines = [];
      errLines = [];
    });

    test('registers all canonical commands', () {
      expect(runner.getCommand('create'), isNotNull);
      expect(runner.getCommand('upgrade'), isNotNull);
      expect(runner.getCommand('run'), isNotNull);
      expect(runner.getCommand('build'), isNotNull);
      expect(runner.getCommand('doctor'), isNotNull);
      expect(runner.getCommand('devices'), isNotNull);
      expect(runner.getCommand('clean'), isNotNull);
      expect(runner.getCommand('test'), isNotNull);
      expect(runner.getCommand('runtime'), isNotNull);
      expect(runner.getCommand('version'), isNotNull);
      expect(runner.getCommand('format'), isNotNull);
      expect(runner.getCommand('analyze'), isNotNull);
      expect(runner.getCommand('pub'), isNotNull);
    });

    test('prints usage when run with no arguments or --help', () async {
      final code = await runner.run(
        ['--help'],
        onOut: outLines.add,
        onErr: errLines.add,
      );
      expect(code, equals(0));
      expect(
        outLines.join('\n'),
        contains('Natively CLI - Cross-platform Native UI Framework'),
      );
      expect(outLines.join('\n'), contains('create'));
      expect(outLines.join('\n'), contains('doctor'));
      expect(outLines.join('\n'), contains('runtime'));
      expect(errLines, isEmpty);
    });

    test('prints command-specific help', () async {
      final code = await runner.run(
        ['doctor', '--help'],
        onOut: outLines.add,
        onErr: errLines.add,
      );
      expect(code, equals(0));
      expect(outLines.join('\n'), contains('Show diagnostic information'));
      expect(outLines.join('\n'), contains('Usage: natively doctor'));
    });

    test('build help lists application and distribution targets', () async {
      expect(
        await runner.run(
          ['build', '--help'],
          onOut: outLines.add,
          onErr: errLines.add,
        ),
        0,
      );
      expect(
        outLines.join('\n'),
        contains('natively build <apk|appbundle|ios|ipa> [arguments]'),
      );
      expect(errLines, isEmpty);
    });

    test('unsupported build target has a clear CLI error', () async {
      expect(
        await runner.run(
          ['build', 'web', '--release'],
          onOut: outLines.add,
          onErr: errLines.add,
        ),
        1,
      );
      expect(errLines.single, contains('Unsupported build target: web'));
    });

    test(
      'handles unknown command with exit code 1 and error message',
      () async {
        final code = await runner.run(
          ['unknown_cmd'],
          onOut: outLines.add,
          onErr: errLines.add,
        );
        expect(code, equals(1));
        expect(errLines.join('\n'), contains('Unknown command: "unknown_cmd"'));
      },
    );

    test(
      'version command prints Natively version and pinned revisions',
      () async {
        final code = await runner.run(
          ['version'],
          onOut: outLines.add,
          onErr: errLines.add,
        );
        expect(code, equals(0));
        final text = outLines.join('\n');
        expect(text, contains('Natively CLI version 0.2.0-beta.2'));
        expect(text, contains('Pinned Flutter Zero revision:'));
        expect(text, contains('Pinned engine revision:'));
      },
    );
  });
}
