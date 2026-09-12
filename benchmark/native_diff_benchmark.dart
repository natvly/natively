// NativeDiffer benchmark harness.
//
// Benchmarks full vs incremental diffing across tree sizes and mutation scenarios.

import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_native_model/natively_native_model.dart';

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  NativeDiffer Performance Benchmark');
  stdout.writeln('========================================================\n');

  const differ = NativeDiffer();
  final sizes = [100, 1000, 5000, 10000];

  for (final size in sizes) {
    stdout.writeln('--- Tree Size: $size nodes ---');
    final treeData = _createTree(size);
    final previous = treeData.snapshot;

    // 1. No changes
    final noChangesMetrics = EngineMetrics();
    final noChangesWatch = Stopwatch()..start();
    final noChangesBatch = differ.diff(
      previous: previous,
      next: previous,
      changeSet: NativeChangeSet.empty,
      metrics: noChangesMetrics,
    );
    noChangesWatch.stop();

    // 2. Single property change (Incremental)
    const targetId = NativeNodeId(1);
    final modifiedNode = previous[targetId]!.copyWith(
      properties: {'title': const NativeValue.string('Modified Title')},
    );
    final singlePropNext = previous.update(upsertNodes: [modifiedNode]);
    final singlePropChangeSet = NativeChangeSet(propertyChangedNodeIds: {targetId});

    final singlePropIncrMetrics = EngineMetrics();
    final singlePropIncrWatch = Stopwatch()..start();
    final singlePropIncrBatch = differ.diff(
      previous: previous,
      next: singlePropNext,
      changeSet: singlePropChangeSet,
      metrics: singlePropIncrMetrics,
    );
    singlePropIncrWatch.stop();

    // 3. Single property change (Full Diff Fallback)
    final singlePropFullMetrics = EngineMetrics();
    final singlePropFullWatch = Stopwatch()..start();
    final singlePropFullBatch = differ.diff(
      previous: previous,
      next: singlePropNext,
      metrics: singlePropFullMetrics,
    );
    singlePropFullWatch.stop();

    // 4. Single frame change (Incremental)
    final modifiedFrameNode = previous[targetId]!.copyWith(
      frame: const Rect.fromLTWH(50, 50, 200, 100),
    );
    final singleFrameNext = previous.update(upsertNodes: [modifiedFrameNode]);
    final singleFrameChangeSet = NativeChangeSet(frameChangedNodeIds: {targetId});

    final singleFrameIncrMetrics = EngineMetrics();
    final singleFrameIncrWatch = Stopwatch()..start();
    final singleFrameIncrBatch = differ.diff(
      previous: previous,
      next: singleFrameNext,
      changeSet: singleFrameChangeSet,
      metrics: singleFrameIncrMetrics,
    );
    singleFrameIncrWatch.stop();

    // 5. 1% nodes changed
    final onePercentCount = (size * 0.01).round().clamp(1, size);
    final changedNodes = <NativeNode>[];
    final changedIds = <NativeNodeId>{};
    for (var i = 1; i <= onePercentCount; i++) {
      final id = NativeNodeId(i);
      changedIds.add(id);
      changedNodes.add(previous[id]!.copyWith(
        properties: {'count': NativeValue.int(i * 10)},
      ));
    }
    final onePercentNext = previous.update(upsertNodes: changedNodes);
    final onePercentChangeSet = NativeChangeSet(propertyChangedNodeIds: changedIds);

    final onePercentMetrics = EngineMetrics();
    final onePercentWatch = Stopwatch()..start();
    final onePercentBatch = differ.diff(
      previous: previous,
      next: onePercentNext,
      changeSet: onePercentChangeSet,
      metrics: onePercentMetrics,
    );
    onePercentWatch.stop();

    // 6. Sibling reorder (first 5 children)
    final root = previous[treeData.rootId]!;
    final reversedChildren = root.children.take(10).toList().reversed.toList();
    final newChildren = [...reversedChildren, ...root.children.skip(10)];
    final reorderedRoot = root.copyWith(children: newChildren);
    final reorderNext = previous.update(upsertNodes: [reorderedRoot]);
    final reorderChangeSet = NativeChangeSet(structureChangedParentIds: {treeData.rootId});

    final reorderMetrics = EngineMetrics();
    final reorderWatch = Stopwatch()..start();
    final reorderBatch = differ.diff(
      previous: previous,
      next: reorderNext,
      changeSet: reorderChangeSet,
      metrics: reorderMetrics,
    );
    reorderWatch.stop();

    stdout.writeln('| Scenario | Diff Path | Elapsed (μs) | Inspected Nodes | Mutations |');
    stdout.writeln('|:---------|:----------|-------------:|----------------:|----------:|');
    stdout.writeln('| No changes | Incremental | ${noChangesWatch.elapsedMicroseconds.toString().padLeft(12)} | ${noChangesMetrics.nativeNodesInspectedByDiff.toString().padLeft(15)} | ${noChangesBatch.length.toString().padLeft(9)} |');
    stdout.writeln('| 1 property changed | Incremental | ${singlePropIncrWatch.elapsedMicroseconds.toString().padLeft(12)} | ${singlePropIncrMetrics.nativeNodesInspectedByDiff.toString().padLeft(15)} | ${singlePropIncrBatch.length.toString().padLeft(9)} |');
    stdout.writeln('| 1 property changed | Full Diff   | ${singlePropFullWatch.elapsedMicroseconds.toString().padLeft(12)} | ${singlePropFullMetrics.nativeNodesInspectedByDiff.toString().padLeft(15)} | ${singlePropFullBatch.length.toString().padLeft(9)} |');
    stdout.writeln('| 1 frame changed | Incremental | ${singleFrameIncrWatch.elapsedMicroseconds.toString().padLeft(12)} | ${singleFrameIncrMetrics.nativeNodesInspectedByDiff.toString().padLeft(15)} | ${singleFrameIncrBatch.length.toString().padLeft(9)} |');
    stdout.writeln('| 1% nodes changed ($onePercentCount) | Incremental | ${onePercentWatch.elapsedMicroseconds.toString().padLeft(12)} | ${onePercentMetrics.nativeNodesInspectedByDiff.toString().padLeft(15)} | ${onePercentBatch.length.toString().padLeft(9)} |');
    stdout.writeln('| Sibling reorder | Incremental | ${reorderWatch.elapsedMicroseconds.toString().padLeft(12)} | ${reorderMetrics.nativeNodesInspectedByDiff.toString().padLeft(15)} | ${reorderBatch.length.toString().padLeft(9)} |');
    stdout.writeln();
  }
}

class _TreeData {
  _TreeData(this.rootId, this.snapshot);
  final NativeNodeId rootId;
  final NativeTreeSnapshot snapshot;
}

_TreeData _createTree(int size) {
  const rootId = NativeNodeId(0);
  final nodes = <NativeNodeId, NativeNode>{};

  final childIds = List.generate(size - 1, (i) => NativeNodeId(i + 1));
  nodes[rootId] = NativeNode(
    id: rootId,
    viewType: const NativeViewType('view'),
    children: childIds,
  );

  for (var i = 1; i < size; i++) {
    final id = NativeNodeId(i);
    nodes[id] = NativeNode(
      id: id,
      viewType: i.isEven ? const NativeViewType('label') : const NativeViewType('button'),
      parentId: rootId,
      frame: Rect.fromLTWH(0, (i * 20).toDouble(), 100, 20),
      properties: {'index': NativeValue.int(i), 'title': NativeValue.string('Item $i')},
    );
  }

  return _TreeData(rootId, NativeTreeSnapshot(rootId: rootId, nodes: nodes));
}
