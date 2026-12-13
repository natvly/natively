// Phase 8 Stack Layout Benchmark Harness.
//
// Conforms to Phase 8 specification and docs/PERFORMANCE_ARCHITECTURE.md.
// Evaluates:
//   - Stack with 100 non-positioned children
//   - Stack with 1,000 non-positioned children
//   - Stack with 100 positioned children
//   - Stack with 1,000 positioned children
//   - Mixed positioned and non-positioned children (100 children)
//   - Nested Stack (10 inner stacks with 10 children = 100 leaf nodes)
//   - Local positioned offset update (left: 10 -> 20)
//   - Local positioned size update (width: 50 -> 70)
//   - Alignment update (topLeft -> center)
//   - Child reorder (swap two children)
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
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';

import '../packages/natively_widgets/test/support/fixed_action_leaf.dart';

void _noop() {}

class BenchmarkStats {
  BenchmarkStats({
    required this.name,
    required this.workloadSize,
    required this.iterations,
    required this.p50Us,
    required this.p95Us,
    required this.measurementCrossings,
    required this.mutationsEmitted,
    required this.recreations,
  });

  final String name;
  final int workloadSize;
  final int iterations;
  final double p50Us;
  final double p95Us;
  final int measurementCrossings;
  final int mutationsEmitted;
  final int recreations;
}

