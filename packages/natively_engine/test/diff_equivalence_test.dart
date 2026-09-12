// Deterministic equivalence tests proving incremental diff == canonical full diff.
//
// Conforms to docs/PERFORMANCE_ARCHITECTURE.md, docs/MUTATION_ORDERING.md,
// and ARCHITECTURE.md.

import 'dart:math';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  const differ = NativeDiffer();

  group('NativeDiffer Full vs Incremental Equivalence', () {
    test('single property change produces identical canonical batch', () {
      const rootId = NativeNodeId(0);
      const childId = NativeNodeId(1);

      final prevChild = NativeNode(
        id: childId,
        viewType: const NativeViewType('label'),
        parentId: rootId,
        properties: {'text': const NativeValue.string('Hello')},
      );
      final prevRoot = NativeNode(
        id: rootId,
        viewType: const NativeViewType('view'),
        children: const [childId],
      );
      final previous = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {rootId: prevRoot, childId: prevChild},
      );

      final nextChild = prevChild.copyWith(
        properties: {'text': const NativeValue.string('World')},
      );
      final next = previous.update(upsertNodes: [nextChild]);

      final changeSet = NativeChangeSet(propertyChangedNodeIds: {childId});

      final fullBatch = differ.diff(previous: previous, next: next);
      final incrementalBatch = differ.diff(
        previous: previous,
        next: next,
        changeSet: changeSet,
      );

      expect(incrementalBatch, equals(fullBatch));
      expect(incrementalBatch.length, equals(1));
      expect(incrementalBatch.mutations.first, isA<SetPropertyMutation>());
      final propMut = incrementalBatch.mutations.first as SetPropertyMutation;
      expect(propMut.id, equals(childId));
      expect(propMut.name, equals('text'));
      expect(propMut.value, equals(const NativeValue.string('World')));
    });

    test(
      'property removal produces identical canonical SetPropertyMutation with NativeNullValue',
      () {
        const rootId = NativeNodeId(0);
        final prevRoot = NativeNode(
          id: rootId,
          viewType: const NativeViewType('view'),
          properties: {'color': const NativeValue.color(0xFF000000)},
        );
        final previous = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {rootId: prevRoot},
        );

        final nextRoot = prevRoot.copyWith(properties: {});
        final next = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {rootId: nextRoot},
        );

        final changeSet = NativeChangeSet(propertyChangedNodeIds: {rootId});

        final fullBatch = differ.diff(previous: previous, next: next);
        final incrementalBatch = differ.diff(
          previous: previous,
          next: next,
          changeSet: changeSet,
        );

        expect(incrementalBatch, equals(fullBatch));
        expect(incrementalBatch.length, equals(1));
        final propMut = incrementalBatch.mutations.first as SetPropertyMutation;
        expect(propMut.id, equals(rootId));
        expect(propMut.name, equals('color'));
        expect(propMut.value, equals(const NativeValue.nullValue()));
      },
    );

    test('frame change produces identical canonical SetFrameMutation', () {
      const rootId = NativeNodeId(0);
      const childId = NativeNodeId(1);

      final prevChild = NativeNode(
        id: childId,
        viewType: const NativeViewType('button'),
        parentId: rootId,
        frame: const Rect.fromLTWH(0, 0, 100, 50),
      );
      final prevRoot = NativeNode(
        id: rootId,
        viewType: const NativeViewType('view'),
        children: const [childId],
      );
      final previous = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {rootId: prevRoot, childId: prevChild},
      );

      final nextChild = prevChild.copyWith(
        frame: const Rect.fromLTWH(10, 20, 120, 60),
      );
      final next = previous.update(upsertNodes: [nextChild]);

      final changeSet = NativeChangeSet(frameChangedNodeIds: {childId});

      final fullBatch = differ.diff(previous: previous, next: next);
      final incrementalBatch = differ.diff(
        previous: previous,
        next: next,
        changeSet: changeSet,
      );

      expect(incrementalBatch, equals(fullBatch));
      expect(incrementalBatch.length, equals(1));
      expect(incrementalBatch.mutations.first, isA<SetFrameMutation>());
    });

    test(
      'event addition and removal produce identical canonical mutations',
      () {
        const rootId = NativeNodeId(0);
        final prevRoot = NativeNode(
          id: rootId,
          viewType: const NativeViewType('button'),
          eventTypes: {'tap'},
        );
        final previous = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {rootId: prevRoot},
        );

        final nextRoot = prevRoot.copyWith(eventTypes: {'doubleTap'});
        final next = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {rootId: nextRoot},
        );

        final changeSet = NativeChangeSet(eventChangedNodeIds: {rootId});

        final fullBatch = differ.diff(previous: previous, next: next);
        final incrementalBatch = differ.diff(
          previous: previous,
          next: next,
          changeSet: changeSet,
        );

        expect(incrementalBatch, equals(fullBatch));
        expect(incrementalBatch.length, equals(2));
        expect(incrementalBatch.mutations[0], isA<UnregisterEventMutation>());
        expect(incrementalBatch.mutations[1], isA<RegisterEventMutation>());
      },
    );

    test('sibling reorder produces identical canonical MoveChildMutation', () {
      const rootId = NativeNodeId(0);
      const child1 = NativeNodeId(1);
      const child2 = NativeNodeId(2);
      const child3 = NativeNodeId(3);

      final node1 = NativeNode(
        id: child1,
        viewType: const NativeViewType('view'),
        parentId: rootId,
      );
      final node2 = NativeNode(
        id: child2,
        viewType: const NativeViewType('view'),
        parentId: rootId,
      );
      final node3 = NativeNode(
        id: child3,
        viewType: const NativeViewType('view'),
        parentId: rootId,
      );

      final prevRoot = NativeNode(
        id: rootId,
        viewType: const NativeViewType('view'),
        children: const [child1, child2, child3],
      );
      final previous = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {rootId: prevRoot, child1: node1, child2: node2, child3: node3},
      );

      // Reorder children from [1, 2, 3] to [3, 1, 2]
      final nextRoot = prevRoot.copyWith(
        children: const [child3, child1, child2],
      );
      final next = previous.update(upsertNodes: [nextRoot]);

      final changeSet = NativeChangeSet(structureChangedParentIds: {rootId});

      final fullBatch = differ.diff(previous: previous, next: next);
      final incrementalBatch = differ.diff(
        previous: previous,
        next: next,
        changeSet: changeSet,
      );

      expect(incrementalBatch, equals(fullBatch));
      expect(
        incrementalBatch.mutations.every((m) => m is MoveChildMutation),
        isTrue,
      );
    });

    test('subtree insertion produces identical canonical batch', () {
      const rootId = NativeNodeId(0);
      const subRootId = NativeNodeId(1);
      const leafId = NativeNodeId(2);

      final prevRoot = NativeNode(
        id: rootId,
        viewType: const NativeViewType('view'),
        children: const [],
      );
      final previous = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {rootId: prevRoot},
      );

      final leaf = NativeNode(
        id: leafId,
        viewType: const NativeViewType('label'),
        parentId: subRootId,
        properties: {'text': const NativeValue.string('Leaf')},
      );
      final subRoot = NativeNode(
        id: subRootId,
        viewType: const NativeViewType('view'),
        parentId: rootId,
        children: const [leafId],
      );
      final nextRoot = prevRoot.copyWith(children: const [subRootId]);

      final next = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {rootId: nextRoot, subRootId: subRoot, leafId: leaf},
      );

      final changeSet = NativeChangeSet(
        addedNodeIds: {subRootId, leafId},
        structureChangedParentIds: {rootId, subRootId},
      );

      final fullBatch = differ.diff(previous: previous, next: next);
      final incrementalBatch = differ.diff(
        previous: previous,
        next: next,
        changeSet: changeSet,
      );

      expect(incrementalBatch, equals(fullBatch));
      expect(incrementalBatch.isNotEmpty, isTrue);
    });

    test(
      'subtree removal produces identical canonical batch (bottom-up deletion)',
      () {
        const rootId = NativeNodeId(0);
        const subRootId = NativeNodeId(1);
        const leafId = NativeNodeId(2);

        final leaf = NativeNode(
          id: leafId,
          viewType: const NativeViewType('label'),
          parentId: subRootId,
          eventTypes: {'tap'},
        );
        final subRoot = NativeNode(
          id: subRootId,
          viewType: const NativeViewType('view'),
          parentId: rootId,
          children: const [leafId],
        );
        final prevRoot = NativeNode(
          id: rootId,
          viewType: const NativeViewType('view'),
          children: const [subRootId],
        );

        final previous = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {rootId: prevRoot, subRootId: subRoot, leafId: leaf},
        );

        final nextRoot = prevRoot.copyWith(children: const []);
        final next = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {rootId: nextRoot},
        );

        final changeSet = NativeChangeSet(
          removedNodeIds: {subRootId, leafId},
          structureChangedParentIds: {rootId},
        );

        final fullBatch = differ.diff(previous: previous, next: next);
        final incrementalBatch = differ.diff(
          previous: previous,
          next: next,
          changeSet: changeSet,
        );

        expect(incrementalBatch, equals(fullBatch));
        // Verify unregister events -> remove child -> delete bottom up
        final types = incrementalBatch.mutations
            .map((m) => m.runtimeType)
            .toList();
        expect(
          types,
          equals([
            UnregisterEventMutation,
            RemoveChildMutation,
            RemoveChildMutation,
            DeleteNodeMutation,
            DeleteNodeMutation,
          ]),
        );
        final deletes = incrementalBatch.mutations
            .whereType<DeleteNodeMutation>()
            .toList();
        expect(
          deletes[0].id,
          equals(leafId),
          reason: 'Leaf must delete before ancestor',
        );
        expect(deletes[1].id, equals(subRootId));
      },
    );

    test(
      'reparenting child across retained parents produces identical canonical batch',
      () {
        const rootId = NativeNodeId(0);
        const parentA = NativeNodeId(1);
        const parentB = NativeNodeId(2);
        const child = NativeNodeId(3);

        final childNode1 = NativeNode(
          id: child,
          viewType: const NativeViewType('button'),
          parentId: parentA,
        );
        final nodeA1 = NativeNode(
          id: parentA,
          viewType: const NativeViewType('view'),
          parentId: rootId,
          children: const [child],
        );
        final nodeB1 = NativeNode(
          id: parentB,
          viewType: const NativeViewType('view'),
          parentId: rootId,
          children: const [],
        );
        final rootNode = NativeNode(
          id: rootId,
          viewType: const NativeViewType('view'),
          children: const [parentA, parentB],
        );

        final previous = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: rootNode,
            parentA: nodeA1,
            parentB: nodeB1,
            child: childNode1,
          },
        );

        // Move child from parentA to parentB
        final childNode2 = childNode1.copyWith(parentId: parentB);
        final nodeA2 = nodeA1.copyWith(children: const []);
        final nodeB2 = nodeB1.copyWith(children: const [child]);

        final next = previous.update(upsertNodes: [childNode2, nodeA2, nodeB2]);

        final changeSet = NativeChangeSet(
          structureChangedParentIds: {parentA, parentB},
        );

        final fullBatch = differ.diff(previous: previous, next: next);
        final incrementalBatch = differ.diff(
          previous: previous,
          next: next,
          changeSet: changeSet,
        );

        expect(incrementalBatch, equals(fullBatch));
        expect(
          incrementalBatch.mutations.map((m) => m.runtimeType).toList(),
          equals([RemoveChildMutation, InsertChildMutation]),
        );
      },
    );

    test(
      'randomized deterministic tree transformation fuzzing (seed: 2026)',
      () {
        // Deterministic pseudo-random generation with fixed seed
        final random = Random(2026);
        const rootId = NativeNodeId(0);

        // Construct an initial tree with 30 nodes
        var currentNodes = <NativeNodeId, NativeNode>{};
        currentNodes[rootId] = NativeNode(
          id: rootId,
          viewType: const NativeViewType('view'),
        );

        var nextId = 1;
        final allIds = <NativeNodeId>[rootId];

        for (var i = 0; i < 30; i++) {
          final id = NativeNodeId(nextId++);
          final parentId = allIds[random.nextInt(allIds.length)];
          final parent = currentNodes[parentId]!;
          final updatedParent = parent.copyWith(
            children: [...parent.children, id],
          );
          final newNode = NativeNode(
            id: id,
            viewType: const NativeViewType('view'),
            parentId: parentId,
            frame: Rect.fromLTWH(0, 0, (i * 10).toDouble(), 50),
            properties: {'index': NativeValue.int(i)},
          );
          currentNodes[parentId] = updatedParent;
          currentNodes[id] = newNode;
          allIds.add(id);
        }

        var currentSnapshot = NativeTreeSnapshot(
          rootId: rootId,
          nodes: currentNodes,
        );

        // Run 200 sequential transitions with various mutations
        for (var step = 0; step < 200; step++) {
          final builder = NativeChangeSetBuilder();
          final candidateId = allIds[1 + random.nextInt(allIds.length - 1)];
          final candidateNode = currentSnapshot[candidateId]!;

          final operation = random.nextInt(3);
          final NativeTreeSnapshot nextSnapshot;

          if (operation == 0) {
            // Property change
            final newPropVal = NativeValue.int(step * 100);
            final updatedNode = candidateNode.copyWith(
              properties: {
                ...candidateNode.properties,
                'prop_$step': newPropVal,
              },
            );
            builder.markPropertyChanged(candidateId);
            nextSnapshot = currentSnapshot.update(upsertNodes: [updatedNode]);
          } else if (operation == 1) {
            // Frame change
            final updatedNode = candidateNode.copyWith(
              frame: Rect.fromLTWH(step.toDouble(), 0, 100, 100),
            );
            builder.markFrameChanged(candidateId);
            nextSnapshot = currentSnapshot.update(upsertNodes: [updatedNode]);
          } else {
            // Event change
            final updatedNode = candidateNode.copyWith(
              eventTypes: step.isEven ? {'tap'} : {'tap', 'longPress'},
            );
            builder.markEventChanged(candidateId);
            nextSnapshot = currentSnapshot.update(upsertNodes: [updatedNode]);
          }

          final changeSet = builder.build();
          final fullBatch = differ.diff(
            previous: currentSnapshot,
            next: nextSnapshot,
          );
          final incrementalBatch = differ.diff(
            previous: currentSnapshot,
            next: nextSnapshot,
            changeSet: changeSet,
          );

          expect(
            incrementalBatch,
            equals(fullBatch),
            reason: 'Fuzzing step $step failed equivalence check (seed: 2026)',
          );

          currentSnapshot = nextSnapshot;
        }
      },
    );
  });
}
