// tool/verify.dart
//
// Unified local verification script for Natively.
// Runs the complete repository verification pipeline:
// 1. Dependency resolution
// 2. Code formatting check
// 3. Static analysis & lints
// 4. Module boundary verification
// 5. Clean-room repository hygiene
// 6. Test suites (root, conformance, and packages)

import 'dart:io';

import 'native_ios_library.dart';

void main(List<String> args) {
  final stopwatch = Stopwatch()..start();

  stdout.writeln('========================================================');
  stdout.writeln('  Natively Verification Pipeline');
  stdout.writeln('========================================================\n');

  final steps = <String, List<String>>{
    '1. Dependency Resolution': ['pub', 'get'],
    '2. Code Formatting Check': ['run', 'tool/format.dart', '--check'],
    '3. Strict Static Analysis': ['analyze', '--fatal-infos'],
    '4. Module Boundary Validation': ['run', 'tool/verify_architecture.dart'],
    '5. Repository Hygiene Validation': ['run', 'tool/verify_hygiene.dart'],
    '6. Root Architecture Tests': ['test'],
    '7. Conformance Harness Tests': ['test', 'tool/conformance'],
  };

  for (final entry in steps.entries) {
    if (entry.key == '6. Root Architecture Tests' && Platform.isMacOS) {
      stdout.write('Running 6a. macOS Native Test Library Build... ');
      final native = prepareNativeIosLibrary();
      stdout.writeln('PASSED (${native.library.path})');

      _runStep(
        entry.key,
        entry.value,
        environment: {'NATIVELY_IOS_TEST_LIBRARY': native.library.path},
      );
      continue;
    }
    _runStep(entry.key, entry.value);
  }

  // Run all package tests
  stdout.writeln('\n[Step 8] Running Package Tests...');
  final packagesDir = Directory('packages');
  if (packagesDir.existsSync()) {
    final pkgDirs = packagesDir.listSync().whereType<Directory>().toList()
      ..sort((a, b) => a.path.compareTo(b.path));

    var packageTestCount = 0;
    for (final pkg in pkgDirs) {
      final testDir = Directory('${pkg.path}/test');
      if (testDir.existsSync()) {
        final pkgName = pkg.uri.pathSegments.reversed.skip(1).first;
        _runStep('  Package Test: $pkgName', [
          'test',
        ], workingDirectory: pkg.absolute.path);
        packageTestCount++;
      }
    }
    if (packageTestCount == 0) {
      stdout.writeln('  (No package test suites present)');
    }
  }

  stopwatch.stop();
  final elapsed = (stopwatch.elapsedMilliseconds / 1000).toStringAsFixed(2);
  stdout.writeln('\n========================================================');
  stdout.writeln('  ALL NATIVELY CHECKS PASSED (in ${elapsed}s)');
  stdout.writeln('========================================================\n');
}

void _runStep(
  String stepName,
  List<String> commandArgs, {
  String? executable,
  Map<String, String>? environment,
  String? workingDirectory,
}) {
  stdout.write('Running $stepName... ');
  final result = Process.runSync(
    executable ?? Platform.resolvedExecutable,
    commandArgs,
    environment: environment,
    workingDirectory: workingDirectory,
  );

  if (result.exitCode == 0) {
    stdout.writeln('PASSED');
  } else {
    stdout.writeln('FAILED (exit code ${result.exitCode})\n');
    if ((result.stdout as String).isNotEmpty) {
      stdout.writeln(result.stdout);
    }
    if ((result.stderr as String).isNotEmpty) {
      stderr.writeln(result.stderr);
    }
    exit(result.exitCode);
  }
}
