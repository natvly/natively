// Unified performance benchmark runner for Natively.
//
// Executes dirty queue and native diffing benchmarks and outputs results.

import 'dart:io';

import 'dirty_queue_benchmark.dart' as dirty_queue;
import 'native_diff_benchmark.dart' as native_diff;

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Natively Performance Benchmarks (Pre-Phase-4)');
  stdout.writeln('========================================================\n');

  dirty_queue.main();
  stdout.writeln();
  native_diff.main();
}
