// Unified performance benchmark runner for Natively.
//
// Executes dirty element scheduling, dirty layout scheduling, and native
// snapshot/diff benchmarks. Wall-clock output is informational only.

import 'dart:io';

import 'box_decoration_benchmark.dart' as box_decoration_benchmark;
import 'dirty_queue_benchmark.dart' as dirty_queue;
import 'environment_benchmark.dart' as environment_benchmark;
import 'flex_benchmark.dart' as flex_benchmark;
import 'ios_transport_benchmark.dart' as ios_transport;
import 'layout_owner_benchmark.dart' as layout_owner;
import 'native_diff_benchmark.dart' as native_diff;
import 'scrolling_benchmark.dart' as scrolling_benchmark;
import 'stack_benchmark.dart' as stack_benchmark;
import 'text_measurement_benchmark.dart' as text_measurement;

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Natively Performance Benchmarks');
  stdout.writeln('========================================================\n');

  dirty_queue.main();
  stdout.writeln();
  layout_owner.main();
  stdout.writeln();
  native_diff.main();
  stdout.writeln();
  ios_transport.main();
  stdout.writeln();
  text_measurement.main();
  stdout.writeln();
  flex_benchmark.main();
  stdout.writeln();
  stack_benchmark.main();
  stdout.writeln();
  box_decoration_benchmark.main();
  stdout.writeln();
  environment_benchmark.main();
  stdout.writeln();
  scrolling_benchmark.main();
}
