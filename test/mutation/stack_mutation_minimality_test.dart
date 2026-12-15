// Stack mutation minimality tests for Natively widgets.
//
// Conforms to docs/PERFORMANCE_ARCHITECTURE.md, docs/NODE_MODEL.md, and Phase 8 specifications.

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import '../../packages/natively_widgets/test/support/fixed_action_leaf.dart';

void _noop() {}

void main() {
  group('Stack Mutation Minimality', () {
    test(
      'local positioned movement (left: 10 -> 20) emits 1 SetFrameMutation, 0 create/delete, preserves identity',
      () {
        final root = const NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                SizedBox(width: 200, height: 100, child: Text('Background')),
                Positioned(
                  left: 10,
                  top: 15,
                  child: SizedBox(
                    width: 50,
                    height: 30,
                    child: FixedActionLeaf(label: 'Moved', onPressed: _noop),
                  ),
                ),
              ],
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));

        final initialSnapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final bgId = initialSnapshot.nodes.values
            .firstWhere((n) => n.viewType.value == 'NativeParagraph')
            .id;
        final buttonId = initialSnapshot.nodes.values
            .firstWhere((n) => n.viewType.value == 'UIButton')
            .id;

        // Update Positioned child: left 10 -> 20 (top remains 15)
        root.update(
          const NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  SizedBox(width: 200, height: 100, child: Text('Background')),
                  Positioned(
                    left: 20,
                    top: 15,
                    child: SizedBox(
                      width: 50,
                      height: 30,
                      child: FixedActionLeaf(label: 'Moved', onPressed: _noop),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );

        engine.layoutOwner!.flushLayout();
        final updatedSnapshot = root.materialiseIncremental(initialSnapshot);

        expect(root.changeSet.isFullRebuild, isFalse);
        expect(root.changeSet.frameChangedNodeIds, {buttonId});
        expect(root.materializedNodeCount, 1);

        final batch = engine.differ.diff(
          previous: initialSnapshot,
          next: updatedSnapshot,
        );

        // Exactly one SetFrameMutation for the moved button
        expect(batch.mutations, [
          SetFrameMutation(
            id: buttonId,
            frame: const Rect.fromLTWH(20, 15, 50, 30),
          ),
        ]);

        // Zero create or delete mutations
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);

        // Identities strictly preserved
        expect(updatedSnapshot[bgId]?.id, equals(bgId));
        expect(updatedSnapshot[buttonId]?.id, equals(buttonId));
      },
    );

    test(
      'positioned size update (width: 100 -> 120) emits SetFrameMutation only for affected child',
      () {
        final root = const NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                SizedBox(width: 300, height: 200, child: Text('Base')),
                Positioned(
                  left: 10,
                  top: 10,
                  width: 100,
                  height: 40,
                  child: FixedActionLeaf(label: 'Resize', onPressed: _noop),
                ),
              ],
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 200)));

        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final buttonId = before.nodes.values
            .firstWhere((n) => n.viewType.value == 'UIButton')
            .id;
        final baseId = before.nodes.values
            .firstWhere((n) => n.viewType.value == 'NativeParagraph')
            .id;

        // Update width: 100 -> 120
        root.update(
          const NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  SizedBox(width: 300, height: 200, child: Text('Base')),
                  Positioned(
                    left: 10,
                    top: 10,
                    width: 120,
                    height: 40,
                    child: FixedActionLeaf(label: 'Resize', onPressed: _noop),
                  ),
                ],
              ),
            ),
          ),
        );

        engine.layoutOwner!.flushLayout();
        final after = root.materialiseIncremental(before);

        expect(root.changeSet.isFullRebuild, isFalse);
        expect(root.changeSet.frameChangedNodeIds, {buttonId});

        final batch = engine.differ.diff(previous: before, next: after);
        expect(batch.mutations, [
          SetFrameMutation(
            id: buttonId,
            frame: const Rect.fromLTWH(10, 10, 120, 40),
          ),
        ]);
        expect(after[baseId]?.frame, const Rect.fromLTWH(0, 0, 300, 200));
      },
    );

    test(
      'alignment update affects non-positioned and partially positioned children, preserving identities',
      () {
        final root = const NativeControlRoot(
          child: Stack(
            alignment: Alignment.topLeft,
            children: [
              SizedBox(width: 200, height: 100),
              SizedBox(width: 60, height: 20, child: Text('AlignMe')),
              Positioned(
                top:
                    10, // Partially positioned (horizontal unconstrained -> uses alignment)
                child: SizedBox(
                  width: 40,
                  height: 20,
                  child: FixedActionLeaf(label: 'Partial', onPressed: _noop),
                ),
              ),
              Positioned(
                left: 5,
                top: 5,
                width: 30,
                height: 30,
                child: FixedActionLeaf(label: 'FullyFixed', onPressed: _noop),
              ),
            ],
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));

        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final alignTextId = before.nodes.values
            .firstWhere(
              (n) => n.properties['text'] == const NativeStringValue('AlignMe'),
            )
            .id;
        final partialId = before.nodes.values
            .firstWhere(
              (n) =>
                  n.properties['title'] == const NativeStringValue('Partial'),
            )
            .id;
        final fullyFixedId = before.nodes.values
            .firstWhere(
              (n) =>
                  n.properties['title'] ==
                  const NativeStringValue('FullyFixed'),
            )
            .id;

        // Change Stack alignment from topLeft to center
        root.update(
          const NativeControlRoot(
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(width: 200, height: 100),
                SizedBox(width: 60, height: 20, child: Text('AlignMe')),
                Positioned(
                  top: 10,
                  child: SizedBox(
                    width: 40,
                    height: 20,
                    child: FixedActionLeaf(label: 'Partial', onPressed: _noop),
                  ),
                ),
                Positioned(
                  left: 5,
                  top: 5,
                  width: 30,
                  height: 30,
                  child: FixedActionLeaf(label: 'FullyFixed', onPressed: _noop),
                ),
              ],
            ),
          ),
        );

        engine.layoutOwner!.flushLayout();
        final after = root.materialiseIncremental(before);

        // Fully fixed child does not change frame
        expect(
          root.changeSet.frameChangedNodeIds,
          containsAll([alignTextId, partialId]),
        );
        expect(
          root.changeSet.frameChangedNodeIds,
          isNot(contains(fullyFixedId)),
        );

        final batch = engine.differ.diff(previous: before, next: after);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);

        // AlignMe is centered: x = (200 - 60)/2 = 70, y = (100 - 20)/2 = 40
        expect(after[alignTextId]?.frame, const Rect.fromLTWH(70, 40, 60, 20));
        // Partial child x is centered: (200 - 40)/2 = 80, y remains top: 10
        expect(after[partialId]?.frame, const Rect.fromLTWH(80, 10, 40, 20));
        // FullyFixed child frame is unchanged
        expect(after[fullyFixedId]?.frame, const Rect.fromLTWH(5, 5, 30, 30));
      },
    );

    test(
      'StackFit update relayouts affected children while preserving native identities',
      () {
        final root = const NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              fit: StackFit.loose,
              children: [
                SizedBox(width: 50, height: 50, child: Text('Content')),
              ],
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(150, 150)));

        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textId = before.nodes.values
            .firstWhere((n) => n.viewType.value == 'NativeParagraph')
            .id;
        expect(before[textId]?.frame, const Rect.fromLTWH(0, 0, 50, 50));

        // Switch to StackFit.expand
        root.update(
          const NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  SizedBox(width: 50, height: 50, child: Text('Content')),
                ],
              ),
            ),
          ),
        );

        engine.layoutOwner!.flushLayout();
        final after = root.materialiseIncremental(before);

        expect(root.changeSet.frameChangedNodeIds, {textId});
        expect(after[textId]?.id, equals(textId));
        // Expanded to 150x150
        expect(after[textId]?.frame, const Rect.fromLTWH(0, 0, 150, 150));

        final batch = engine.differ.diff(previous: before, next: after);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      },
    );

    test(
      'reordering overlapping children preserves node identities and updates native child order',
      () {
        const key1 = ValueKey('one');
        const key2 = ValueKey('two');

        final root = const NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                Positioned(
                  key: key1,
                  left: 10,
                  top: 10,
                  width: 80,
                  height: 80,
                  child: FixedActionLeaf(label: 'First', onPressed: _noop),
                ),
                Positioned(
                  key: key2,
                  left: 30,
                  top: 30,
                  width: 80,
                  height: 80,
                  child: FixedActionLeaf(label: 'Second', onPressed: _noop),
                ),
              ],
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 200)));

        final before = root.materialise(root);
        final rootId = before.rootId;
        final firstId = before.nodes.values
            .firstWhere(
              (n) => n.properties['title'] == const NativeStringValue('First'),
            )
            .id;
        final secondId = before.nodes.values
            .firstWhere(
              (n) => n.properties['title'] == const NativeStringValue('Second'),
            )
            .id;

        // Verify initial order: [First, Second]
        expect(before[rootId!]?.children, [firstId, secondId]);

        // Swap order in Stack: [Second, First]
        root.update(
          const NativeControlRoot(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  Positioned(
                    key: key2,
                    left: 30,
                    top: 30,
                    width: 80,
                    height: 80,
                    child: FixedActionLeaf(label: 'Second', onPressed: _noop),
                  ),
                  Positioned(
                    key: key1,
                    left: 10,
                    top: 10,
                    width: 80,
                    height: 80,
                    child: FixedActionLeaf(label: 'First', onPressed: _noop),
                  ),
                ],
              ),
            ),
          ),
        );

        engine.layoutOwner!.flushLayout();
        final after = root.materialise(root);

        // Child order updated
        expect(after[rootId]?.children, [secondId, firstId]);
        // Identities strictly preserved
        expect(after[firstId]?.id, equals(firstId));
        expect(after[secondId]?.id, equals(secondId));

        final batch = engine.differ.diff(previous: before, next: after);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      },
    );

    test(
      'render-only child property update (Text color) triggers 0 Stack relayout and 0 frame mutations',
      () {
        final fakeService = FakeIntrinsicMeasurementService()
          ..setHandler((req) => const MeasurementResult(size: Size(50, 20)));

        final root = NativeControlRoot(
          measurementService: fakeService,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [
                Text('Status', style: TextStyle(color: Color(0xFF000000))),
              ],
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));

        final before = root.materialise(root);
        final stackNode =
            (root.layoutNode as SizedBoxLayoutNode).child! as StackLayoutNode;
        final textId = before.nodes.values
            .firstWhere((n) => n.viewType.value == 'NativeParagraph')
            .id;

        // Update text color only (non-metric property)
        root.update(
          NativeControlRoot(
            measurementService: fakeService,
            child: const Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  Text('Status', style: TextStyle(color: Color(0xFFFF0000))),
                ],
              ),
            ),
          ),
        );

        // Stack must NOT need layout!
        expect(stackNode.needsLayout, isFalse);

        final after = root.materialiseIncremental(before);
        final batch = engine.differ.diff(previous: before, next: after);

        // Exactly one SetPropertyMutation, no frame mutations, no node recreation
        expect(batch.mutations, [
          SetPropertyMutation(
            id: textId,
            name: 'textColor',
            value: const NativeColorValue(0xFFFF0000),
          ),
        ]);
      },
    );

    test(
      'text metric update inside Stack triggers native measurement and relayouts Stack',
      () {
        final fakeMeasurement = FakeIntrinsicMeasurementService()
          ..setHandler(
            (req) => MeasurementResult(
              size: req.content == 'Short'
                  ? const Size(40, 18)
                  : const Size(160, 18),
            ),
          );

        final root = NativeControlRoot(
          measurementService: fakeMeasurement,
          child: const Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(
              children: [Positioned(left: 10, top: 10, child: Text('Short'))],
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));

        final before = root.materialise(root);
        final textNode = before.nodes.values.firstWhere(
          (n) => n.properties['text'] == const NativeStringValue('Short'),
        );
        expect(textNode.frame, const Rect.fromLTWH(10, 10, 40, 18));

        // Update text content (metric-affecting)
        root.update(
          NativeControlRoot(
            measurementService: fakeMeasurement,
            child: const Directionality(
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  Positioned(
                    left: 10,
                    top: 10,
                    child: Text('A substantially longer text content'),
                  ),
                ],
              ),
            ),
          ),
        );

        engine.layoutOwner!.flushLayout();
        final after = root.materialiseIncremental(before);

        final afterTextNode = after[textNode.id]!;
        expect(afterTextNode.frame, const Rect.fromLTWH(10, 10, 160, 18));

        final batch = engine.differ.diff(previous: before, next: after);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<SetFrameMutation>(), isNotEmpty);
      },
    );
  });
}
