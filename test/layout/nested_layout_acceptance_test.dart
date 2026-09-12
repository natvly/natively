// Nested layout acceptance test for Natively Phase 2.
//
// Conforms to Phase 2 specifications and docs/LAYOUT.md.
// Proves the governing layout model:
//   Constraints go down.
//   Sizes go up.
//   Parents set positions.

import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Nested Layout Acceptance Test (Phase 2)', () {
    test('pure LayoutNode tree evaluates exact conceptual geometry', () {
      // Setup the pure LayoutNode hierarchy:
      // outer (SizedBox 200x100) -> padding (10) -> center -> inner (SizedBox 50x20)
      final outerNode = SizedBoxLayoutNode(width: 200, height: 100);
      final paddingNode = PaddingLayoutNode(padding: const EdgeInsets.all(10));
      final centerNode = CenterLayoutNode();
      final innerNode = SizedBoxLayoutNode(width: 50, height: 20);

      outerNode.child = paddingNode;
      paddingNode.child = centerNode;
      centerNode.child = innerNode;

      final owner = LayoutOwner();
      outerNode.attach(owner);

      // Perform layout with tight 200x100 outer constraints
      outerNode.layout(BoxConstraints.tight(const Size(200, 100)));

      // 1. Outer SizedBox
      expect(outerNode.size, const Size(200, 100));

      // 2. Padding content area: incoming 200x100, insets 10 all around
      // Deflated constraints to child: minWidth 180, maxWidth 180, minHeight 80, maxHeight 80
      expect(paddingNode.size, const Size(200, 100));
      final paddingParentData = paddingNode.parentData! as BoxParentData;
      expect(paddingParentData.offset, Offset.zero);

      // 3. Center receives tight 180x80 from Padding
      expect(centerNode.size, const Size(180, 80));
      final centerParentData = centerNode.parentData! as BoxParentData;
      // Padding positions child at padding.topLeft = (10, 10)
      expect(centerParentData.offset, const Offset(10, 10));

      // 4. Inner SizedBox requested 50x20, permitted by Center's loosened constraints (0..180 x 0..80)
      expect(innerNode.size, const Size(50, 20));
      final innerParentData = innerNode.parentData! as BoxParentData;
      // Center diff = (180 - 50, 80 - 20) = (130, 60)
      // Alignment.center offset = (130 / 2, 60 / 2) = (65, 30)
      expect(innerParentData.offset, const Offset(65, 30));

      // 5. Total accumulated position relative to outer:
      // x = outer->padding (0) + padding->center (10) + center->inner (65) = 75.0
      // y = outer->padding (0) + padding->center (10) + center->inner (30) = 40.0
      final accumulatedOffset =
          paddingParentData.offset +
          centerParentData.offset +
          innerParentData.offset;
      expect(accumulatedOffset, const Offset(75, 40));
    });

    test('Widget and Element tree evaluates exact conceptual geometry', () {
      const rootWidget = SizedBox(
        width: 200,
        height: 100,
        child: Padding(
          padding: EdgeInsets.all(10),
          child: Center(child: SizedBox(width: 50, height: 20)),
        ),
      );

      final rootElement = rootWidget.createElement();
      rootElement.mount(null, null);

      final outerNode = rootElement.layoutNode as SizedBoxLayoutNode;
      final paddingNode = outerNode.child! as PaddingLayoutNode;
      final centerNode = paddingNode.child! as CenterLayoutNode;
      final innerNode = centerNode.child! as SizedBoxLayoutNode;

      final owner = LayoutOwner();
      outerNode.attach(owner);
      outerNode.layout(BoxConstraints.tight(const Size(200, 100)));

      expect(outerNode.size, const Size(200, 100));
      expect(paddingNode.size, const Size(200, 100));
      expect(centerNode.size, const Size(180, 80));
      expect(innerNode.size, const Size(50, 20));

      final centerOffset = (centerNode.parentData! as BoxParentData).offset;
      final innerOffset = (innerNode.parentData! as BoxParentData).offset;

      expect(centerOffset, const Offset(10, 10));
      expect(innerOffset, const Offset(65, 30));

      final totalOffset = centerOffset + innerOffset;
      expect(totalOffset, const Offset(75, 40));

      // Teardown
      rootElement.deactivate();
      rootElement.unmount();
    });

    test(
      'Nested tree layout invalidation propagates and recomputes correctly',
      () {
        final outerNode = SizedBoxLayoutNode(width: 200, height: 100);
        final paddingNode = PaddingLayoutNode(
          padding: const EdgeInsets.all(10),
        );
        final centerNode = CenterLayoutNode();
        final innerNode = SizedBoxLayoutNode(width: 50, height: 20);

        outerNode.child = paddingNode;
        paddingNode.child = centerNode;
        centerNode.child = innerNode;

        final owner = LayoutOwner();
        outerNode.attach(owner);
        outerNode.layout(BoxConstraints.tight(const Size(200, 100)));
        expect(outerNode.needsLayout, isFalse);
        expect(innerNode.needsLayout, isFalse);

        // Mutate inner node width: 50 -> 80
        innerNode.width = 80;
        expect(innerNode.needsLayout, isTrue);
        // Because centerNode uses child size (parentUsesSize: true), centerNode is marked dirty!
        expect(centerNode.needsLayout, isTrue);

        // Flush dirty layout via LayoutOwner
        owner.flushLayout();

        expect(innerNode.needsLayout, isFalse);
        expect(centerNode.needsLayout, isFalse);
        expect(innerNode.size, const Size(80, 20));

        // Center re-centers child with new diff: (180 - 80, 80 - 20) = (100, 60)
        // Alignment.center offset = (50, 30)
        final newInnerOffset = (innerNode.parentData! as BoxParentData).offset;
        expect(newInnerOffset, const Offset(50, 30));

        // New total accumulated position: (10 + 50, 10 + 30) = (60, 40)
        final newTotalOffset =
            (centerNode.parentData! as BoxParentData).offset + newInnerOffset;
        expect(newTotalOffset, const Offset(60, 40));
      },
    );
  });
}
