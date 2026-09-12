// NativeTreeSnapshot + NativeDiffer benchmark harness.
//
// Measures snapshot-update cost separately from diff cost so persistent-state
// work cannot be hidden outside the timed region.

import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_native_model/natively_native_model.dart';

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Native Snapshot / Differ Benchmark');
  stdout.writeln('========================================================\n');

  const differ = NativeDiffer();
  const sizes = [100, 1000, 5000, 10000];

  // JIT warm-up. Performance conclusions should still be taken from AOT runs.
  _runTreeBenchmarks(differ, 100, printResults: false);

  for (final size in sizes) {
    _runTreeBenchmarks(differ, size, printResults: true);
  }
}

void _runTreeBenchmarks(
  NativeDiffer differ,
  int size, {
  required bool printResults,
}) {
  final treeData = _createTree(size);
  final previous = treeData.snapshot;
  final rows = <_BenchmarkRow>[];

  // No-op incremental diff. No snapshot creation is required because the
  // canonical next state is the same immutable snapshot.
  {
    final metrics = EngineMetrics();
    final diffWatch = Stopwatch()..start();
    final batch = differ.diff(
      previous: previous,
      next: previous,
      changeSet: NativeChangeSet.empty,
      metrics: metrics,
    );
    diffWatch.stop();
    rows.add(
      _BenchmarkRow(
        scenario: 'No changes',
        snapshotUpdateUs: 0,
        diffUs: diffWatch.elapsedMicroseconds,
        inspectedNodes: metrics.nativeNodesInspectedByDiff,
        mutations: batch.length,
      ),
    );
  }

  // One property change. Snapshot update and diff are timed separately.
  const targetId = NativeNodeId(1);
  late NativeTreeSnapshot singlePropertyNext;
  {
    final changed = previous[targetId]!.copyWith(
      properties: {'title': const NativeValue.string('Modified Title')},
    );
    final updateWatch = Stopwatch()..start();
    singlePropertyNext = previous.update(upsertNodes: [changed]);
    updateWatch.stop();

    final metrics = EngineMetrics();
    final diffWatch = Stopwatch()..start();
    final batch = differ.diff(
      previous: previous,
      next: singlePropertyNext,
      changeSet: NativeChangeSet(propertyChangedNodeIds: {targetId}),
      metrics: metrics,
    );
    diffWatch.stop();
    rows.add(
      _BenchmarkRow(
        scenario: '1 property changed / incremental',
        snapshotUpdateUs: updateWatch.elapsedMicroseconds,
        diffUs: diffWatch.elapsedMicroseconds,
        inspectedNodes: metrics.nativeNodesInspectedByDiff,
        mutations: batch.length,
      ),
    );
  }

  // Full-diff oracle for the exact same transition.
  {
    final metrics = EngineMetrics();
    final diffWatch = Stopwatch()..start();
    final batch = differ.diff(
      previous: previous,
      next: singlePropertyNext,
      metrics: metrics,
    );
    diffWatch.stop();
    rows.add(
      _BenchmarkRow(
        scenario: '1 property changed / full oracle',
        snapshotUpdateUs: 0,
        diffUs: diffWatch.elapsedMicroseconds,
        inspectedNodes: metrics.nativeNodesInspectedByDiff,
        mutations: batch.length,
      ),
    );
  }

  // One frame change.
  {
    final changed = previous[targetId]!.copyWith(
      frame: const Rect.fromLTWH(50, 50, 200, 100),
    );
    final updateWatch = Stopwatch()..start();
    final next = previous.update(upsertNodes: [changed]);
    updateWatch.stop();

    final metrics = EngineMetrics();
    final diffWatch = Stopwatch()..start();
    final batch = differ.diff(
      previous: previous,
      next: next,
      changeSet: NativeChangeSet(frameChangedNodeIds: {targetId}),
      metrics: metrics,
    );
    diffWatch.stop();
    rows.add(
      _BenchmarkRow(
        scenario: '1 frame changed',
        snapshotUpdateUs: updateWatch.elapsedMicroseconds,
        diffUs: diffWatch.elapsedMicroseconds,
        inspectedNodes: metrics.nativeNodesInspectedByDiff,
        mutations: batch.length,
      ),
    );
  }

  _addPropertyPercentageScenario(
    rows: rows,
    differ: differ,
    previous: previous,
    percentage: 0.01,
  );
  _addPropertyPercentageScenario(
    rows: rows,
    differ: differ,
    previous: previous,
    percentage: 0.10,
  );

  // Reorder ten retained siblings while retaining the full large child list.
  // This specifically catches list-remove/list-insert O(C^2) regressions.
  if (size > 12) {
    final root = previous[treeData.rootId]!;
    final reorderCount = root.children.length < 10 ? root.children.length : 10;
    final prefix = root.children.take(reorderCount).toList().reversed.toList();
    final reorderedRoot = root.copyWith(
      children: [...prefix, ...root.children.skip(reorderCount)],
    );
    final updateWatch = Stopwatch()..start();
    final next = previous.update(upsertNodes: [reorderedRoot]);
    updateWatch.stop();

    final metrics = EngineMetrics();
    final diffWatch = Stopwatch()..start();
    final batch = differ.diff(
      previous: previous,
      next: next,
      changeSet: NativeChangeSet(
        structureChangedParentIds: {treeData.rootId},
      ),
      metrics: metrics,
    );
    diffWatch.stop();
    rows.add(
      _BenchmarkRow(
        scenario: 'Sibling reorder (10 retained)',
        snapshotUpdateUs: updateWatch.elapsedMicroseconds,
        diffUs: diffWatch.elapsedMicroseconds,
        inspectedNodes: metrics.nativeNodesInspectedByDiff,
        mutations: batch.length,
      ),
    );
  }

  // Insert one new child beneath the root.
  {
    final root = previous[treeData.rootId]!;
    final newId = NativeNodeId(size + 1000);
    final newChild = NativeNode(
      id: newId,
      viewType: const NativeViewType('label'),
      parentId: treeData.rootId,
      properties: const {'title': NativeValue.string('Inserted')},
    );
    final updatedRoot = root.copyWith(children: [...root.children, newId]);

    final updateWatch = Stopwatch()..start();
    final next = previous.update(upsertNodes: [updatedRoot, newChild]);
    updateWatch.stop();

    final metrics = EngineMetrics();
    final diffWatch = Stopwatch()..start();
    final batch = differ.diff(
      previous: previous,
      next: next,
      changeSet: NativeChangeSet(
        addedNodeIds: {newId},
        structureChangedParentIds: {treeData.rootId},
      ),
      metrics: metrics,
    );
    diffWatch.stop();
    rows.add(
      _BenchmarkRow(
        scenario: 'Subtree insertion (1 leaf)',
        snapshotUpdateUs: updateWatch.elapsedMicroseconds,
        diffUs: diffWatch.elapsedMicroseconds,
        inspectedNodes: metrics.nativeNodesInspectedByDiff,
        mutations: batch.length,
      ),
    );
  }

  // Remove one retained leaf from beneath the root.
  if (previous[treeData.rootId]!.children.isNotEmpty) {
    final root = previous[treeData.rootId]!;
    final removedId = root.children.last;
    final updatedRoot = root.copyWith(
      children: root.children.where((id) => id != removedId).toList(),
    );

    final updateWatch = Stopwatch()..start();
    final next = previous.update(
      upsertNodes: [updatedRoot],
      removeNodeIds: [removedId],
    );
    updateWatch.stop();

    final metrics = EngineMetrics();
    final diffWatch = Stopwatch()..start();
    final batch = differ.diff(
      previous: previous,
      next: next,
      changeSet: NativeChangeSet(
        removedNodeIds: {removedId},
        structureChangedParentIds: {treeData.rootId},
      ),
      metrics: metrics,
    );
    diffWatch.stop();
    rows.add(
      _BenchmarkRow(
        scenario: 'Subtree removal (1 leaf)',
        snapshotUpdateUs: updateWatch.elapsedMicroseconds,
        diffUs: diffWatch.elapsedMicroseconds,
        inspectedNodes: metrics.nativeNodesInspectedByDiff,
        mutations: batch.length,
      ),
    );
  }

  if (!printResults) return;

  stdout.writeln('--- Tree Size: $size nodes ---');
  stdout.writeln(
    '| Scenario | Snapshot Update (μs) | Diff (μs) | End-to-End (μs) | Inspected Nodes | Mutations |',
  );
  stdout.writeln(
    '|:---------|---------------------:|----------:|----------------:|----------------:|----------:|',
  );
  for (final row in rows) {
    stdout.writeln(
      '| ${row.scenario} | ${row.snapshotUpdateUs} | ${row.diffUs} | '
      '${row.snapshotUpdateUs + row.diffUs} | ${row.inspectedNodes} | '
      '${row.mutations} |',
    );
  }
  stdout.writeln();
}

