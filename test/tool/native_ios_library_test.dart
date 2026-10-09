import 'dart:io';

import 'package:test/test.dart';

import '../../tool/native_ios_library.dart';

void main() {
  test('discovered Debug product must exist at the Swift output path', () {
    final directory = Directory.systemTemp.createTempSync(
      'natively-swift-bin-',
    );
    addTearDown(() => directory.deleteSync(recursive: true));

    final commands = <List<String>>[];
    ProcessResult runSwift(List<String> arguments) {
      commands.add(arguments);
      final output = arguments.contains('--show-bin-path')
          ? '${directory.path}\n'
          : '';
      return ProcessResult(1, 0, output, '');
    }

    expect(
      () => prepareNativeIosLibrary(runSwift: runSwift),
      throwsA(
        isA<StateError>().having(
          (error) => error.toString(),
          'missing library diagnostic',
          allOf(contains(directory.path), contains('missing native library')),
        ),
      ),
    );
    expect(commands, [
      ['build', '--package-path', 'native/ios', '--configuration', 'debug'],
      [
        'build',
        '--package-path',
        'native/ios',
        '--configuration',
        'debug',
        '--show-bin-path',
      ],
    ]);
  }, skip: !Platform.isMacOS);

  test('incompatible explicit override fails without a fallback build', () {
    final directory = Directory.systemTemp.createTempSync('natively-old-host-');
    addTearDown(() => directory.deleteSync(recursive: true));

    final source = File('${directory.path}/old.c')
      ..writeAsStringSync(
        'unsigned int natively_ios_abi_version(void) { return 5; }',
      );
    final library = File('${directory.path}/libNativelyIos.dylib');
    final compile = Process.runSync('clang', [
      '-dynamiclib',
      source.path,
      '-o',
      library.path,
    ]);
    expect(compile.exitCode, 0, reason: '${compile.stdout}\n${compile.stderr}');

    var buildAttempted = false;
    ProcessResult runSwift(List<String> arguments) {
      buildAttempted = true;
      return ProcessResult(1, 1, '', 'unexpected Swift build: $arguments');
    }

    expect(
      () => prepareNativeIosLibrary(
        explicitPath: library.path,
        runSwift: runSwift,
      ),
      throwsA(
        isA<StateError>().having(
          (error) => error.toString(),
          'stale library diagnostic',
          allOf(
            contains(library.path),
            contains('natively_ios_navigation_epoch'),
          ),
        ),
      ),
    );
    expect(buildAttempted, isFalse);
  }, skip: !Platform.isMacOS);

  test('Swift build failure stops before output discovery', () {
    final commands = <List<String>>[];
    ProcessResult runSwift(List<String> arguments) {
      commands.add(arguments);
      return ProcessResult(1, 31, '', 'native compile failed');
    }

    expect(
      () => prepareNativeIosLibrary(runSwift: runSwift),
      throwsA(
        isA<StateError>().having(
          (error) => error.toString(),
          'build failure diagnostic',
          allOf(
            contains('native compile failed'),
            contains('exit 31'),
            contains('--configuration debug'),
          ),
        ),
      ),
    );
    expect(commands, hasLength(1));
  }, skip: !Platform.isMacOS);
}
