import 'package:natively_engine/src/diff.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

void main() {
  const differ = NativeDiffer();

  group('Property diffing', () {
    test('unchanged state emits no mutations', () {
      const rootId = NativeNodeId(0);
      final tree = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            properties: const {'title': NativeValue.string('Hello')},
          ),
        },
      );

      final batch = differ.diff(previous: tree, next: tree);
      expect(batch.isEmpty, isTrue);
    });

    test('add property produces SET_PROPERTY and preserves node identity', () {
      const rootId = NativeNodeId(0);
      final prev = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
          ),
        },
      );
      final next = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            properties: const {'color': NativeValue.color(0xFF00FF00)},
          ),
        },
      );

      final batch = differ.diff(previous: prev, next: next);

      // Independent expected batch
      final expected = MutationBatch(const [
        SetPropertyMutation(
          id: rootId,
          name: 'color',
          value: NativeValue.color(0xFF00FF00),
        ),
      ]);

      expect(batch, equals(expected));
    });

    test('change property produces SET_PROPERTY without recreating node', () {
      const rootId = NativeNodeId(0);
      final prev = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            properties: const {'text': NativeValue.string('initial')},
          ),
        },
      );
      final next = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            properties: const {'text': NativeValue.string('updated')},
          ),
        },
      );

      final batch = differ.diff(previous: prev, next: next);

      final expected = MutationBatch(const [
        SetPropertyMutation(
          id: rootId,
          name: 'text',
          value: NativeValue.string('updated'),
        ),
      ]);

      expect(batch, equals(expected));
    });

    test('remove property produces SET_PROPERTY with NativeNullValue', () {
      const rootId = NativeNodeId(0);
      final prev = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            properties: const {'text': NativeValue.string('initial')},
          ),
        },
      );
      final next = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
          ),
        },
      );

      final batch = differ.diff(previous: prev, next: next);

      final expected = MutationBatch(const [
        SetPropertyMutation(
          id: rootId,
          name: 'text',
          value: NativeValue.nullValue(),
        ),
      ]);

      expect(batch, equals(expected));
    });

    test('multiple properties emit in alphabetical order', () {
      const rootId = NativeNodeId(0);
      final prev = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
          ),
        },
      );
      final next = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            properties: const {
              'zeta': NativeValue.bool(true),
              'alpha': NativeValue.string('a'),
              'beta': NativeValue.int(10),
            },
          ),
        },
      );

      final batch = differ.diff(previous: prev, next: next);

      final expected = MutationBatch(const [
        SetPropertyMutation(
          id: rootId,
          name: 'alpha',
          value: NativeValue.string('a'),
        ),
        SetPropertyMutation(
          id: rootId,
          name: 'beta',
          value: NativeValue.int(10),
        ),
        SetPropertyMutation(
          id: rootId,
          name: 'zeta',
          value: NativeValue.bool(true),
        ),
      ]);

      expect(batch, equals(expected));
    });
  });

  group('Frame diffing', () {
    test('geometry update produces SET_FRAME and preserves identity', () {
      const rootId = NativeNodeId(0);
      final prev = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            frame: const Rect.fromLTWH(0, 0, 100, 100),
          ),
        },
      );
      final next = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            frame: const Rect.fromLTWH(10, 20, 200, 300),
          ),
        },
      );

      final batch = differ.diff(previous: prev, next: next);

      final expected = MutationBatch(const [
        SetFrameMutation(id: rootId, frame: Rect.fromLTWH(10, 20, 200, 300)),
      ]);

      expect(batch, equals(expected));
    });
  });

  group('Event diffing', () {
    test(
      'register and unregister events produce minimal mutations preserving identity',
      () {
        const rootId = NativeNodeId(0);
        final prev = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('button'),
              eventTypes: const {'oldEvent'},
            ),
          },
        );
        final next = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('button'),
              eventTypes: const {'newEvent'},
            ),
          },
        );

        final batch = differ.diff(previous: prev, next: next);

        final expected = MutationBatch(const [
          UnregisterEventMutation(id: rootId, eventType: 'oldEvent'),
          RegisterEventMutation(id: rootId, eventType: 'newEvent'),
        ]);

        expect(batch, equals(expected));
      },
    );
  });

  group('Retained native identity invariants', () {
    test('changing viewType for a retained NativeNodeId throws at runtime', () {
      const rootId = NativeNodeId(0);
      final prev = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('label'),
          ),
        },
      );
      final next = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('button'),
          ),
        },
      );

      expect(
        () => differ.diff(previous: prev, next: next),
        throwsA(isA<StateError>()),
      );
    });
  });

  group('Structural diffing', () {
    test('empty to one node produces CREATE_NODE, SET_FRAME, SET_PROP', () {
      const nextId = NativeNodeId(0);
      const prev = NativeTreeSnapshot.empty();
      final next = NativeTreeSnapshot(
        rootId: nextId,
        nodes: {
          nextId: NativeNode(
            id: nextId,
            viewType: const NativeViewType('view'),
            frame: const Rect.fromLTWH(0, 0, 50, 50),
            properties: const {'visible': NativeValue.bool(true)},
          ),
        },
      );

      final batch = differ.diff(previous: prev, next: next);

      final expected = MutationBatch(const [
        CreateNodeMutation(id: nextId, viewType: NativeViewType('view')),
        SetFrameMutation(id: nextId, frame: Rect.fromLTWH(0, 0, 50, 50)),
        SetPropertyMutation(
          id: nextId,
          name: 'visible',
          value: NativeValue.bool(true),
        ),
      ]);

      expect(batch, equals(expected));
    });

    test('one node to empty produces DELETE_NODE', () {
      const rootId = NativeNodeId(0);
      final prev = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
          ),
        },
      );
      const next = NativeTreeSnapshot.empty();

      final batch = differ.diff(previous: prev, next: next);

      final expected = MutationBatch(const [DeleteNodeMutation(id: rootId)]);

      expect(batch, equals(expected));
    });

    test(
      'parent with child creation produces CREATE in topological order, then INSERT_CHILD',
      () {
        const rootId = NativeNodeId(0);
        const childId = NativeNodeId(1);
        const prev = NativeTreeSnapshot.empty();
        final next = NativeTreeSnapshot(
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

        final batch = differ.diff(previous: prev, next: next);

        final expected = MutationBatch(const [
          CreateNodeMutation(id: rootId, viewType: NativeViewType('view')),
          CreateNodeMutation(id: childId, viewType: NativeViewType('label')),
          InsertChildMutation(parentId: rootId, childId: childId, index: 0),
        ]);

        expect(batch, equals(expected));
      },
    );

    test(
      'child removal detaches, unregisters events, and deletes bottom-up',
      () {
        const rootId = NativeNodeId(0);
        const childId = NativeNodeId(1);

        final prev = NativeTreeSnapshot(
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

        final next = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('view'),
              children: const [],
            ),
          },
        );

        final batch = differ.diff(previous: prev, next: next);

        final expected = MutationBatch(const [
          UnregisterEventMutation(id: childId, eventType: 'tap'),
          RemoveChildMutation(parentId: rootId, childId: childId),
          DeleteNodeMutation(id: childId),
        ]);

        expect(batch, equals(expected));
      },
    );

    test('sibling reorder produces MOVE_CHILD without recreation', () {
      const rootId = NativeNodeId(0);
      const childA = NativeNodeId(1);
      const childB = NativeNodeId(2);

      final prev = NativeTreeSnapshot(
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
            parentId: rootId,
          ),
          childB: NativeNode(
            id: childB,
            viewType: const NativeViewType('label'),
            parentId: rootId,
          ),
        },
      );

      final next = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
            children: const [childB, childA],
          ),
          childA: NativeNode(
            id: childA,
            viewType: const NativeViewType('label'),
            parentId: rootId,
          ),
          childB: NativeNode(
            id: childB,
            viewType: const NativeViewType('label'),
            parentId: rootId,
          ),
        },
      );

      final batch = differ.diff(previous: prev, next: next);

      final expected = MutationBatch(const [
        MoveChildMutation(parentId: rootId, childId: childB, newIndex: 0),
      ]);

      expect(batch, equals(expected));
    });

    test(
      'retained child is detached from a deleted parent before reparenting',
      () {
        const rootId = NativeNodeId(0);
        const deletedParentId = NativeNodeId(1);
        const retainedChildId = NativeNodeId(2);

        final prev = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('view'),
              children: const [deletedParentId],
            ),
            deletedParentId: NativeNode(
              id: deletedParentId,
              viewType: const NativeViewType('view'),
              parentId: rootId,
              children: const [retainedChildId],
            ),
            retainedChildId: NativeNode(
              id: retainedChildId,
              viewType: const NativeViewType('label'),
              parentId: deletedParentId,
            ),
          },
        );

        final next = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('view'),
              children: const [retainedChildId],
            ),
            retainedChildId: NativeNode(
              id: retainedChildId,
              viewType: const NativeViewType('label'),
              parentId: rootId,
            ),
          },
        );

        final batch = differ.diff(previous: prev, next: next);

        final expected = MutationBatch(const [
          RemoveChildMutation(parentId: rootId, childId: deletedParentId),
          RemoveChildMutation(
            parentId: deletedParentId,
            childId: retainedChildId,
          ),
          DeleteNodeMutation(id: deletedParentId),
          InsertChildMutation(
            parentId: rootId,
            childId: retainedChildId,
            index: 0,
          ),
        ]);

        expect(batch, equals(expected));
      },
    );

    test(
      'nested subtree deletion produces reverse topological order deletions',
      () {
        const rootId = NativeNodeId(0);
        const childId = NativeNodeId(1);
        const grandChildId = NativeNodeId(2);

        final prev = NativeTreeSnapshot(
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
              children: const [grandChildId],
            ),
            grandChildId: NativeNode(
              id: grandChildId,
              viewType: const NativeViewType('view'),
              parentId: childId,
            ),
          },
        );

        const next = NativeTreeSnapshot.empty();

        final batch = differ.diff(previous: prev, next: next);

        // reverse topological order: grandChildId (depth 2) -> childId (depth 1) -> rootId (depth 0)
        final expected = MutationBatch(const [
          RemoveChildMutation(parentId: rootId, childId: childId),
          RemoveChildMutation(parentId: childId, childId: grandChildId),
          DeleteNodeMutation(id: grandChildId),
          DeleteNodeMutation(id: childId),
          DeleteNodeMutation(id: rootId),
        ]);

        expect(batch, equals(expected));
      },
    );
  });
}
