// Deterministic performance invariant tests for Natively engine.
//
// Conforms to docs/PERFORMANCE_ARCHITECTURE.md and ARCHITECTURE.md.

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

class _CountingConsumer implements MutationConsumer {
  MutationBatch? lastBatch;
  int commitCount = 0;
  bool shouldThrow = false;

  @override
  void consume(MutationBatch batch) {
    if (shouldThrow) {
      throw StateError('Simulated native commit failure');
    }
    lastBatch = batch;
    commitCount++;
  }
}

class _TestElement extends Element {
  _TestElement({int depth = 0, required Widget widget}) : super(widget) {
    _testDepth = depth;
  }

  int _testDepth = 0;

  @override
  int get depth => _testDepth;

  int rebuildCount = 0;

  void simulateMount() {
    mount(null, null);
    performRebuild();
    rebuildCount = 0;
  }

  @override
  void performRebuild() {
    super.performRebuild();
    rebuildCount++;
  }
}

class _TestWidget extends Widget {
  const _TestWidget();

  @override
  Element createElement() => throw UnimplementedError();
}

class _FullOnlyMaterializer implements NativeTreeMaterializer {
  _FullOnlyMaterializer(this.snapshot);

  final NativeTreeSnapshot snapshot;
  int calls = 0;

  @override
  NativeTreeSnapshot materialise(Element rootElement) {
    calls++;
    return snapshot;
  }
}

