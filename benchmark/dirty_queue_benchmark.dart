// ProductionDirtyQueue benchmark harness.
//
// Measures scheduling and flush elapsed time across varying dirty set sizes.

import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';

class _BenchmarkElement extends Element {
  _BenchmarkElement({required int depth, required Widget widget})
    : super(widget) {
    _depthOverride = depth;
  }

  int _depthOverride = 0;

  @override
  int get depth => _depthOverride;

  void simulateMount() {
    mount(null, null);
    performRebuild();
  }
}

class _BenchmarkWidget extends Widget {
  const _BenchmarkWidget();

  @override
  Element createElement() => throw UnimplementedError();
}

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  ProductionDirtyQueue Scheduling Benchmark');
  stdout.writeln('========================================================\n');

  final sizes = [1, 100, 1000, 10000];

  // Warm up JIT
  _runBenchmark(size: 100, warmUp: true);

  stdout.writeln(
    '| Dirty Elements | Schedule Time | Flush Time | Total Time | Rebuilds |',
  );
  stdout.writeln(
    '|---------------:|--------------:|-----------:|-----------:|---------:|',
  );

  for (final size in sizes) {
    final result = _runBenchmark(size: size, warmUp: false);
    stdout.writeln(
      '| ${size.toString().padLeft(14)} | '
      '${result.scheduleTimeUs.toStringAsFixed(1).padLeft(11)} μs | '
      '${result.flushTimeUs.toStringAsFixed(1).padLeft(8)} μs | '
      '${result.totalTimeUs.toStringAsFixed(1).padLeft(8)} μs | '
      '${result.rebuilds.toString().padLeft(8)} |',
    );
  }
  stdout.writeln();
}

class _BenchmarkResult {
  _BenchmarkResult({
    required this.scheduleTimeUs,
    required this.flushTimeUs,
    required this.totalTimeUs,
    required this.rebuilds,
  });

  final double scheduleTimeUs;
  final double flushTimeUs;
  final double totalTimeUs;
  final int rebuilds;
}

_BenchmarkResult _runBenchmark({required int size, required bool warmUp}) {
  final queue = ProductionDirtyQueue();
  final elements = <_BenchmarkElement>[];

  for (var i = 0; i < size; i++) {
    final depth = (i % 30) + 1;
    final element =
        _BenchmarkElement(depth: depth, widget: const _BenchmarkWidget())
          ..assignScheduler(queue)
          ..simulateMount();
    elements.add(element);
  }

  final scheduleWatch = Stopwatch()..start();
  for (var i = 0; i < size; i++) {
    elements[i].markNeedsBuild();
  }
  scheduleWatch.stop();

  final flushWatch = Stopwatch()..start();
  final rebuilds = queue.flush(maxRebuilds: size * 2);
  flushWatch.stop();

  final scheduleUs = scheduleWatch.elapsedMicroseconds.toDouble();
  final flushUs = flushWatch.elapsedMicroseconds.toDouble();

  return _BenchmarkResult(
    scheduleTimeUs: scheduleUs,
    flushTimeUs: flushUs,
    totalTimeUs: scheduleUs + flushUs,
    rebuilds: rebuilds,
  );
}
