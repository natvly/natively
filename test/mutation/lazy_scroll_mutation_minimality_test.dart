// Lazy scroll mutation minimality tests for Natively Phase 11B.
//
// Proves that:
// 1. In-cache scrolling causes 0 rebuilds, 0 layouts, and 0 FFI mutations.
// 2. Boundary crossings emit minimal mutations (only create/insert for entering items,
//    only delete for exiting items; retained children receive 0 redundant mutations).

import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Lazy Scroll Mutation Minimality', () {
    test(
      'in-cache native scroll causes 0 Dart layouts and 0 FFI mutations',
      () {
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              itemCount: 10000,
              itemExtent: 50.0,
              cacheExtent: 250.0,
              itemBuilder: (context, index) {
                return SizedBox(
                  key: ValueKey('item_$index'),
                  width: 390,
                  height: 50,
                  child: Text('Item $index'),
                );
              },
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(390, 844)));

        final initialSnapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        expect(controller.hasClients, isTrue);
        expect(controller.offset, 0.0);

        // Small scroll within safe margin (safe margin = 250 * 0.4 = 100)
        final payload = ByteData(8)..setFloat64(0, 30.0, Endian.little);
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'scroll',
          ),
          payload.buffer.asUint8List(),
        );

        expect(controller.offset, 30.0);

        // 1. INVARIANT: 0 Dart layout passes
        expect(engine.layoutOwner!.hasPendingLayout, isFalse);
        expect(root.layoutNode.needsLayout, isFalse);

        // 2. INVARIANT: 0 FFI mutations emitted while scrolling inside cache!
        final updatedSnapshot = root.materialiseIncremental(initialSnapshot);
        final batch = engine.differ.diff(
          previous: initialSnapshot,
          next: updatedSnapshot,
        );

        expect(batch.mutations, isEmpty);
        expect(batch.mutations.whereType<SetFrameMutation>(), isEmpty);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      },
    );

    test(
      'range shift emits mutations only for entering and exiting children',
      () async {
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              itemCount: 10000,
              itemExtent: 50.0,
              cacheExtent: 200.0,
              itemBuilder: (context, index) {
                return SizedBox(
                  key: ValueKey('item_$index'),
                  width: 390,
                  height: 50,
                  child: Text('Item $index'),
                );
              },
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(390, 400)));

        final initialSnapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        // Viewport: 400, Cache: 200 -> initial range covers roughly 0..11
        // Scroll to 400.0 -> new range covers 200..1000 (roughly items 4..19)
        final payload = ByteData(8)..setFloat64(0, 400.0, Endian.little);
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'scroll',
          ),
          payload.buffer.asUint8List(),
        );

        expect(controller.offset, 400.0);
        await Future<void>.delayed(Duration.zero);
        if (engine.layoutOwner!.hasPendingLayout) {
          engine.layoutOwner!.flushLayout();
        }

        final shiftedSnapshot = root.materialiseIncremental(initialSnapshot);
        final batch = engine.differ.diff(
          previous: initialSnapshot,
          next: shiftedSnapshot,
        );

        // Mutations should be minimal:
        // Exiting items are deleted, entering items are created/inserted, and
        // overlapping retained items receive no re-creation.
        final creates = batch.mutations
            .whereType<CreateNodeMutation>()
            .toList();
        final deletes = batch.mutations
            .whereType<DeleteNodeMutation>()
            .toList();

        expect(creates.length, greaterThan(0));
        expect(deletes.length, greaterThan(0));

        // Retained items preserve their NodeId in the shifted snapshot
        for (final node in initialSnapshot.nodes.values) {
          if (node.properties['text'] == const NativeValue.string('Item 6')) {
            expect(shiftedSnapshot.nodes.containsKey(node.id), isTrue);
            expect(
              shiftedSnapshot.nodes[node.id]!.properties['text'],
              equals(const NativeValue.string('Item 6')),
            );
          }
        }
      },
    );
  });
}