void main() {
  const differ = NativeDiffer();

  group('Deterministic Performance Invariants', () {
    test(
      'local 1-property update in 1000-node tree inspects only affected node',
      () {
        const rootId = NativeNodeId(0);
        final nodes = <NativeNodeId, NativeNode>{};

        nodes[rootId] = NativeNode(
          id: rootId,
          viewType: const NativeViewType('view'),
          children: List.generate(999, (i) => NativeNodeId(i + 1)),
        );

        for (var i = 1; i <= 999; i++) {
          final id = NativeNodeId(i);
          nodes[id] = NativeNode(
            id: id,
            viewType: const NativeViewType('label'),
            parentId: rootId,
            properties: {'text': NativeValue.string('Label $i')},
          );
        }

        final previous = NativeTreeSnapshot(rootId: rootId, nodes: nodes);
        expect(previous.nodeCount, equals(1000));

        // Modify only node 500
        const targetId = NativeNodeId(500);
        final updatedNode = nodes[targetId]!.copyWith(
          properties: {'text': const NativeValue.string('Modified')},
        );
        final next = previous.update(upsertNodes: [updatedNode]);

        final changeSet = NativeChangeSet(propertyChangedNodeIds: {targetId});

        final metrics = EngineMetrics();
        final batch = differ.diff(
          previous: previous,
          next: next,
          changeSet: changeSet,
          metrics: metrics,
        );

        // Invariants:
        // 1. Exactly one mutation emitted
        expect(batch.length, equals(1));
        expect(batch.mutations.first, isA<SetPropertyMutation>());
        // 2. Exactly one node inspected by diff
        expect(metrics.nativeNodesInspectedByDiff, equals(1));
        // 3. Mutation count in metrics matches batch
        expect(metrics.mutationsProduced, equals(1));
      },
    );

    test(
      'local 1-frame update in 1000-node tree inspects only affected node and emits SetFrameMutation only',
      () {
        const rootId = NativeNodeId(0);
        final nodes = <NativeNodeId, NativeNode>{};

        nodes[rootId] = NativeNode(
          id: rootId,
          viewType: const NativeViewType('view'),
          children: List.generate(999, (i) => NativeNodeId(i + 1)),
        );

        for (var i = 1; i <= 999; i++) {
          final id = NativeNodeId(i);
          nodes[id] = NativeNode(
            id: id,
            viewType: const NativeViewType('button'),
            parentId: rootId,
            frame: Rect.fromLTWH(0, (i * 10).toDouble(), 100, 20),
          );
        }

        final previous = NativeTreeSnapshot(rootId: rootId, nodes: nodes);

        // Update frame of node 250
        const targetId = NativeNodeId(250);
        final updatedNode = nodes[targetId]!.copyWith(
          frame: const Rect.fromLTWH(0, 2500, 150, 30),
        );
        final next = previous.update(upsertNodes: [updatedNode]);

        final changeSet = NativeChangeSet(frameChangedNodeIds: {targetId});

        final metrics = EngineMetrics();
        final batch = differ.diff(
          previous: previous,
          next: next,
          changeSet: changeSet,
          metrics: metrics,
        );

        expect(batch.length, equals(1));
        expect(batch.mutations.first, isA<SetFrameMutation>());
        expect(metrics.nativeNodesInspectedByDiff, equals(1));
      },
    );

    test(
      'unchanged 1000-node tree produces zero mutations and inspects zero nodes',
      () {
        const rootId = NativeNodeId(0);
        final nodes = <NativeNodeId, NativeNode>{};

        nodes[rootId] = NativeNode(
          id: rootId,
          viewType: const NativeViewType('view'),
          children: List.generate(999, (i) => NativeNodeId(i + 1)),
        );

        for (var i = 1; i <= 999; i++) {
          final id = NativeNodeId(i);
          nodes[id] = NativeNode(
            id: id,
            viewType: const NativeViewType('label'),
            parentId: rootId,
          );
        }

        final previous = NativeTreeSnapshot(rootId: rootId, nodes: nodes);
        final next = previous; // Identical snapshot

        final metrics = EngineMetrics();
        final batch = differ.diff(
          previous: previous,
          next: next,
          changeSet: NativeChangeSet.empty,
          metrics: metrics,
        );

        expect(batch.isEmpty, isTrue);
        expect(metrics.nativeNodesInspectedByDiff, equals(0));
        expect(metrics.mutationsProduced, equals(0));
      },
    );

    test(
      'structural sharing preserves identical node instances across snapshots',
      () {
        const rootId = NativeNodeId(0);
        const child1 = NativeNodeId(1);
        const child2 = NativeNodeId(2);

        final node1 = NativeNode(
          id: child1,
          viewType: const NativeViewType('label'),
          parentId: rootId,
        );
        final node2 = NativeNode(
          id: child2,
          viewType: const NativeViewType('button'),
          parentId: rootId,
        );
        final rootNode = NativeNode(
          id: rootId,
          viewType: const NativeViewType('view'),
          children: const [child1, child2],
        );

        final snapshot1 = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {rootId: rootNode, child1: node1, child2: node2},
        );

        final updatedNode2 = node2.copyWith(
          properties: {'title': const NativeValue.string('Press')},
        );
        final snapshot2 = snapshot1.update(upsertNodes: [updatedNode2]);

        // node1 and rootNode are structurally shared by identity
        expect(identical(snapshot1[child1], snapshot2[child1]), isTrue);
        expect(identical(snapshot1[rootId], snapshot2[rootId]), isTrue);
        expect(identical(snapshot1[child2], snapshot2[child2]), isFalse);

        // Previous snapshot was not mutated
        expect(snapshot1[child2]!.properties.isEmpty, isTrue);
        expect(snapshot2[child2]!.properties.isNotEmpty, isTrue);
      },
    );

    test(
      'large sibling reorder is structurally correct without node recreation',
      () {
        const rootId = NativeNodeId(0);
        final childIds = List.generate(
          2000,
          (index) => NativeNodeId(index + 1),
        );
        final nodes = <NativeNodeId, NativeNode>{
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            children: childIds,
          ),
        };
        for (final id in childIds) {
          nodes[id] = NativeNode(
            id: id,
            viewType: const NativeViewType('view'),
            parentId: rootId,
          );
        }
        final previous = NativeTreeSnapshot(rootId: rootId, nodes: nodes);
        final root = previous[rootId]!;
        final desiredChildren = [
          ...root.children.take(10).toList().reversed,
          ...root.children.skip(10),
        ];
        final next = previous.update(
          upsertNodes: [root.copyWith(children: desiredChildren)],
        );

        final metrics = EngineMetrics();
        final batch = differ.diff(
          previous: previous,
          next: next,
          changeSet: NativeChangeSet(structureChangedParentIds: {rootId}),
          metrics: metrics,
        );

        expect(
          batch.mutations.every((mutation) => mutation is MoveChildMutation),
          isTrue,
        );
        expect(metrics.nativeNodesInspectedByDiff, equals(1));

        final applied = List<NativeNodeId>.from(root.children);
        for (final mutation in batch.mutations.whereType<MoveChildMutation>()) {
          final oldIndex = applied.indexOf(mutation.childId);
          expect(oldIndex, greaterThanOrEqualTo(0));
          applied.removeAt(oldIndex);
          applied.insert(mutation.newIndex, mutation.childId);
        }
        expect(applied, equals(desiredChildren));
        expect(next.nodeCount, equals(previous.nodeCount));
      },
    );

    test('committed snapshot remains immutable after failed commit', () {
      final consumer = _CountingConsumer()..shouldThrow = true;
      final engine = NativelyEngine(consumer: consumer);

      const rootId = NativeNodeId(0);
      final rootNode = NativeNode(
        id: rootId,
        viewType: const NativeViewType('view'),
      );
      final snapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {rootId: rootNode},
      );

      final element = _TestElement(widget: const _TestWidget())
        ..simulateMount();
      engine.rootElement = element;
      engine.materializer = DelegateNativeTreeMaterializer((_) => snapshot);

      expect(() => engine.flush(), throwsA(isA<StateError>()));
      expect(engine.hasPendingFailedCommit, isTrue);
      expect(engine.committedSnapshot.isEmpty, isTrue);

      // Now fix consumer and retry flush
      consumer.shouldThrow = false;
      final batch = engine.flush();
      expect(batch.isNotEmpty, isTrue);
      expect(engine.hasPendingFailedCommit, isFalse);
      expect(engine.committedSnapshot, equals(snapshot));
    });

    test(
      'ProductionDirtyQueue flushes 5000 elements deterministically without timing assertions',
      () {
        final queue = ProductionDirtyQueue();

        for (var i = 0; i < 5000; i++) {
          final depth = (i % 50) + 1;
          final element =
              _TestElement(depth: depth, widget: const _TestWidget())
                ..assignScheduler(queue)
                ..simulateMount();
          element.markNeedsBuild();
        }

        expect(queue.scheduledCount, equals(5000));
        final rebuilt = queue.flush(maxRebuilds: 6000);
        expect(rebuilt, equals(5000));
        expect(queue.scheduledCount, equals(0));
      },
    );

    test('full-only Phase 3 materializer remains a correct fallback', () {
      const rootId = NativeNodeId(0);
      final snapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
          ),
        },
      );
      final materializer = _FullOnlyMaterializer(snapshot);
      final consumer = _CountingConsumer();
      final engine = NativelyEngine(
        materializer: materializer,
        consumer: consumer,
      );
      engine.rootElement = _TestElement(widget: const _TestWidget())
        ..simulateMount();

      final batch = engine.flush();
      expect(batch.isNotEmpty, isTrue);
      expect(materializer.calls, equals(1));
      expect(consumer.commitCount, equals(1));
      expect(engine.committedSnapshot, equals(snapshot));
    });

    test(
      'incremental materializer reports truthful materialised-node metrics',
      () {
        const rootId = NativeNodeId(0);
        final snapshot = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('view'),
            ),
          },
        );
        final engine = NativelyEngine(consumer: _CountingConsumer());
        engine.rootElement = _TestElement(widget: const _TestWidget())
          ..simulateMount();
        engine.materializer = DelegateNativeTreeMaterializer(
          (_) => snapshot,
          materialiseIncrementalCallback: (_, _) => NativeMaterializationResult(
            snapshot: snapshot,
            changeSet: NativeChangeSet(addedNodeIds: {rootId}),
            materializedNodeCount: 1,
          ),
        );

        final metrics = EngineMetrics();
        final batch = engine.flush(metrics: metrics);
        expect(batch.isNotEmpty, isTrue);
        expect(metrics.nativeNodesMaterialised, equals(1));
        expect(metrics.nativeNodesInspectedByDiff, equals(1));
        expect(metrics.mutationsProduced, equals(batch.length));
      },
    );

    test('native-clean hint cannot skip initial root materialisation', () {
      var materialiseCalls = 0;
      const rootId = NativeNodeId(0);
      final snapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
          ),
        },
      );
      final consumer = _CountingConsumer();
      final engine = NativelyEngine(consumer: consumer);
      engine.rootElement = _TestElement(widget: const _TestWidget())
        ..simulateMount();
      engine.materializer = DelegateNativeTreeMaterializer((_) {
        materialiseCalls++;
        return snapshot;
      }, hasPendingNativeChanges: () => false);

      final batch = engine.flush();
      expect(materialiseCalls, equals(1));
      expect(batch.isNotEmpty, isTrue);
      expect(consumer.commitCount, equals(1));
    });

    test(
      'framework work prevents a stale native-clean hint from skipping sync',
      () {
        var materialiseCalls = 0;
        const rootId = NativeNodeId(0);
        final snapshot = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('view'),
            ),
          },
        );
        final consumer = _CountingConsumer();
        final engine = NativelyEngine(consumer: consumer);
        final element = _TestElement(widget: const _TestWidget())
          ..assignScheduler(engine.dirtyQueue)
          ..simulateMount();
        engine.rootElement = element;
        engine.materializer = DelegateNativeTreeMaterializer((_) {
          materialiseCalls++;
          return snapshot;
        }, hasPendingNativeChanges: () => false);

        // The element is dirty, so the engine must not trust the pre-existing
        // native-clean hint for this pass.
        element.markNeedsBuild();
        final batch = engine.flush();
        expect(element.rebuildCount, equals(1));
        expect(materialiseCalls, equals(1));
        expect(batch.isNotEmpty, isTrue);
      },
    );

    test('clean invalidation domains skip materialisation and diff', () {
      final consumer = _CountingConsumer();
      var materialiseCalls = 0;
      var hasPendingNativeChanges = true;

      const rootId = NativeNodeId(0);
      final snapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
          ),
        },
      );

      final engine = NativelyEngine(consumer: consumer);
      final element = _TestElement(widget: const _TestWidget())
        ..simulateMount();
      engine.rootElement = element;
      engine.materializer = DelegateNativeTreeMaterializer((_) {
        materialiseCalls++;
        return snapshot;
      }, hasPendingNativeChanges: () => hasPendingNativeChanges);

      final first = engine.flush();
      expect(first.isNotEmpty, isTrue);
      expect(materialiseCalls, equals(1));
      expect(consumer.commitCount, equals(1));

      hasPendingNativeChanges = false;
      final metrics = EngineMetrics();
      final second = engine.flush(metrics: metrics);

      expect(second, equals(MutationBatch.empty));
      expect(materialiseCalls, equals(1));
      expect(consumer.commitCount, equals(1));
      expect(metrics.elementsRebuilt, equals(0));
      expect(metrics.layoutNodesLaidOut, equals(0));
      expect(metrics.nativeNodesMaterialised, equals(0));
      expect(metrics.nativeNodesInspectedByDiff, equals(0));
      expect(metrics.mutationsProduced, equals(0));
    });
  });
}
