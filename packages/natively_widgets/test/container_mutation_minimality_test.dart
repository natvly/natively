import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Container Mutation Minimality and Layout Invariants', () {
    test(
      'Color change does not invalidate layout and produces only property change in change set',
      () {
        final root = NativeControlRoot(
          child: Container(
            color: const Color(0xFFFF0000),
            child: const SizedBox(width: 50, height: 50),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(const BoxConstraints());

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        expect(snapshot1.nodeCount, 2);

        // Update only the color
        root.update(
          NativeControlRoot(
            child: Container(
              color: const Color(0xFF00FF00),
              child: const SizedBox(width: 50, height: 50),
            ),
          ),
        );

        // Invariant: Layout must NOT be dirtied by a pure color change
        expect(root.layoutNode.needsLayout, isFalse);

        final snapshot2 = root.materialiseIncremental(snapshot1);

        // Incremental change set verification
        expect(root.changeSet.isFullRebuild, isFalse);
        expect(root.changeSet.propertyChangedNodeIds, {const NativeNodeId(1)});
        expect(root.changeSet.frameChangedNodeIds, isEmpty);

        // Frame and object identity preserved
        expect(
          snapshot2[const NativeNodeId(1)]!.frame,
          snapshot1[const NativeNodeId(1)]!.frame,
        );
      },
    );

    test(
      'Radius, shadow, and gradient change does not dirty layout when child size is fixed',
      () {
        final root = NativeControlRoot(
          child: Container(
            decoration: const BoxDecoration(color: Color(0xFF112233)),
            child: const SizedBox(width: 80, height: 60),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(const BoxConstraints());

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        // Update decoration with radius, shadow, and gradient (no border padding change)
        root.update(
          NativeControlRoot(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF112233),
                borderRadius: BorderRadius.circular(10.0),
                boxShadow: const [
                  BoxShadow(color: Color(0x33000000), blurRadius: 4.0),
                ],
                gradient: const LinearGradient(
                  colors: [Color(0xFF000000), Color(0xFFFFFFFF)],
                ),
              ),
              child: const SizedBox(width: 80, height: 60),
            ),
          ),
        );

        // Visual box decoration changes (without padding/border) do not dirty layout
        expect(root.layoutNode.needsLayout, isFalse);

        final snapshot2 = root.materialiseIncremental(snapshot1);
        expect(snapshot2.nodeCount, 2);

        expect(root.changeSet.isFullRebuild, isFalse);
        expect(root.changeSet.propertyChangedNodeIds, {const NativeNodeId(1)});
        expect(root.changeSet.frameChangedNodeIds, isEmpty);
      },
    );

    test(
      'Margin change invalidates layout and records frame change for root and native control',
      () {
        final root = NativeControlRoot(
          child: Container(
            margin: const EdgeInsets.all(10),
            color: const Color(0xFFAABBCC),
            child: const SizedBox(width: 40, height: 40),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(const BoxConstraints());

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        // Increase margin
        root.update(
          NativeControlRoot(
            child: Container(
              margin: const EdgeInsets.all(25),
              color: const Color(0xFFAABBCC),
              child: const SizedBox(width: 40, height: 40),
            ),
          ),
        );

        // Margin affects layout spacing
        owner.flushLayout();

        final snapshot2 = root.materialiseIncremental(snapshot1);

        expect(root.changeSet.isFullRebuild, isFalse);
        expect(root.changeSet.frameChangedNodeIds, {
          const NativeNodeId(0),
          const NativeNodeId(1),
        });
        // Root frame grew to accommodate margin
        expect(root.layoutNode.size, const Size(90, 90));
        // Child DecoratedBox frame origin shifted from (10, 10) to (25, 25)
        expect(
          snapshot2[const NativeNodeId(1)]!.frame,
          const Rect.fromLTWH(25, 25, 40, 40),
        );
      },
    );
  });
}
