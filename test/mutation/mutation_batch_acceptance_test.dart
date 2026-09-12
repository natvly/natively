// Phase 3 end-to-end in-memory acceptance fixture.
//
// Conforms to Phase 3 exit criteria:
// 1. Initial desired native tree -> initial creation batch -> fake host materialises it.
// 2. Compatible update -> stable NativeNodeId -> property/frame/event changes -> minimal mutation batch -> no control recreation.
// 3. Structural child reorder/removal -> deterministic move/remove/delete mutations -> fake host matches desired final tree.
//
// Proves ADR-0003 single mutation pipeline compliance entirely in memory.

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

import '../../packages/natively_engine/test/support/fake_native_host.dart';

void main() {
  group('Phase 3 Acceptance Scenario: End-to-End Native Model & Mutation Pipeline', () {
    test('proves creation, compatible update, and structural mutation lifecycle', () {
      final fakeHost = FakeNativeHost();
      final differ = const NativeDiffer();

      // Allocator for deterministic, isolated IDs
      final allocator = NativeNodeIdAllocator();
      final rootId = allocator.allocate(debugLabel: 'root_container');
      final headerId = allocator.allocate(debugLabel: 'header_label');
      final counterButtonId = allocator.allocate(debugLabel: 'counter_button');
      final footerId = allocator.allocate(debugLabel: 'footer_label');

      // =======================================================================
      // STEP 1: Initial tree creation
      // =======================================================================
      final initialSnapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('container'),
            frame: const Rect.fromLTWH(0, 0, 320, 480),
            properties: const {
              'backgroundColor': NativeValue.color(0xFFFFFFFF),
            },
            children: [headerId, counterButtonId, footerId],
          ),
          headerId: NativeNode(
            id: headerId,
            viewType: const NativeViewType('label'),
            frame: const Rect.fromLTWH(20, 20, 280, 40),
            properties: const {
              'text': NativeValue.string('Counter Application'),
            },
            parentId: rootId,
          ),
          counterButtonId: NativeNode(
            id: counterButtonId,
            viewType: const NativeViewType('button'),
            frame: const Rect.fromLTWH(20, 80, 280, 50),
            properties: const {'label': NativeValue.string('Count: 0')},
            eventTypes: const {'tap'},
            parentId: rootId,
          ),
          footerId: NativeNode(
            id: footerId,
            viewType: const NativeViewType('label'),
            frame: const Rect.fromLTWH(20, 420, 280, 30),
            properties: const {'text': NativeValue.string('Footer Notice')},
            parentId: rootId,
          ),
        },
      );

      // Diff from empty -> initial
      final batch1 = differ.diff(
        previous: const NativeTreeSnapshot.empty(),
        next: initialSnapshot,
      );

      // Verify batch1 created all nodes and inserted them in deterministic order
      expect(batch1.isNotEmpty, isTrue);
      fakeHost.apply(batch1);

      // Assert fake host exactly matches initial desired tree
      expect(fakeHost.toTreeSnapshot(), equals(initialSnapshot));
      expect(fakeHost.nodeCount, equals(4));
      expect(
        fakeHost[rootId]?.children,
        equals([headerId, counterButtonId, footerId]),
      );
      expect(fakeHost[counterButtonId]?.events, equals({'tap'}));

      // =======================================================================
      // STEP 2: Compatible update (property, frame, and event change)
      //
      // Invariants:
      // - Stable NativeNodeIds preserved
      // - NO node deletion or recreation
      // - Produces ONLY minimal SetProperty, SetFrame, RegisterEvent mutations
      // =======================================================================
      final updatedSnapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('container'),
            frame: const Rect.fromLTWH(
              0,
              0,
              320,
              500,
            ), // Height updated from 480 to 500
            properties: const {
              'backgroundColor': NativeValue.color(0xFFF0F0F0), // Color changed
            },
            children: [headerId, counterButtonId, footerId],
          ),
          headerId: NativeNode(
            id: headerId,
            viewType: const NativeViewType('label'),
            frame: const Rect.fromLTWH(20, 20, 280, 40),
            properties: const {
              'text': NativeValue.string('Counter Application'),
            },
            parentId: rootId,
          ),
          counterButtonId: NativeNode(
            id: counterButtonId,
            viewType: const NativeViewType('button'),
            frame: const Rect.fromLTWH(20, 80, 280, 50),
            properties: const {
              'label': NativeValue.string('Count: 1'), // Label changed
            },
            eventTypes: const {'tap', 'longPress'}, // Added longPress event
            parentId: rootId,
          ),
          footerId: NativeNode(
            id: footerId,
            viewType: const NativeViewType('label'),
            frame: const Rect.fromLTWH(
              20,
              440,
              280,
              30,
            ), // Y moved from 420 to 440
            properties: const {'text': NativeValue.string('Footer Notice')},
            parentId: rootId,
          ),
        },
      );

      final batch2 = differ.diff(
        previous: initialSnapshot,
        next: updatedSnapshot,
      );

      // Invariant: batch2 must NOT contain CreateNodeMutation or DeleteNodeMutation!
      expect(batch2.mutations.whereType<CreateNodeMutation>(), isEmpty);
      expect(batch2.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      expect(batch2.mutations.whereType<InsertChildMutation>(), isEmpty);
      expect(batch2.mutations.whereType<RemoveChildMutation>(), isEmpty);

      // Independent assertion of the exact minimal mutations
      final expectedBatch2 = MutationBatch([
        SetFrameMutation(
          id: rootId,
          frame: const Rect.fromLTWH(0, 0, 320, 500),
        ),
        SetFrameMutation(
          id: footerId,
          frame: const Rect.fromLTWH(20, 440, 280, 30),
        ),
        SetPropertyMutation(
          id: rootId,
          name: 'backgroundColor',
          value: const NativeValue.color(0xFFF0F0F0),
        ),
        SetPropertyMutation(
          id: counterButtonId,
          name: 'label',
          value: const NativeValue.string('Count: 1'),
        ),
        RegisterEventMutation(id: counterButtonId, eventType: 'longPress'),
      ]);

      expect(batch2, equals(expectedBatch2));

      // Apply batch2 to fake host
      fakeHost.apply(batch2);
      expect(fakeHost.toTreeSnapshot(), equals(updatedSnapshot));
      expect(
        fakeHost.nodeCount,
        equals(4),
      ); // Preserved exact control identities

      // =======================================================================
      // STEP 3: Structural mutation (child removal and reorder)
      //
      // Invariants:
      // - footerId is removed and deleted
      // - counterButtonId and headerId are reordered (counter before header)
      // - headerId and counterButtonId retain their stable identities
      // - fake host matches desired final tree
      // =======================================================================
      final structuralSnapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('container'),
            frame: const Rect.fromLTWH(0, 0, 320, 500),
            properties: const {
              'backgroundColor': NativeValue.color(0xFFF0F0F0),
            },
            children: [counterButtonId, headerId], // Reordered, footer removed
          ),
          counterButtonId: NativeNode(
            id: counterButtonId,
            viewType: const NativeViewType('button'),
            frame: const Rect.fromLTWH(20, 20, 280, 50),
            properties: const {'label': NativeValue.string('Count: 1')},
            eventTypes: const {'tap', 'longPress'},
            parentId: rootId,
          ),
          headerId: NativeNode(
            id: headerId,
            viewType: const NativeViewType('label'),
            frame: const Rect.fromLTWH(20, 80, 280, 40),
            properties: const {
              'text': NativeValue.string('Counter Application'),
            },
            parentId: rootId,
          ),
        },
      );

      final batch3 = differ.diff(
        previous: updatedSnapshot,
        next: structuralSnapshot,
      );

      // Independent expectation for batch3:
      // 1. Remove footer from root
      // 2. Delete footer
      // 3. Set frames for counterButton and header
      // 4. Move counterButton to index 0
      final expectedBatch3 = MutationBatch([
        RemoveChildMutation(parentId: rootId, childId: footerId),
        DeleteNodeMutation(id: footerId),
        SetFrameMutation(
          id: headerId,
          frame: const Rect.fromLTWH(20, 80, 280, 40),
        ),
        SetFrameMutation(
          id: counterButtonId,
          frame: const Rect.fromLTWH(20, 20, 280, 50),
        ),
        MoveChildMutation(
          parentId: rootId,
          childId: counterButtonId,
          newIndex: 0,
        ),
      ]);

      expect(batch3, equals(expectedBatch3));

      // Apply to host
      fakeHost.apply(batch3);

      // Final equivalence check
      expect(fakeHost.toTreeSnapshot(), equals(structuralSnapshot));
      expect(fakeHost.nodeCount, equals(3));
      expect(fakeHost.contains(footerId), isFalse);
      expect(fakeHost[rootId]?.children, equals([counterButtonId, headerId]));
    });
  });
}