void _addPropertyPercentageScenario({
  required List<_BenchmarkRow> rows,
  required NativeDiffer differ,
  required NativeTreeSnapshot previous,
  required double percentage,
}) {
  final candidateCount = previous.nodeCount - 1;
  if (candidateCount <= 0) return;
  final count = (candidateCount * percentage).round().clamp(1, candidateCount).toInt();
  final changedIds = <NativeNodeId>{};
  final changedNodes = <NativeNode>[];
  for (var i = 1; i <= count; i++) {
    final id = NativeNodeId(i);
    changedIds.add(id);
    changedNodes.add(
      previous[id]!.copyWith(
        properties: {'count': NativeValue.int(i * 10)},
      ),
    );
  }

  final updateWatch = Stopwatch()..start();
  final next = previous.update(upsertNodes: changedNodes);
  updateWatch.stop();

  final metrics = EngineMetrics();
  final diffWatch = Stopwatch()..start();
  final batch = differ.diff(
    previous: previous,
    next: next,
    changeSet: NativeChangeSet(propertyChangedNodeIds: changedIds),
    metrics: metrics,
  );
  diffWatch.stop();

  rows.add(
    _BenchmarkRow(
      scenario: '${(percentage * 100).round()}% properties changed ($count)',
      snapshotUpdateUs: updateWatch.elapsedMicroseconds,
      diffUs: diffWatch.elapsedMicroseconds,
      inspectedNodes: metrics.nativeNodesInspectedByDiff,
      mutations: batch.length,
    ),
  );
}

class _BenchmarkRow {
  const _BenchmarkRow({
    required this.scenario,
    required this.snapshotUpdateUs,
    required this.diffUs,
    required this.inspectedNodes,
    required this.mutations,
  });

  final String scenario;
  final int snapshotUpdateUs;
  final int diffUs;
  final int inspectedNodes;
  final int mutations;
}

class _TreeData {
  const _TreeData(this.rootId, this.snapshot);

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
      viewType: i.isEven
          ? const NativeViewType('label')
          : const NativeViewType('button'),
      parentId: rootId,
      frame: Rect.fromLTWH(0, (i * 20).toDouble(), 100, 20),
      properties: {
        'index': NativeValue.int(i),
        'title': NativeValue.string('Item $i'),
      },
    );
  }

  return _TreeData(rootId, NativeTreeSnapshot(rootId: rootId, nodes: nodes));
}
