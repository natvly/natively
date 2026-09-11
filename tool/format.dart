// tool/format.dart
//
// Canonical code formatter for Natively.
// Formats Natively-owned canonical Dart source locations while strictly
// isolating and excluding the Phase -1 Flutter Zero runtime spike application.

import 'dart:io';

/// Authoritative canonical Dart source locations owned by Natively.
/// Excludes Phase -1 runtime spike app (spikes/flutter_zero/spike_app/**).
const List<String> canonicalDartSourcePaths = ['packages', 'test', 'tool'];

void main(List<String> args) {
  final checkOnly =
      args.contains('--check') ||
      (args.contains('--output=none') &&
          args.contains('--set-exit-if-changed'));

  final formatArgs = <String>[
    'format',
    if (checkOnly) ...['--output=none', '--set-exit-if-changed'],
    ...canonicalDartSourcePaths,
  ];

  final result = Process.runSync(Platform.resolvedExecutable, formatArgs);
  if ((result.stdout as String).isNotEmpty) {
    stdout.write(result.stdout);
  }
  if ((result.stderr as String).isNotEmpty) {
    stderr.write(result.stderr);
  }
  exit(result.exitCode);
}
