// LayoutOwner scheduling benchmark harness.
//
// Measures large dirty layout sets without adding timing thresholds to tests.

import 'dart:io';

import 'package:natively_layout/natively_layout.dart';

class _BenchmarkLayoutNode extends LayoutNode {
  int layoutCount = 0;

  @override
  void performLayout() {
    layoutCount++;
    size = constraints!.smallest;
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  LayoutOwner Scheduling Benchmark');
  stdout.writeln('========================================================\n');

  const sizes = [1, 100, 1000, 10000];

  _runBenchmark(size: 100);

  stdout.writeln(
    '| Dirty Layout Nodes | Schedule Time | Flush Time | Total Time | Layouts |',
  );
  stdout.writeln(
    '|-------------------:|--------------:|-----------:|-----------:|--------:|',
  );

  for (final size in sizes) {
    final result = _runBenchmark(size: size);
    stdout.writeln(
      '| ${size.toString().padLeft(18)} | '
      '${result.scheduleTimeUs.toStringAsFixed(1).padLeft(11)} μs | '
      '${result.flushTimeUs.toStringAsFixed(1).padLeft(8)} μs | '
      '${result.totalTimeUs.toStringAsFixed(1).padLeft(8)} μs | '
      '${result.layouts.toString().padLeft(7)} |',
    );
  }
  stdout.writeln();
}

class _BenchmarkResult {
  const _BenchmarkResult({
    required this.scheduleTimeUs,
    required this.flushTimeUs,
    required this.totalTimeUs,
    required this.layouts,
  });

  final double scheduleTimeUs;
  final double flushTimeUs;
  final double totalTimeUs;
  final int layouts;
}

_BenchmarkResult _runBenchmark({required int size}) {
  final owner = LayoutOwner();
  final nodes = <_BenchmarkLayoutNode>[];
  const constraints = BoxConstraints.tightFor(width: 10, height: 10);

  // Independent attached nodes are sufficient to stress queue selection. They
  // all become their own relayout boundary after this initial layout pass.
  for (var i = 0; i < size; i++) {
    final node = _BenchmarkLayoutNode();
    node.attach(owner);
    node.layout(constraints);
    nodes.add(node);
  }

  final scheduleWatch = Stopwatch()..start();
  for (final node in nodes) {
    node.markNeedsLayout();
  }
  scheduleWatch.stop();

  final flushWatch = Stopwatch()..start();
  final layouts = owner.flushLayout(maxIterations: size * 2);
  flushWatch.stop();

  final scheduleUs = scheduleWatch.elapsedMicroseconds.toDouble();
  final flushUs = flushWatch.elapsedMicroseconds.toDouble();
  return _BenchmarkResult(
    scheduleTimeUs: scheduleUs,
    flushTimeUs: flushUs,
    totalTimeUs: scheduleUs + flushUs,
    layouts: layouts,
  );
}