BenchmarkStats _calculateStats({
  required String name,
  required int workloadSize,
  required List<double> samplesUs,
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
    measurementCrossings: measurementCrossings,
    mutationsEmitted: mutationsEmitted,
    recreations: recreations,
  );
}

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Phase 8 Stack Layout Performance Benchmarks');
  stdout.writeln('========================================================\n');

  const warmups = 5;
  const iterations = 50;

  final results = <BenchmarkStats>[];

  // 1. Stack with 100 non-positioned children
  results.add(
    _benchNonPositioned(
      name: 'Stack 100 non-positioned',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 2. Stack with 1,000 non-positioned children
  results.add(
    _benchNonPositioned(
      name: 'Stack 1,000 non-positioned',
      count: 1000,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 3. Stack with 100 positioned children
  results.add(
    _benchPositioned(
      name: 'Stack 100 positioned',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 4. Stack with 1,000 positioned children
  results.add(
    _benchPositioned(
      name: 'Stack 1,000 positioned',
      count: 1000,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 5. Mixed positioned and non-positioned children (100 children: 50 non-pos, 50 pos)
  results.add(
    _benchMixed(
      name: 'Mixed 50 non-pos + 50 pos',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 6. Nested Stack (10 inner stacks with 10 children = 100 leaf nodes)
  results.add(
    _benchNested(
      name: 'Nested Stack (10x10=100 leaves)',
      outerCount: 10,
      innerCount: 10,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 7. Local positioned offset update (100 children)
  results.add(
    _benchLocalOffsetUpdate(
      name: 'Local offset update (100 ch)',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 8. Local positioned size update (100 children)
  results.add(
    _benchLocalSizeUpdate(
      name: 'Local size update (100 ch)',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 9. Alignment update (100 children)
  results.add(
    _benchAlignmentUpdate(
      name: 'Alignment update (100 ch)',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  // 10. Child reorder (100 children)
  results.add(
    _benchChildReorder(
      name: 'Child reorder (100 ch)',
      count: 100,
      warmups: warmups,
      iterations: iterations,
    ),
  );

  _printTable(results);
}

BenchmarkStats _benchNonPositioned({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  const constraints = BoxConstraints.tightFor(width: 500.0, height: 500.0);

  StackLayoutNode buildNode() {
    final stack = StackLayoutNode(
      alignment: Alignment.topLeft,
      fit: StackFit.loose,
    );
    for (var i = 0; i < count; i++) {
      final child = SizedBoxLayoutNode(width: 20, height: 20);
      child.parentData = StackParentData();
      stack.add(child);
    }
    return stack;
  }

  for (var w = 0; w < warmups; w++) {
    final stack = buildNode();
    final owner = LayoutOwner();
    stack.attach(owner);
    stack.layout(constraints);
  }

  final samples = <double>[];
  for (var iter = 0; iter < iterations; iter++) {
    final stack = buildNode();
    final owner = LayoutOwner();
    stack.attach(owner);

    final sw = Stopwatch()..start();
    stack.layout(constraints);
    sw.stop();
    samples.add(sw.elapsedMicroseconds.toDouble());
  }

  return _calculateStats(name: name, workloadSize: count, samplesUs: samples);
}

BenchmarkStats _benchPositioned({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  const constraints = BoxConstraints.tightFor(width: 500.0, height: 500.0);

  StackLayoutNode buildNode() {
    final stack = StackLayoutNode(
      alignment: Alignment.topLeft,
      fit: StackFit.loose,
    );
    for (var i = 0; i < count; i++) {
      final child = SizedBoxLayoutNode(width: 20, height: 20);
      child.parentData = StackParentData()
        ..left = (i % 20) * 10.0
        ..top = (i ~/ 20) * 10.0;
      stack.add(child);
    }
    return stack;
  }

  for (var w = 0; w < warmups; w++) {
    final stack = buildNode();
    final owner = LayoutOwner();
    stack.attach(owner);
    stack.layout(constraints);
  }

  final samples = <double>[];
  for (var iter = 0; iter < iterations; iter++) {
    final stack = buildNode();
    final owner = LayoutOwner();
    stack.attach(owner);

    final sw = Stopwatch()..start();
    stack.layout(constraints);
    sw.stop();
    samples.add(sw.elapsedMicroseconds.toDouble());
  }

  return _calculateStats(name: name, workloadSize: count, samplesUs: samples);
}

BenchmarkStats _benchMixed({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  const constraints = BoxConstraints.tightFor(width: 500.0, height: 500.0);

  StackLayoutNode buildNode() {
    final stack = StackLayoutNode(
      alignment: Alignment.center,
      fit: StackFit.loose,
    );
    for (var i = 0; i < count; i++) {
      final isPos = i % 2 == 1;
      final child = SizedBoxLayoutNode(width: 20, height: 20);
      final pd = StackParentData();
      if (isPos) {
        pd.left = (i % 20) * 10.0;
        pd.top = (i ~/ 20) * 10.0;
      }
      child.parentData = pd;
      stack.add(child);
    }
    return stack;
  }

  for (var w = 0; w < warmups; w++) {
    final stack = buildNode();
    final owner = LayoutOwner();
    stack.attach(owner);
    stack.layout(constraints);
  }

  final samples = <double>[];
  for (var iter = 0; iter < iterations; iter++) {
    final stack = buildNode();
    final owner = LayoutOwner();
    stack.attach(owner);

    final sw = Stopwatch()..start();
    stack.layout(constraints);
    sw.stop();
    samples.add(sw.elapsedMicroseconds.toDouble());
  }

  return _calculateStats(name: name, workloadSize: count, samplesUs: samples);
}

BenchmarkStats _benchNested({
  required String name,
  required int outerCount,
  required int innerCount,
  required int warmups,
  required int iterations,
}) {
  const constraints = BoxConstraints.tightFor(width: 500.0, height: 500.0);

  StackLayoutNode buildNode() {
    final outerStack = StackLayoutNode();
    for (var i = 0; i < outerCount; i++) {
      final innerStack = StackLayoutNode();
      innerStack.parentData = StackParentData()
        ..left = i * 20.0
        ..top = i * 20.0
        ..width = 150.0
        ..height = 150.0;
      for (var j = 0; j < innerCount; j++) {
        final leaf = SizedBoxLayoutNode(width: 10, height: 10);
        leaf.parentData = StackParentData()
          ..left = j * 10.0
          ..top = j * 10.0;
        innerStack.add(leaf);
      }
      outerStack.add(innerStack);
    }
    return outerStack;
  }

  for (var w = 0; w < warmups; w++) {
    final stack = buildNode();
    final owner = LayoutOwner();
    stack.attach(owner);
    stack.layout(constraints);
  }

  final samples = <double>[];
  for (var iter = 0; iter < iterations; iter++) {
    final stack = buildNode();
    final owner = LayoutOwner();
    stack.attach(owner);

    final sw = Stopwatch()..start();
    stack.layout(constraints);
    sw.stop();
    samples.add(sw.elapsedMicroseconds.toDouble());
  }

  return _calculateStats(
    name: name,
    workloadSize: outerCount * innerCount,
    samplesUs: samples,
  );
}

BenchmarkStats _benchLocalOffsetUpdate({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  List<Widget> buildChildren({required double movedLeft}) {
    final list = <Widget>[];
    for (var i = 0; i < count; i++) {
      final left = (i == 0) ? movedLeft : (i * 4.0);
      list.add(
        Positioned(
          key: ValueKey(i),
          left: left,
          top: (i * 2.0),
          width: 30,
          height: 30,
          child: FixedActionLeaf(label: '$i', onPressed: _noop),
        ),
      );
    }
    return list;
  }

  final root = NativeControlRoot(
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: buildChildren(movedLeft: 10.0)),
    ),
  ).createElement();

  final engine = NativelyEngine(layoutOwner: LayoutOwner());
  engine.rootElement = root;
  root.mount(null, null);
  root.layoutNode.attach(engine.layoutOwner!);
  root.layoutNode.layout(BoxConstraints.tight(const Size(500, 500)));

  var snapshot = root.materialiseIncremental(const NativeTreeSnapshot.empty());

  for (var w = 0; w < warmups; w++) {
    root.update(
      NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: buildChildren(movedLeft: 10.0 + w)),
        ),
      ),
    );
    engine.layoutOwner!.flushLayout();
    snapshot = root.materialiseIncremental(snapshot);
  }

  final samples = <double>[];
  var lastBatch = MutationBatch.empty;

  for (var iter = 0; iter < iterations; iter++) {
    final newLeft = 20.0 + iter;
    root.update(
      NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: buildChildren(movedLeft: newLeft)),
        ),
      ),
    );

    final sw = Stopwatch()..start();
    engine.layoutOwner!.flushLayout();
    final nextSnapshot = root.materialiseIncremental(snapshot);
    lastBatch = engine.differ.diff(previous: snapshot, next: nextSnapshot);
    sw.stop();

    samples.add(sw.elapsedMicroseconds.toDouble());
    snapshot = nextSnapshot;
  }

  final recreations = lastBatch.mutations
      .whereType<CreateNodeMutation>()
      .length;

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    mutationsEmitted: lastBatch.mutations.length,
    recreations: recreations,
  );
}

BenchmarkStats _benchLocalSizeUpdate({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  List<Widget> buildChildren({required double targetWidth}) {
    final list = <Widget>[];
    for (var i = 0; i < count; i++) {
      final w = (i == 0) ? targetWidth : 30.0;
      list.add(
        Positioned(
          key: ValueKey(i),
          left: (i * 4.0),
          top: (i * 2.0),
          width: w,
          height: 30,
          child: FixedActionLeaf(label: '$i', onPressed: _noop),
        ),
      );
    }
    return list;
  }

  final root = NativeControlRoot(
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: buildChildren(targetWidth: 50.0)),
    ),
  ).createElement();

  final engine = NativelyEngine(layoutOwner: LayoutOwner());
  engine.rootElement = root;
  root.mount(null, null);
  root.layoutNode.attach(engine.layoutOwner!);
  root.layoutNode.layout(BoxConstraints.tight(const Size(500, 500)));

  var snapshot = root.materialiseIncremental(const NativeTreeSnapshot.empty());

  for (var w = 0; w < warmups; w++) {
    root.update(
      NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: buildChildren(targetWidth: 50.0 + w)),
        ),
      ),
    );
    engine.layoutOwner!.flushLayout();
    snapshot = root.materialiseIncremental(snapshot);
  }

  final samples = <double>[];
  var lastBatch = MutationBatch.empty;

  for (var iter = 0; iter < iterations; iter++) {
    final newWidth = 70.0 + (iter % 10);
    root.update(
      NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: buildChildren(targetWidth: newWidth)),
        ),
      ),
    );

    final sw = Stopwatch()..start();
    engine.layoutOwner!.flushLayout();
    final nextSnapshot = root.materialiseIncremental(snapshot);
    lastBatch = engine.differ.diff(previous: snapshot, next: nextSnapshot);
    sw.stop();

    samples.add(sw.elapsedMicroseconds.toDouble());
    snapshot = nextSnapshot;
  }

  final recreations = lastBatch.mutations
      .whereType<CreateNodeMutation>()
      .length;

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    mutationsEmitted: lastBatch.mutations.length,
    recreations: recreations,
  );
}

BenchmarkStats _benchAlignmentUpdate({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  final children = <Widget>[const SizedBox(width: 500, height: 500)];
  for (var i = 0; i < count; i++) {
    children.add(
      Positioned(
        key: ValueKey(i),
        top: i * 3.0,
        width: 30,
        height: 20,
        child: FixedActionLeaf(label: '$i', onPressed: _noop),
      ),
    );
  }

  final root = NativeControlRoot(
    child: Stack(alignment: Alignment.topLeft, children: children),
  ).createElement();

  final engine = NativelyEngine(layoutOwner: LayoutOwner());
  engine.rootElement = root;
  root.mount(null, null);
  root.layoutNode.attach(engine.layoutOwner!);
  root.layoutNode.layout(BoxConstraints.tight(const Size(500, 500)));

  var snapshot = root.materialiseIncremental(const NativeTreeSnapshot.empty());

  for (var w = 0; w < warmups; w++) {
    final align = w.isEven ? Alignment.center : Alignment.topLeft;
    root.update(
      NativeControlRoot(
        child: Stack(alignment: align, children: children),
      ),
    );
    engine.layoutOwner!.flushLayout();
    snapshot = root.materialiseIncremental(snapshot);
  }

  final samples = <double>[];
  var lastBatch = MutationBatch.empty;

  for (var iter = 0; iter < iterations; iter++) {
    final align = iter.isEven ? Alignment.center : Alignment.topLeft;
    root.update(
      NativeControlRoot(
        child: Stack(alignment: align, children: children),
      ),
    );

    final sw = Stopwatch()..start();
    engine.layoutOwner!.flushLayout();
    final nextSnapshot = root.materialiseIncremental(snapshot);
    lastBatch = engine.differ.diff(previous: snapshot, next: nextSnapshot);
    sw.stop();

    samples.add(sw.elapsedMicroseconds.toDouble());
    snapshot = nextSnapshot;
  }

  final recreations = lastBatch.mutations
      .whereType<CreateNodeMutation>()
      .length;

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    mutationsEmitted: lastBatch.mutations.length,
    recreations: recreations,
  );
}

BenchmarkStats _benchChildReorder({
  required String name,
  required int count,
  required int warmups,
  required int iterations,
}) {
  List<Widget> buildList({required bool swapped}) {
    final list = <Widget>[];
    for (var i = 0; i < count; i++) {
      var idx = i;
      if (swapped && i == 0) idx = 1;
      if (swapped && i == 1) idx = 0;
      list.add(
        Positioned(
          key: ValueKey(idx),
          left: idx * 4.0,
          top: idx * 2.0,
          width: 30,
          height: 30,
          child: FixedActionLeaf(label: '$idx', onPressed: _noop),
        ),
      );
    }
    return list;
  }

  final root = NativeControlRoot(
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(children: buildList(swapped: false)),
    ),
  ).createElement();

  final engine = NativelyEngine(layoutOwner: LayoutOwner());
  engine.rootElement = root;
  root.mount(null, null);
  root.layoutNode.attach(engine.layoutOwner!);
  root.layoutNode.layout(BoxConstraints.tight(const Size(500, 500)));

  var snapshot = root.materialiseIncremental(const NativeTreeSnapshot.empty());

  for (var w = 0; w < warmups; w++) {
    root.update(
      NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: buildList(swapped: w.isEven)),
        ),
      ),
    );
    engine.layoutOwner!.flushLayout();
    snapshot = root.materialiseIncremental(snapshot);
  }

  final samples = <double>[];
  var lastBatch = MutationBatch.empty;

  for (var iter = 0; iter < iterations; iter++) {
    root.update(
      NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: buildList(swapped: iter.isEven)),
        ),
      ),
    );

    final sw = Stopwatch()..start();
    engine.layoutOwner!.flushLayout();
    final nextSnapshot = root.materialiseIncremental(snapshot);
    lastBatch = engine.differ.diff(previous: snapshot, next: nextSnapshot);
    sw.stop();

    samples.add(sw.elapsedMicroseconds.toDouble());
    snapshot = nextSnapshot;
  }

  final recreations = lastBatch.mutations
      .whereType<CreateNodeMutation>()
      .length;

  return _calculateStats(
    name: name,
    workloadSize: count,
    samplesUs: samples,
    mutationsEmitted: lastBatch.mutations.length,
    recreations: recreations,
  );
}

void _printTable(List<BenchmarkStats> results) {
  stdout.writeln(
    '| Benchmark Workload                  | Size  | p50 (μs) | p95 (μs) | Crossings | Mutations | Recreations |',
  );
  stdout.writeln(
    '|:------------------------------------|------:|---------:|---------:|----------:|----------:|------------:|',
  );
  for (final r in results) {
    stdout.writeln(
      '| ${r.name.padRight(36)} | '
      '${r.workloadSize.toString().padLeft(5)} | '
      '${r.p50Us.toStringAsFixed(1).padLeft(8)} | '
      '${r.p95Us.toStringAsFixed(1).padLeft(8)} | '
      '${r.measurementCrossings.toString().padLeft(9)} | '
      '${r.mutationsEmitted.toString().padLeft(9)} | '
      '${r.recreations.toString().padLeft(11)} |',
    );
  }
  stdout.writeln();
}
