import 'dart:io';

import 'common.dart';

/// Compiles archived Dart reproductions without changing their recorded bytes.
Future<void> main(List<String> args) => entry(() async {
  require(args.isEmpty, 'Usage: dart tool/evidence/task_sources.dart');
  final provenance =
      readJson('docs/tasks/dart_analysis_2026-11-03/provenance.json')
          as Map<String, dynamic>;
  final output = Directory('build/task-source-checks')
    ..createSync(recursive: true);
  var count = 0;

  for (final row
      in (provenance['relocations'] as List).cast<Map<String, dynamic>>()) {
    // The archived Flutter oracle runs through its maintained Flutter package.
    if (row['old_path'].toString().endsWith(
      'flutter_progress_oracle_test.dart',
    )) {
      continue;
    }
    final source = row['path'] as String;
    final result = await command([
      Platform.resolvedExecutable,
      'compile',
      'kernel',
      '--packages=.dart_tool/package_config.json',
      '-o',
      '${output.path}/${count++}.dill',
      source,
    ]);
    stdout.write(result.stdout);
    stderr.write(result.stderr);
  }
  require(count == 7, 'Historical source inventory changed');
  stdout.writeln(
    'PASS: $count archived reproductions compile with the workspace package '
    'configuration; no application/device execution or historical regeneration.',
  );
});
