// Unified performance benchmark runner for Natively.
//
// Executes dirty element scheduling, dirty layout scheduling, and native
// snapshot/diff benchmarks. Wall-clock output is informational only.

import 'dart:io';

import 'dirty_queue_benchmark.dart' as dirty_queue;
import 'layout_owner_benchmark.dart' as layout_owner;
import 'native_diff_benchmark.dart' as native_diff;

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Natively Performance Benchmarks (Pre-Phase-4)');
  stdout.writeln('========================================================\n');

  dirty_queue.main();
  stdout.writeln();
  layout_owner.main();
  stdout.writeln();
  native_diff.main();
}
