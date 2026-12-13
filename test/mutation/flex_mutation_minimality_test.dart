// Flex mutation minimality tests for Natively widgets.
//
// Conforms to docs/PERFORMANCE_ARCHITECTURE.md and docs/NODE_MODEL.md.

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import '../../packages/natively_widgets/test/support/fixed_action_leaf.dart';

void _noop() {}

void main() {
  group('Flex Mutation Minimality', () {
    test(
      'changing MainAxisAlignment emits SetFrameMutation only; 0 create/delete',
      () {
        final root = const NativeControlRoot(
          child: Row(
            textDirection: TextDirection.ltr,
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              SizedBox(width: 40, height: 30, child: Text('A')),
              SizedBox(
                width: 60,
                height: 30,
                child: FixedActionLeaf(label: 'B', onPressed: _noop),
              ),
            ],
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

        final initialSnapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textId = initialSnapshot.nodes.values
            .firstWhere((n) => n.viewType.value == 'NativeParagraph')
            .id;
        final buttonId = initialSnapshot.nodes.values
            .firstWhere((n) => n.viewType.value == 'UIButton')
            .id;

        // Update alignment from start to center
        root.update(
          const NativeControlRoot(
            child: Row(
              textDirection: TextDirection.ltr,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(width: 40, height: 30, child: Text('A')),
                SizedBox(
                  width: 60,
                  height: 30,
                  child: FixedActionLeaf(label: 'B', onPressed: _noop),
                ),
              ],
            ),
          ),
        );

        engine.layoutOwner!.flushLayout();
        final updatedSnapshot = root.materialiseIncremental(initialSnapshot);

        expect(root.changeSet.isFullRebuild, isFalse);
        expect(root.changeSet.frameChangedNodeIds, {textId, buttonId});
        expect(root.materializedNodeCount, 2);

        final batch = engine.differ.diff(
          previous: initialSnapshot,
          next: updatedSnapshot,
        );

        // Remaining space is 200 - 100 = 100. Center offset = 50.
        expect(batch.mutations, [
          SetFrameMutation(
            id: textId,
            frame: const Rect.fromLTWH(50, 10, 40, 30),
          ),
          SetFrameMutation(
            id: buttonId,
            frame: const Rect.fromLTWH(90, 10, 60, 30),
          ),
        ]);

        // No node creation or deletion!
        expect(batch.mutations.any((m) => m is CreateNodeMutation), isFalse);
        expect(batch.mutations.any((m) => m is DeleteNodeMutation), isFalse);
      },
    );

    test(
      'updating flex factor emits SetFrameMutation and retains NativeNodeId',
      () {
        final root = const NativeControlRoot(
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              Expanded(
                flex: 1,
                child: SizedBox(height: 40, child: Text('Left')),
              ),
              Expanded(
                flex: 1,
                child: SizedBox(height: 40, child: Text('Right')),
              ),
            ],
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final leftId = before.nodes.values
            .firstWhere(
              (n) => n.properties['text'] == const NativeStringValue('Left'),
            )
            .id;
        final rightId = before.nodes.values
            .firstWhere(
              (n) => n.properties['text'] == const NativeStringValue('Right'),
            )
            .id;

        // Update flex to 1:3 ratio
        root.update(
          const NativeControlRoot(
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                Expanded(
                  flex: 1,
                  child: SizedBox(height: 40, child: Text('Left')),
                ),
                Expanded(
                  flex: 3,
                  child: SizedBox(height: 40, child: Text('Right')),
                ),
              ],
            ),
          ),
        );

        engine.layoutOwner!.flushLayout();
        final after = root.materialiseIncremental(before);

        expect(root.changeSet.isFullRebuild, isFalse);
        expect(root.changeSet.frameChangedNodeIds, {leftId, rightId});
        expect(root.materializedNodeCount, 2);

        final batch = engine.differ.diff(previous: before, next: after);

        expect(batch.mutations, [
          SetFrameMutation(
            id: leftId,
            frame: const Rect.fromLTWH(0, 5, 50, 40),
          ),
          SetFrameMutation(
            id: rightId,
            frame: const Rect.fromLTWH(50, 5, 150, 40),
          ),
        ]);

        // Control identities are strictly retained
        expect(
          after.nodes.values
              .firstWhere(
                (n) => n.properties['text'] == const NativeStringValue('Left'),
              )
              .id,
          leftId,
        );
        expect(
          after.nodes.values
              .firstWhere(
                (n) => n.properties['text'] == const NativeStringValue('Right'),
              )
              .id,
          rightId,
        );
      },
    );

    test(
      'child geometry invalidation expands to Flex relayout boundary siblings',
      () {
        final root = const NativeControlRoot(
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              SizedBox(width: 40, height: 30, child: Text('A')),
              SizedBox(
                width: 60,
                height: 30,
                child: FixedActionLeaf(label: 'B', onPressed: _noop),
              ),
            ],
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textId = before.nodes.values
            .firstWhere((n) => n.viewType.value == 'NativeParagraph')
            .id;
        final buttonId = before.nodes.values
            .firstWhere((n) => n.viewType.value == 'UIButton')
            .id;

        root.update(
          const NativeControlRoot(
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                SizedBox(width: 80, height: 30, child: Text('A')),
                SizedBox(
                  width: 60,
                  height: 30,
                  child: FixedActionLeaf(label: 'B', onPressed: _noop),
                ),
              ],
            ),
          ),
        );

        engine.layoutOwner!.flushLayout();
        final after = root.materialiseIncremental(before);

        expect(root.changeSet.isFullRebuild, isFalse);
        expect(root.changeSet.frameChangedNodeIds, {textId, buttonId});
        expect(root.materializedNodeCount, 2);

        final batch = engine.differ.diff(previous: before, next: after);
        expect(batch.mutations, [
          SetFrameMutation(
            id: textId,
            frame: const Rect.fromLTWH(0, 10, 80, 30),
          ),
          SetFrameMutation(
            id: buttonId,
            frame: const Rect.fromLTWH(80, 10, 60, 30),
          ),
        ]);
      },
    );
  });
}
