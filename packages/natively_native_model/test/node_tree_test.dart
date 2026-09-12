import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  group('NativeViewType', () {
    test('equality and comparability', () {
      const t1 = NativeViewType('label');
      const t2 = NativeViewType('label');
      const t3 = NativeViewType('button');

      expect(t1, equals(t2));
      expect(t1.hashCode, equals(t2.hashCode));
      expect(t1, isNot(equals(t3)));

      final list = [t1, t3]..sort();
      expect(list, equals([t3, t1]));
    });

    test('asserts non-empty', () {
      expect(() => NativeViewType(''), throwsA(isA<AssertionError>()));
    });
  });

  group('NativeNode', () {
    test('value equality across all fields', () {
      final nodeA = NativeNode(
        id: const NativeNodeId(1),
        viewType: const NativeViewType('container'),
        frame: const Rect.fromLTWH(0, 0, 100, 200),
        properties: const {'color': NativeValue.int(0xFF112233)},
        eventTypes: const {'tap'},
        children: const [NativeNodeId(2), NativeNodeId(3)],
        parentId: null,
      );

      final nodeB = NativeNode(
        id: const NativeNodeId(1),
        viewType: const NativeViewType('container'),
        frame: const Rect.fromLTWH(0, 0, 100, 200),
        properties: const {'color': NativeValue.int(0xFF112233)},
        eventTypes: const {'tap'},
        children: const [NativeNodeId(2), NativeNodeId(3)],
        parentId: null,
      );

      expect(nodeA, equals(nodeB));
      expect(nodeA.hashCode, equals(nodeB.hashCode));

      final nodeDiffFrame = nodeA.copyWith(
        frame: const Rect.fromLTWH(0, 0, 50, 50),
      );
      expect(nodeA, isNot(equals(nodeDiffFrame)));

      final nodeDiffProps = nodeA.copyWith(
        properties: const {'other': NativeValue.bool(true)},
      );
      expect(nodeA, isNot(equals(nodeDiffProps)));

      final nodeDiffChildren = nodeA.copyWith(
        children: const [NativeNodeId(3), NativeNodeId(2)],
      );
      expect(nodeA, isNot(equals(nodeDiffChildren)));
    });

    test('rejects NativeNullValue in desired node properties', () {
      expect(
        () => NativeNode(
          id: const NativeNodeId(1),
          viewType: const NativeViewType('view'),
          properties: const {'text': NativeValue.nullValue()},
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('copyWith structurally shares unchanged immutable collections', () {
      final node = NativeNode(
        id: const NativeNodeId(1),
        viewType: const NativeViewType('view'),
        properties: {'title': const NativeValue.string('Original')},
        eventTypes: {'tap'},
        children: const [NativeNodeId(2), NativeNodeId(3)],
      );

      final updated = node.copyWith(frame: const Rect.fromLTWH(1, 2, 30, 40));

      expect(identical(updated.properties, node.properties), isTrue);
      expect(identical(updated.eventTypes, node.eventTypes), isTrue);
      expect(identical(updated.children, node.children), isTrue);
    });

    test('collections are unmodifiable', () {
      final node = NativeNode(
        id: const NativeNodeId(1),
        viewType: const NativeViewType('view'),
        children: [const NativeNodeId(2)],
        eventTypes: {'click'},
        properties: {'key': const NativeValue.string('val')},
      );

      expect(
        () => (node.children as dynamic).add(const NativeNodeId(3)),
        throwsA(isA<UnsupportedError>()),
      );
      expect(
        () => (node.eventTypes as dynamic).add('other'),
        throwsA(isA<UnsupportedError>()),
      );
      expect(
        () =>
            (node.properties as dynamic)['new'] = const NativeValue.bool(true),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });

  group('NativeTreeSnapshot', () {
    test('empty snapshot', () {
      const empty = NativeTreeSnapshot.empty();
      expect(empty.isEmpty, isTrue);
      expect(empty.isNotEmpty, isFalse);
      expect(empty.rootId, isNull);
      expect(empty.nodes, isEmpty);
      expect(empty.nodeCount, equals(0));
    });

    test('valid hierarchy passes invariant validation', () {
      const rootId = NativeNodeId(0);
      const child1Id = NativeNodeId(1);
      const child2Id = NativeNodeId(2);

      final rootNode = NativeNode(
        id: rootId,
        viewType: const NativeViewType('view'),
        children: const [child1Id, child2Id],
      );

      final child1 = NativeNode(
        id: child1Id,
        viewType: const NativeViewType('label'),
        parentId: rootId,
      );

      final child2 = NativeNode(
        id: child2Id,
        viewType: const NativeViewType('button'),
        parentId: rootId,
      );

      final snapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {rootId: rootNode, child1Id: child1, child2Id: child2},
      );

      expect(snapshot.isNotEmpty, isTrue);
      expect(snapshot.nodeCount, equals(3));
      expect(snapshot[rootId], equals(rootNode));
      expect(snapshot[child1Id], equals(child1));
      expect(snapshot.contains(child2Id), isTrue);
      expect(snapshot.rootNode, equals(rootNode));
    });

    test('rejects a nodes map key that differs from node.id', () {
      const keyId = NativeNodeId(1);
      const nodeId = NativeNodeId(2);

      expect(
        () => NativeTreeSnapshot(
          rootId: keyId,
          nodes: {
            keyId: NativeNode(
              id: nodeId,
              viewType: const NativeViewType('view'),
            ),
          },
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('validates root present in nodes map', () {
      expect(
        () => NativeTreeSnapshot(
          rootId: const NativeNodeId(99),
          nodes: {
            const NativeNodeId(1): NativeNode(
              id: const NativeNodeId(1),
              viewType: const NativeViewType('view'),
            ),
          },
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('validates non-root has matching parentId and parent has child', () {
      const rootId = NativeNodeId(0);
      const childId = NativeNodeId(1);

      // Child references parentId 0, but parent has empty children list
      expect(
        () => NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('view'),
              children: const [],
            ),
            childId: NativeNode(
              id: childId,
              viewType: const NativeViewType('label'),
              parentId: rootId,
            ),
          },
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('validates cycle detection', () {
      const rootId = NativeNodeId(0);
      const childId = NativeNodeId(1);

      // Cycle where root has child, and child has root as child
      expect(
        () => NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('view'),
              children: const [childId],
            ),
            childId: NativeNode(
              id: childId,
              viewType: const NativeViewType('view'),
              parentId: rootId,
              children: const [rootId],
            ),
          },
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('snapshot value equality and hashCode', () {
      const rootId = NativeNodeId(0);
      final node = NativeNode(
        id: rootId,
        viewType: const NativeViewType('view'),
      );

      final s1 = NativeTreeSnapshot(rootId: rootId, nodes: {rootId: node});
      final s2 = NativeTreeSnapshot(rootId: rootId, nodes: {rootId: node});
      expect(s1, equals(s2));
      expect(s1.hashCode, equals(s2.hashCode));
    });

    test('update() preserves unchanged nodes via structural sharing', () {
      const rootId = NativeNodeId(0);
      const child1Id = NativeNodeId(1);
      const child2Id = NativeNodeId(2);

      final child1 = NativeNode(
        id: child1Id,
        viewType: const NativeViewType('label'),
        parentId: rootId,
      );
      final child2 = NativeNode(
        id: child2Id,
        viewType: const NativeViewType('button'),
        parentId: rootId,
      );
      final root = NativeNode(
        id: rootId,
        viewType: const NativeViewType('view'),
        children: const [child1Id, child2Id],
      );

      final snapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {rootId: root, child1Id: child1, child2Id: child2},
      );

      // Update child2 frame
      final updatedChild2 = child2.copyWith(
        frame: const Rect.fromLTWH(0, 0, 50, 20),
      );
      final nextSnapshot = snapshot.update(upsertNodes: [updatedChild2]);

      expect(nextSnapshot.nodeCount, equals(3));
      expect(identical(nextSnapshot[rootId], root), isTrue);
      expect(identical(nextSnapshot[child1Id], child1), isTrue);
      expect(identical(nextSnapshot[child2Id], updatedChild2), isTrue);
      expect(
        nextSnapshot[child2Id]!.frame,
        equals(const Rect.fromLTWH(0, 0, 50, 20)),
      );
      // Previous snapshot remains completely unaffected
      expect(snapshot[child2Id]!.frame, equals(Rect.zero));
    });

    test('snapshot nodes map remains immutable after structural update', () {
      const rootId = NativeNodeId(0);
      final root = NativeNode(
        id: rootId,
        viewType: const NativeViewType('view'),
      );
      final snapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {rootId: root},
      );
      final next = snapshot.update(
        upsertNodes: [root.copyWith(frame: const Rect.fromLTWH(0, 0, 10, 10))],
      );

      expect(() => next.nodes[rootId] = root, throwsA(isA<UnsupportedError>()));
      expect(snapshot[rootId]!.frame, equals(Rect.zero));
      expect(next[rootId]!.frame, equals(const Rect.fromLTWH(0, 0, 10, 10)));
    });

    test('NativeChangeSet equal sets have order-independent hash codes', () {
      const first = NativeNodeId(1);
      const second = NativeNodeId(2);
      const third = NativeNodeId(3);

      final a = NativeChangeSet(
        propertyChangedNodeIds: {first, second, third},
        structureChangedParentIds: {third, first},
      );
      final b = NativeChangeSet(
        propertyChangedNodeIds: {third, second, first},
        structureChangedParentIds: {first, third},
      );

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
    });

    test('NativeChangeSet tracks precise changes and equality', () {
      final changeSet1 = NativeChangeSet(
        addedNodeIds: {const NativeNodeId(1)},
        frameChangedNodeIds: {const NativeNodeId(2)},
      );
      final changeSet2 = NativeChangeSet(
        addedNodeIds: {const NativeNodeId(1)},
        frameChangedNodeIds: {const NativeNodeId(2)},
      );

      expect(changeSet1, equals(changeSet2));
      expect(changeSet1.hashCode, equals(changeSet2.hashCode));
      expect(changeSet1.isNotEmpty, isTrue);
      expect(NativeChangeSet.empty.isEmpty, isTrue);
      expect(NativeChangeSet.full.isFullRebuild, isTrue);

      final builder = NativeChangeSetBuilder()
        ..markNodeAdded(const NativeNodeId(1))
        ..markFrameChanged(const NativeNodeId(2));
      expect(builder.build(), equals(changeSet1));
    });
  });
}
