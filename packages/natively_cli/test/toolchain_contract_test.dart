import 'dart:io';

import 'package:natively_cli/natively_cli.dart';
import 'package:test/test.dart';

void main() {
  test(
    'native flag fails explicitly without claiming Dart tests are acceptance',
    () async {
      final errors = <String>[];
      expect(
        await const TestCommand().run(['--native'], onErr: errors.add),
        64,
      );
      expect(errors.single, contains('connectedDebugAndroidTest'));
    },
  );

  for (final version in [
    '3.11.9 (stable)',
    '3.14.0-95.1.beta (beta)',
    '4.0.0 (stable)',
  ]) {
    test('rejects incompatible development SDK $version', () {
      final temp = Directory.systemTemp.createTempSync('dart version test ');
      try {
        final executable = File('${temp.path}/dart')
          ..writeAsStringSync('#!/bin/sh\necho "Dart SDK version: $version"\n');
        Process.runSync('chmod', ['+x', executable.path]);
        expect(
          () => NativelyCommand.developmentDart(executable: executable.path),
          throwsStateError,
        );
      } finally {
        temp.deleteSync(recursive: true);
      }
    });
  }

  test('selects the development SDK independently of PATH', () {
    final running = Platform.resolvedExecutable;
    expect(NativelyCommand.developmentDart(executable: running), running);
    expect(
      NativelyCommand.developmentDart(),
      Platform.environment['NATIVELY_DART'] ?? running,
    );
  });
}
