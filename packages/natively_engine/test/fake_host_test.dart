import 'package:natively_engine/src/diff.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

import 'support/fake_native_host.dart';

void main() {
  const differ = NativeDiffer();

  group('FakeNativeHost state equivalence', () {
    test('initial creation diff applied to fake host matches desired tree', () {
      final host = FakeNativeHost();
      const prev = NativeTreeSnapshot.empty();

      const rootId = NativeNodeId(0);
      const child1Id = NativeNodeId(1);
      const child2Id = NativeNodeId(2);

      final next = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('container'),
            frame: const Rect.fromLTWH(0, 0, 300, 400),
            properties: const {'bg': NativeValue.color(0xFFEEEEEE)},
            children: const [child1Id, child2Id],
          ),
          child1Id: NativeNode(
            id: child1Id,
            viewType: const NativeViewType('label'),
            frame: const Rect.fromLTWH(10, 10, 100, 30),
            properties: const {'text': NativeValue.string('Hello')},
            parentId: rootId,
          ),
          child2Id: NativeNode(
            id: child2Id,
            viewType: const NativeViewType('button'),
            frame: const Rect.fromLTWH(10, 50, 80, 40),
            eventTypes: const {'tap'},
            parentId: rootId,
          ),
        },
      );

      final batch = differ.diff(previous: prev, next: next);
      host.apply(batch);

      expect(host.toTreeSnapshot(), equals(next));
    });

    test('update transition applied to fake host matches next desired tree', () {
      final host = FakeNativeHost();
      const prev = NativeTreeSnapshot.empty();

      const rootId = NativeNodeId(0);
      const childA = NativeNodeId(1);
      const childB = NativeNodeId(2);
      const childC = NativeNodeId(3);

      final initial = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            children: const [childA, childB],
          ),
          childA: NativeNode(
            id: childA,
            viewType: const NativeViewType('label'),
            properties: const {'text': NativeValue.string('Item A')},
            parentId: rootId,
          ),
          childB: NativeNode(
            id: childB,
            viewType: const NativeViewType('label'),
            properties: const {'text': NativeValue.string('Item B')},
            parentId: rootId,
          ),
        },
      );

      // Initial apply
      final batch1 = differ.diff(previous: prev, next: initial);
      host.apply(batch1);
      expect(host.toTreeSnapshot(), equals(initial));

      // Transition: reorder (B before A), remove text prop on B, add childC, change frame
      final updated = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            frame: const Rect.fromLTWH(0, 0, 500, 500),
            children: const [childB, childC, childA],
          ),
          childB: NativeNode(
            id: childB,
            viewType: const NativeViewType('label'),
            parentId: rootId,
          ),
          childC: NativeNode(
            id: childC,
            viewType: const NativeViewType('button'),
            eventTypes: const {'press'},
            parentId: rootId,
          ),
          childA: NativeNode(
            id: childA,
            viewType: const NativeViewType('label'),
            properties: const {'text': NativeValue.string('Item A updated')},
            parentId: rootId,
          ),
        },
      );

      final batch2 = differ.diff(previous: initial, next: updated);
      host.apply(batch2);

      expect(host.toTreeSnapshot(), equals(updated));
    });

    test('retained child can be reparented out of a deleted parent', () {
      final host = FakeNativeHost();
      const rootId = NativeNodeId(0);
      const parentId = NativeNodeId(1);
      const childId = NativeNodeId(2);

      final initial = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            children: const [parentId],
          ),
          parentId: NativeNode(
            id: parentId,
            viewType: const NativeViewType('view'),
            parentId: rootId,
            children: const [childId],
          ),
          childId: NativeNode(
            id: childId,
            viewType: const NativeViewType('label'),
            parentId: parentId,
          ),
        },
      );

      final updated = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            children: const [childId],
          ),
          childId: NativeNode(
            id: childId,
            viewType: const NativeViewType('label'),
            parentId: rootId,
          ),
        },
      );

      host.apply(
        differ.diff(previous: const NativeTreeSnapshot.empty(), next: initial),
      );
      host.apply(differ.diff(previous: initial, next: updated));

      expect(host.toTreeSnapshot(), equals(updated));
      expect(host.contains(parentId), isFalse);
      expect(host.contains(childId), isTrue);
    });

    test('deletion transition applied to fake host matches empty tree', () {
      final host = FakeNativeHost();

      const rootId = NativeNodeId(0);
      const childId = NativeNodeId(1);
      final initial = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            children: const [childId],
          ),
          childId: NativeNode(
            id: childId,
            viewType: const NativeViewType('button'),
            parentId: rootId,
            eventTypes: const {'tap'},
          ),
        },
      );

      host.apply(
        differ.diff(previous: const NativeTreeSnapshot.empty(), next: initial),
      );
      expect(host.nodeCount, equals(2));

      host.apply(
        differ.diff(previous: initial, next: const NativeTreeSnapshot.empty()),
      );
      expect(host.nodeCount, equals(0));
      expect(host.toTreeSnapshot(), equals(const NativeTreeSnapshot.empty()));
    });
  });

  group('FakeNativeHost error handling and invariant enforcement', () {
    test('duplicate node creation fails loudly', () {
      final host = FakeNativeHost();
      final batch = MutationBatch(const [
        CreateNodeMutation(
          id: NativeNodeId(1),
          viewType: NativeViewType('view'),
        ),
        CreateNodeMutation(
          id: NativeNodeId(1),
          viewType: NativeViewType('view'),
        ),
      ]);

      expect(() => host.apply(batch), throwsA(isA<StateError>()));
    });

    test('operating on unknown node fails loudly', () {
      final host = FakeNativeHost();
      final batch = MutationBatch(const [
        SetFrameMutation(id: NativeNodeId(99), frame: Rect.zero),
      ]);

      expect(() => host.apply(batch), throwsA(isA<StateError>()));
    });

    test('deleting node with active children fails loudly', () {
      final host = FakeNativeHost();
      final batch = MutationBatch([
        const CreateNodeMutation(
          id: NativeNodeId(1),
          viewType: NativeViewType('view'),
        ),
        const CreateNodeMutation(
          id: NativeNodeId(2),
          viewType: NativeViewType('view'),
        ),
        const InsertChildMutation(
          parentId: NativeNodeId(1),
          childId: NativeNodeId(2),
          index: 0,
        ),
        const DeleteNodeMutation(id: NativeNodeId(1)),
      ]);

      expect(() => host.apply(batch), throwsA(isA<StateError>()));
    });

    test('duplicate event registration fails loudly', () {
      final host = FakeNativeHost();
      final batch = MutationBatch(const [
        CreateNodeMutation(
          id: NativeNodeId(1),
          viewType: NativeViewType('button'),
        ),
        RegisterEventMutation(id: NativeNodeId(1), eventType: 'tap'),
        RegisterEventMutation(id: NativeNodeId(1), eventType: 'tap'),
      ]);

      expect(() => host.apply(batch), throwsA(isA<StateError>()));
    });

    test('unregistering non-registered event fails loudly', () {
      final host = FakeNativeHost();
      final batch = MutationBatch(const [
        CreateNodeMutation(
          id: NativeNodeId(1),
          viewType: NativeViewType('button'),
        ),
        UnregisterEventMutation(id: NativeNodeId(1), eventType: 'tap'),
      ]);

      expect(() => host.apply(batch), throwsA(isA<StateError>()));
    });

    test('failed batch application is atomic and leaves host unchanged', () {
      final host = FakeNativeHost();
      final initialBatch = MutationBatch(const [
        CreateNodeMutation(
          id: NativeNodeId(1),
          viewType: NativeViewType('view'),
        ),
        SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'title',
          value: NativeValue.string('before'),
        ),
      ]);
      host.apply(initialBatch);
      final before = host.toTreeSnapshot();

      final failingBatch = MutationBatch(const [
        SetPropertyMutation(
          id: NativeNodeId(1),
          name: 'title',
          value: NativeValue.string('after'),
        ),
        SetFrameMutation(id: NativeNodeId(99), frame: Rect.zero),
      ]);

      expect(() => host.apply(failingBatch), throwsA(isA<StateError>()));
      expect(host.toTreeSnapshot(), equals(before));
    });
  });
}
