import 'dart:ffi';
import 'dart:io';

import 'package:natively_ffi/natively_ffi.dart';

typedef SwiftBuildRunner = ProcessResult Function(List<String> arguments);

/// Builds and validates the macOS Swift stub used by tests and benchmarks.
({File library, String source, String configuration}) prepareNativeIosLibrary({
  String configuration = 'debug',
  String? explicitPath,
  SwiftBuildRunner? runSwift,
}) {
  if (!Platform.isMacOS) {
    throw UnsupportedError('The iOS native library requires macOS and Swift.');
  }

  if (explicitPath != null) {
    final library = File(explicitPath).absolute;
    _validateLibrary(library, source: 'NATIVELY_IOS_TEST_LIBRARY');
    return (
      library: library,
      source: 'NATIVELY_IOS_TEST_LIBRARY override',
      configuration: 'provided library (build configuration unknown)',
    );
  }

  final swift = runSwift ?? (arguments) => Process.runSync('swift', arguments);
  final buildArguments = [
    'build',
    '--package-path',
    'native/ios',
    '--configuration',
    configuration,
  ];
  final build = swift(buildArguments);
  if (build.exitCode != 0) {
    throw StateError(
      'Swift $configuration host build failed (exit ${build.exitCode}):\n'
      '${build.stdout}\n${build.stderr}\n'
      'Run `swift ${buildArguments.join(' ')}` from the repository root.',
    );
  }

  final binPath = swift([...buildArguments, '--show-bin-path']);
  if (binPath.exitCode != 0 || (binPath.stdout as String).trim().isEmpty) {
    throw StateError(
      'Could not discover the Swift $configuration host output directory:\n'
      '${binPath.stdout}\n${binPath.stderr}\n'
      'Run `swift ${[...buildArguments, '--show-bin-path'].join(' ')}`.',
    );
  }

  final library = File(
    '${(binPath.stdout as String).trim()}/libNativelyIos.dylib',
  ).absolute;
  _validateLibrary(library, source: 'Swift $configuration build');

  return (
    library: library,
    source: 'Swift build output discovery',
    configuration: configuration,
  );
}

void _validateLibrary(File library, {required String source}) {
  if (!library.existsSync()) {
    throw StateError(
      '$source selected a missing native library: ${library.path}. '
      'Build the matching product with `swift build --package-path native/ios` '
      'or remove the incompatible override.',
    );
  }

  try {
    final dylib = DynamicLibrary.open(library.path);
    if (!dylib.providesSymbol('natively_ios_navigation_epoch')) {
      throw StateError('Missing required natively_ios_navigation_epoch export');
    }

    final bindings = NativelyFfiBindings(dylib);
    final abiVersion = bindings.abiVersion();
    if (abiVersion != nativelyWireAbiVersion) {
      throw StateError(
        'ABI $abiVersion does not match Dart ABI '
        '$nativelyWireAbiVersion',
      );
    }
  } catch (error) {
    throw StateError(
      '$source selected an incompatible native library: ${library.path}. '
      '$error. Build the matching Swift product with '
      '`swift build --package-path native/ios` or correct '
      'NATIVELY_IOS_TEST_LIBRARY.',
    );
  }
}
