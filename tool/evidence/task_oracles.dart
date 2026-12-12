import 'dart:io';

import 'common.dart';
import 'oracle.dart' show sdkDocument;

/// Runs task oracles with their own Flutter package context, without devices.
Future<void> main(List<String> args) => entry(() async {
  require(
    args.length == 2 && args.first == '--flutter',
    'Usage: dart tool/evidence/task_oracles.dart --flutter FLUTTER',
  );
  final flutter = File(args[1]).absolute.path;
  final version = await command([flutter, '--version', '--machine']);
  final sdk = sdkDocument(version.stdout as String);
  require(
    sdk['frameworkVersion'] == '3.47.2' &&
        sdk['dartSdkVersion'].toString().split(' ').first == '3.13.2' &&
        sdk['frameworkRevision'] ==
            'd3b14c876900e553bc736ca19295fc09e3853e8e' &&
        sdk['engineRevision'] == 'a804b261645ef8c13eb3d5c44a5c2fb0340c5539',
    'Wrong task oracle SDK: $sdk',
  );
  stdout.writeln(version.stdout);

  for (final task in [
    'native_circular_progress_2026-11-03',
    'app_bar_avatar_2026-11-03',
    'app_bar_composition_2026-11-03',
  ]) {
    final package = 'docs/tasks/$task/oracle';
    for (final arguments in [
      ['pub', 'get', '--enforce-lockfile'],
      ['analyze', '--no-pub', '--fatal-infos'],
      ['test', '--no-pub', '--reporter', 'expanded'],
    ]) {
      stdout.writeln('[$package] flutter ${arguments.join(' ')}');
      final result = await command([flutter, ...arguments], cwd: package);
      stdout.write(result.stdout);
      stderr.write(result.stderr);
    }
  }
});
