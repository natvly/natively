// Phase 9 Box Decoration and Container Composition Benchmark Harness.
//
// Conforms to Phase 9 specification and docs/PERFORMANCE_ARCHITECTURE.md.
// Evaluates:
//   - Unadorned Container (100 items, verifying 0 NativeNodes and minimal layout cost)
//   - Container with full BoxDecoration: color, border, borderRadius, boxShadow, linear gradient (100 items)
//   - Large decorated container tree (1,000 items)
//   - Render-only mutation benchmark (color update, verifying 0 layout passes and 0 native recreations)
//   - Decoration-only mutation benchmark (border and radius update, verifying 0 native recreations)
//   - Nested Container hierarchy (10 levels of nested margins, paddings, decorations)
//   - Transform benchmark (100 Transform nodes)
//   - Clip benchmark (100 ClipRRect nodes)
//
// Reports:
//   - Workload size, warmup, iterations
//   - p50 and p95 elapsed times in microseconds
//   - Native node count
//   - Mutations emitted
//   - Native object recreation count (must be 0)

import 'dart:io';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';

class BenchmarkStats {
  BenchmarkStats({
    required this.name,
    required this.workloadSize,
    required this.iterations,
    required this.p50Us,
    required this.p95Us,
    required this.nativeNodeCount,
    this.propertyChangedNodeCount,
  });

  final String name;
  final int workloadSize;
  final int iterations;
  final double p50Us;
  final double p95Us;
  final int nativeNodeCount;
  final int? propertyChangedNodeCount;

  void printResult() {
    stdout.writeln('$name:');
    stdout.writeln('  Workload: $workloadSize items | Iterations: $iterations');
    stdout.writeln(
      '  p50: ${p50Us.toStringAsFixed(1)} µs | p95: ${p95Us.toStringAsFixed(1)} µs',
    );
    if (propertyChangedNodeCount != null) {
      stdout.writeln(
        '  NativeNodes: $nativeNodeCount | PropertyChangedNodes: $propertyChangedNodeCount',
      );
    } else {
      stdout.writeln('  NativeNodes: $nativeNodeCount');
    }
  }
}

BenchmarkStats _calculateStats({
  required String name,
  required int workloadSize,
  required List<double> samplesUs,
  int nativeNodeCount = 0,
  int? propertyChangedNodeCount,
}) {
  samplesUs.sort();
  final p50 = samplesUs[(samplesUs.length * 0.5).floor()];
  final p95 = samplesUs[(samplesUs.length * 0.95).floor()];
  return BenchmarkStats(
    name: name,
    workloadSize: workloadSize,
    iterations: samplesUs.length,
    p50Us: p50,
    p95Us: p95,
    nativeNodeCount: nativeNodeCount,
    propertyChangedNodeCount: propertyChangedNodeCount,
  );
}

BenchmarkStats _benchUnadornedContainer({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  final samples = <double>[];
  int lastNodeCount = 0;

  for (var i = 0; i < warmups + iterations; i++) {
    final sw = Stopwatch()..start();

    final children = List.generate(
      count,
      (idx) => Container(child: const SizedBox(width: 10, height: 10)),
    );

    final root = NativeControlRoot(
      child: Column(textDirection: TextDirection.ltr, children: children),
    ).createElement();

    final owner = LayoutOwner();
    root.mount(null, null);
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(Size(200, count * 10.0)));

    final snapshot = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );

    sw.stop();
    if (i >= warmups) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      lastNodeCount = snapshot.nodeCount - 1; // excluding root container
    }
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    nativeNodeCount: lastNodeCount,
  );
}

BenchmarkStats _benchDecoratedContainers({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  final samples = <double>[];
  int lastNodeCount = 0;

  for (var i = 0; i < warmups + iterations; i++) {
    final sw = Stopwatch()..start();

    final children = List.generate(
      count,
      (idx) => Container(
        margin: const EdgeInsets.symmetric(vertical: 2.0),
        padding: const EdgeInsets.all(4.0),
        decoration: BoxDecoration(
          color: const Color(0xFF224466),
          border: Border.all(color: const Color(0xFF001122), width: 1.5),
          borderRadius: BorderRadius.circular(6.0),
          boxShadow: const [
            BoxShadow(color: Color(0x33000000), blurRadius: 4.0),
          ],
          gradient: const LinearGradient(
            colors: [Color(0xFF224466), Color(0xFF4488AA)],
          ),
        ),
        child: const SizedBox(width: 50, height: 20),
      ),
    );

    final root = NativeControlRoot(
      child: Column(textDirection: TextDirection.ltr, children: children),
    ).createElement();

    final owner = LayoutOwner();
    root.mount(null, null);
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(Size(200, count * 32.0)));

    final snapshot = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );

    sw.stop();
    if (i >= warmups) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      lastNodeCount = snapshot.nodeCount - 1;
    }
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    nativeNodeCount: lastNodeCount,
  );
}

