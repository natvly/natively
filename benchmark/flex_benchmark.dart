// Phase 7 Flex Layout Benchmark Harness.
//
// Conforms to Phase 7 specification and docs/PERFORMANCE_ARCHITECTURE.md.
// Evaluates:
//   - Row with 100 / 1,000 non-flex children
//   - Column with 100 / 1,000 non-flex children
//   - Mixed flex and non-flex children (100 children)
//   - Nested Flex (Column with 10 Rows of 10 children = 100 leaf nodes)
//   - Local alignment update (start -> center)
//   - Local flex factor update (1 -> 2)
//   - Flex containing cached Text measurements
//
// Reports:
//   - Workload size, warmup, iterations
//   - p50 and p95 elapsed times in microseconds
//   - Children visited
//   - Measurement crossings
//   - Mutations emitted
//   - Native object recreation count (must be 0)

import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';

class _FakeMeasurementDelegate implements IntrinsicMeasurementService {
  int crossings = 0;
  int leavesMeasured = 0;

  @override
  MeasurementResult measure(MeasurementRequest request) {
    crossings++;
    leavesMeasured++;
    return MeasurementResult(
      size: Size(
        request.content.length * (request.fontSize * 0.5),
        request.fontSize * 1.2,
      ),
    );
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    crossings++;
    leavesMeasured += requests.length;
    return requests.map((req) {
      return MeasurementResult(
        size: Size(
          req.content.length * (req.fontSize * 0.5),
          req.fontSize * 1.2,
        ),
      );
    }).toList();
  }
}

class BenchmarkStats {
  BenchmarkStats({
    required this.name,
    required this.workloadSize,
    required this.iterations,
    required this.p50Us,
    required this.p95Us,
    required this.childrenVisited,
    required this.measurementCrossings,
    required this.mutationsEmitted,
    required this.recreations,
  });

  final String name;
  final int workloadSize;
  final int iterations;
  final double p50Us;
  final double p95Us;
  final int childrenVisited;
  final int measurementCrossings;
  final int mutationsEmitted;
  final int recreations;
}