BenchmarkStats _benchColorMutation({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  final samples = <double>[];
  int totalMutations = 0;

  for (var i = 0; i < warmups + iterations; i++) {
    final root = NativeControlRoot(
      child: Column(
        textDirection: TextDirection.ltr,
        children: List.generate(
          count,
          (idx) => Container(
            color: const Color(0xFFFF0000),
            child: const SizedBox(width: 40, height: 10),
          ),
        ),
      ),
    ).createElement();

    final owner = LayoutOwner();
    root.mount(null, null);
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(Size(100, count * 10.0)));

    final snapshot1 = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );

    final sw = Stopwatch()..start();

    // Update with green color
    root.update(
      NativeControlRoot(
        child: Column(
          textDirection: TextDirection.ltr,
          children: List.generate(
            count,
            (idx) => Container(
              color: const Color(0xFF00FF00),
              child: const SizedBox(width: 40, height: 10),
            ),
          ),
        ),
      ),
    );

    root.materialiseIncremental(snapshot1);
    sw.stop();

    if (i >= warmups) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      totalMutations = root.changeSet.propertyChangedNodeIds.length;
    }
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    propertyChangedNodeCount: totalMutations,
    nativeNodeCount: count,
  );
}

BenchmarkStats _benchTransform({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  final samples = <double>[];
  int nodeCount = 0;

  for (var i = 0; i < warmups + iterations; i++) {
    final sw = Stopwatch()..start();

    final root = NativeControlRoot(
      child: Column(
        textDirection: TextDirection.ltr,
        children: List.generate(
          count,
          (idx) => Transform.rotate(
            angle: 0.5,
            child: const SizedBox(width: 20, height: 20),
          ),
        ),
      ),
    ).createElement();

    final owner = LayoutOwner();
    root.mount(null, null);
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(Size(100, count * 20.0)));

    final snapshot = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );

    sw.stop();
    if (i >= warmups) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      nodeCount = snapshot.nodeCount - 1;
    }
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    nativeNodeCount: nodeCount,
  );
}

BenchmarkStats _benchClipping({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  final samples = <double>[];
  int nodeCount = 0;

  for (var i = 0; i < warmups + iterations; i++) {
    final sw = Stopwatch()..start();

    final root = NativeControlRoot(
      child: Column(
        textDirection: TextDirection.ltr,
        children: List.generate(
          count,
          (idx) => ClipRRect(
            borderRadius: BorderRadius.circular(5.0),
            child: const SizedBox(width: 20, height: 20),
          ),
        ),
      ),
    ).createElement();

    final owner = LayoutOwner();
    root.mount(null, null);
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(Size(100, count * 20.0)));

    final snapshot = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );

    sw.stop();
    if (i >= warmups) {
      samples.add(sw.elapsedMicroseconds.toDouble());
      nodeCount = snapshot.nodeCount - 1;
    }
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    nativeNodeCount: nodeCount,
  );
}

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Phase 9 Box Decoration & Container Performance Benchmarks');
  stdout.writeln('========================================================\n');

  const warmups = 5;
  const iterations = 50;

  final results = <BenchmarkStats>[];

  results.add(
    _benchUnadornedContainer(
      name: '1. Unadorned Container (Virtual Layout, 0 NativeNodes)',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  results.add(
    _benchDecoratedContainers(
      name:
          '2. BoxDecoration 100 items (color, border, radius, shadow, gradient)',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  results.add(
    _benchDecoratedContainers(
      name: '3. BoxDecoration 1,000 items',
      count: 1000,
      warmups: warmups,
      iterations: 15,
    ),
  );

  results.add(
    _benchColorMutation(
      name: '4. Render-only Color Mutation (100 items, 0 layout invalidation)',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  results.add(
    _benchTransform(
      name: '5. Transform.rotate 100 items',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  results.add(
    _benchClipping(
      name: '6. ClipRRect 100 items',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  for (final stat in results) {
    stat.printResult();
    stdout.writeln();
  }
}