BenchmarkStats _calculateStats({
  required String name,
  required int workloadSize,
  required List<double> samplesUs,
  required int childrenVisited,
  int measurementCrossings = 0,
  int mutationsEmitted = 0,
  int recreations = 0,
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
    childrenVisited: childrenVisited,
    measurementCrossings: measurementCrossings,
    mutationsEmitted: mutationsEmitted,
    recreations: recreations,
  );
}

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Phase 7 Flex Layout Performance Benchmarks');
  stdout.writeln('========================================================\n');

  const warmups = 5;
  const iterations = 50;

  final results = <BenchmarkStats>[];

  // 1. Row with 100 non-flex children
  results.add(
    _benchNonFlex(
      name: 'Row 100 non-flex',
      direction: Axis.horizontal,
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 2. Row with 1,000 non-flex children
  results.add(
    _benchNonFlex(
      name: 'Row 1,000 non-flex',
      direction: Axis.horizontal,
      count: 1000,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 3. Column with 100 non-flex children
  results.add(
    _benchNonFlex(
      name: 'Column 100 non-flex',
      direction: Axis.vertical,
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 4. Column with 1,000 non-flex children
  results.add(
    _benchNonFlex(
      name: 'Column 1,000 non-flex',
      direction: Axis.vertical,
      count: 1000,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 5. Mixed flex and non-flex children (100 children: 50 fixed, 50 expanded)
  results.add(
    _benchMixedFlex(
      name: 'Mixed 50 fixed + 50 expanded',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 6. Nested Flex (Column with 10 Rows of 10 children = 100 leaf nodes)
  results.add(
    _benchNestedFlex(
      name: 'Nested Flex (10x10=100 leaves)',
      rows: 10,
      cols: 10,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 7. Local alignment update on 100 children
  results.add(
    _benchLocalAlignmentUpdate(
      name: 'Local alignment update (100 ch)',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 8. Local flex factor update on 100 children
  results.add(
    _benchLocalFlexFactorUpdate(
      name: 'Local flex factor update (100 ch)',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 9. Flex with cached Text measurements (50 text children)
  results.add(
    _benchFlexWithText(
      name: 'Flex with 50 cached Text measurements',
      count: 50,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  _printTable(results);
}

BenchmarkStats _benchNonFlex({
  required String name,
  required Axis direction,
  required int count,
  required int warmups,
  required int iterations,
}) {
  final constraints = direction == Axis.horizontal
      ? BoxConstraints.tight(Size(count * 20.0, 50.0))
      : BoxConstraints.tight(Size(50.0, count * 20.0));

  FlexLayoutNode buildNode() {
    final flex = FlexLayoutNode(
      textDirection: TextDirection.ltr,
      direction: direction,
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
    );
    for (var i = 0; i < count; i++) {
      final child = SizedBoxLayoutNode(width: 20, height: 20);
      child.parentData = FlexParentData();
      flex.add(child);
    }
    return flex;
  }

  // Warmup
  for (var w = 0; w < warmups; w++) {
    final flex = buildNode();
    final owner = LayoutOwner();
    flex.attach(owner);
    flex.layout(constraints);
  }

  final samples = <double>[];
  for (var iter = 0; iter < iterations; iter++) {
    final flex = buildNode();
    final owner = LayoutOwner();
    flex.attach(owner);

    final sw = Stopwatch()..start();
    flex.layout(constraints);
    sw.stop();
    samples.add(sw.elapsedMicroseconds.toDouble());
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    childrenVisited: count,
  );
}

BenchmarkStats _benchMixedFlex({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  const constraints = BoxConstraints.tightFor(width: 1000.0, height: 100.0);

  FlexLayoutNode buildNode() {
    final flex = FlexLayoutNode(
      textDirection: TextDirection.ltr,
      direction: Axis.horizontal,
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
    );
    for (var i = 0; i < count; i++) {
      final isFlex = i % 2 == 1;
      final child = SizedBoxLayoutNode(width: 10, height: 30);
      child.parentData = FlexParentData()
        ..flex = isFlex ? 1 : 0
        ..fit = isFlex ? FlexFit.tight : FlexFit.loose;
      flex.add(child);
    }
    return flex;
  }

  for (var w = 0; w < warmups; w++) {
    final flex = buildNode();
    final owner = LayoutOwner();
    flex.attach(owner);
    flex.layout(constraints);
  }

  final samples = <double>[];
  for (var iter = 0; iter < iterations; iter++) {
    final flex = buildNode();
    final owner = LayoutOwner();
    flex.attach(owner);

    final sw = Stopwatch()..start();
    flex.layout(constraints);
    sw.stop();
    samples.add(sw.elapsedMicroseconds.toDouble());
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    childrenVisited: count,
  );
}

BenchmarkStats _benchNestedFlex({
  required String name,
  required int rows,
  required int cols,
  required int warmups,
  required int iterations,
}) {
  const constraints = BoxConstraints.tightFor(width: 500.0, height: 500.0);

  FlexLayoutNode buildNode() {
    final outerColumn = FlexLayoutNode(
      textDirection: TextDirection.ltr,
      direction: Axis.vertical,
      crossAxisAlignment: CrossAxisAlignment.stretch,
    );
    for (var r = 0; r < rows; r++) {
      final innerRow = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.center,
      );
      innerRow.parentData = FlexParentData()..flex = 1;
      for (var c = 0; c < cols; c++) {
        final leaf = SizedBoxLayoutNode(width: 20, height: 20);
        leaf.parentData = FlexParentData()..flex = 1;
        innerRow.add(leaf);
      }
      outerColumn.add(innerRow);
    }
    return outerColumn;
  }

  for (var w = 0; w < warmups; w++) {
    final root = buildNode();
    final owner = LayoutOwner();
    root.attach(owner);
    root.layout(constraints);
  }

  final samples = <double>[];
  for (var iter = 0; iter < iterations; iter++) {
    final root = buildNode();
    final owner = LayoutOwner();
    root.attach(owner);

    final sw = Stopwatch()..start();
    root.layout(constraints);
    sw.stop();
    samples.add(sw.elapsedMicroseconds.toDouble());
  }

  return _calculateStats(
    name: name,
    workloadSize: rows * cols,
    samplesUs: samples,
    childrenVisited: rows + (rows * cols),
  );
}

BenchmarkStats _benchLocalAlignmentUpdate({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  const constraints = BoxConstraints.tightFor(width: 2000.0, height: 100.0);
  final flex = FlexLayoutNode(
    textDirection: TextDirection.ltr,
    direction: Axis.horizontal,
    mainAxisAlignment: MainAxisAlignment.start,
  );
  for (var i = 0; i < count; i++) {
    final child = SizedBoxLayoutNode(width: 10, height: 20);
    child.parentData = FlexParentData();
    flex.add(child);
  }
  final owner = LayoutOwner();
  flex.attach(owner);
  flex.layout(constraints);

  final samples = <double>[];
  var toggle = false;
  for (var iter = 0; iter < warmups + iterations; iter++) {
    toggle = !toggle;
    final sw = Stopwatch()..start();
    flex.mainAxisAlignment = toggle
        ? MainAxisAlignment.center
        : MainAxisAlignment.start;
    owner.flushLayout();
    sw.stop();

    if (iter >= warmups) {
      samples.add(sw.elapsedMicroseconds.toDouble());
    }
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    childrenVisited: count,
  );
}

BenchmarkStats _benchLocalFlexFactorUpdate({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  const constraints = BoxConstraints.tightFor(width: 2000.0, height: 100.0);
  final flex = FlexLayoutNode(
    textDirection: TextDirection.ltr,
    direction: Axis.horizontal,
    mainAxisAlignment: MainAxisAlignment.start,
  );
  for (var i = 0; i < count; i++) {
    final child = SizedBoxLayoutNode(width: 10, height: 20);
    child.parentData = FlexParentData()..flex = 1;
    flex.add(child);
  }
  final owner = LayoutOwner();
  flex.attach(owner);
  flex.layout(constraints);

  final targetChild = flex.children.first;
  final samples = <double>[];
  var toggle = false;
  for (var iter = 0; iter < warmups + iterations; iter++) {
    toggle = !toggle;
    final sw = Stopwatch()..start();
    (targetChild.parentData! as FlexParentData).flex = toggle ? 2 : 1;
    flex.markNeedsLayout();
    owner.flushLayout();
    sw.stop();

    if (iter >= warmups) {
      samples.add(sw.elapsedMicroseconds.toDouble());
    }
  }

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    childrenVisited: count,
  );
}

BenchmarkStats _benchFlexWithText({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  final delegate = _FakeMeasurementDelegate();
  final service = CachedIntrinsicMeasurementService(delegate: delegate);
  final children = <Widget>[];
  for (var i = 0; i < count; i++) {
    children.add(Text('Item $i'));
  }

  final root = NativeControlRoot(
    measurementService: service,
    child: Row(textDirection: TextDirection.ltr, children: children),
  ).createElement();

  final engine = NativelyEngine(layoutOwner: LayoutOwner());
  engine.rootElement = root;
  root.mount(null, null);
  root.layoutNode.attach(engine.layoutOwner!);
  root.layoutNode.layout(
    const BoxConstraints.tightFor(width: 2000, height: 100),
  );

  final initialSnapshot = root.materialise(root);
  engine.differ.diff(
    previous: const NativeTreeSnapshot.empty(),
    next: initialSnapshot,
  );

  final initialCrossings = delegate.crossings;

  void markIntrinsicLeaves(LayoutNode node) {
    if (node is IntrinsicLeafLayoutNode) {
      node.markNeedsLayout();
    }
    node.visitChildren(markIntrinsicLeaves);
  }

  // Force the intrinsic leaves through measurement again with identical keys.
  // The CachedIntrinsicMeasurementService must satisfy these requests without
  // invoking the delegate.
  final samples = <double>[];
  for (var iter = 0; iter < warmups + iterations; iter++) {
    final sw = Stopwatch()..start();
    markIntrinsicLeaves(root.layoutNode);
    engine.layoutOwner!.flushLayout();
    sw.stop();

    if (iter >= warmups) {
      samples.add(sw.elapsedMicroseconds.toDouble());
    }
  }
  final measuredDelegateCrossings = delegate.crossings - initialCrossings;

  // Next: verify color change produces 0 recreations and only property mutations
  final updatedChildren = <Widget>[];
  for (var i = 0; i < count; i++) {
    updatedChildren.add(
      Text('Item $i', style: const TextStyle(color: Color(0xFF112233))),
    );
  }
  root.update(
    NativeControlRoot(
      measurementService: service,
      child: Row(textDirection: TextDirection.ltr, children: updatedChildren),
    ),
  );
  engine.layoutOwner!.flushLayout();
  final updatedSnapshot = root.materialiseIncremental(initialSnapshot);
  final updateBatch = engine.differ.diff(
    previous: initialSnapshot,
    next: updatedSnapshot,
  );

  final recreations = updateBatch.mutations
      .whereType<CreateNodeMutation>()
      .length;
  final updateMutations = updateBatch.mutations.length;

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    childrenVisited: count,
    measurementCrossings: measuredDelegateCrossings,
    mutationsEmitted: updateMutations,
    recreations: recreations,
  );
}

void _printTable(List<BenchmarkStats> results) {
  stdout.writeln(
    '| Benchmark Workload                  | Size  | p50 (μs) | p95 (μs) | Visited | Crossings | Mutations | Recreations |',
  );
  stdout.writeln(
    '|:------------------------------------|------:|---------:|---------:|--------:|----------:|----------:|------------:|',
  );
  for (final r in results) {
    stdout.writeln(
      '| ${r.name.padRight(36)} | '
      '${r.workloadSize.toString().padLeft(5)} | '
      '${r.p50Us.toStringAsFixed(1).padLeft(8)} | '
      '${r.p95Us.toStringAsFixed(1).padLeft(8)} | '
      '${r.childrenVisited.toString().padLeft(7)} | '
      '${r.measurementCrossings.toString().padLeft(9)} | '
      '${r.mutationsEmitted.toString().padLeft(9)} | '
      '${r.recreations.toString().padLeft(11)} |',
    );
  }
  stdout.writeln();
}
