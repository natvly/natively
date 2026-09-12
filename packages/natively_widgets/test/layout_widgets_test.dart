// Tests for Natively layout widgets and adapters.
//
// Verifies Element <-> LayoutNode lifecycle, mounting, updating, unmounting,
// and identity preservation.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void unmountElement(Element element) {
  void deactivateSubtree(Element el) {
    el.deactivate();
    el.visitChildren(deactivateSubtree);
  }

  void unmountSubtree(Element el) {
    el.visitChildren(unmountSubtree);
    el.unmount();
  }

  deactivateSubtree(element);
  unmountSubtree(element);
}

void main() {
  group('SizedBox widget and element lifecycle', () {
    test(
      'creates and mounts SingleChildLayoutElement with SizedBoxLayoutNode',
      () {
        const widget = SizedBox(width: 100, height: 50);
        final element = widget.createElement();

        expect(element, isA<SingleChildLayoutElement>());
        element.mount(null, null);

        expect(element.layoutNode, isA<SizedBoxLayoutNode>());
        final node = element.layoutNode as SizedBoxLayoutNode;
        expect(node.width, 100);
        expect(node.height, 50);

        // Verify layout through LayoutOwner
        final owner = LayoutOwner();
        node.attach(owner);
        node.layout(const BoxConstraints());
        expect(node.size, const Size(100, 50));

        unmountElement(element);
        expect(node.owner, isNull);
      },
    );

    test(
      'updating widget preserves LayoutNode instance and updates properties',
      () {
        const widget1 = SizedBox(width: 100, height: 50);
        final element = widget1.createElement();
        element.mount(null, null);

        final initialNode = element.layoutNode as SizedBoxLayoutNode;
        final owner = LayoutOwner();
        initialNode.attach(owner);
        initialNode.layout(const BoxConstraints());
        expect(initialNode.needsLayout, isFalse);

        // Update with new dimensions
        const widget2 = SizedBox(width: 120, height: 60);
        element.update(widget2);

        // Identity preserved!
        expect(identical(element.layoutNode, initialNode), isTrue);
        expect(initialNode.width, 120);
        expect(initialNode.height, 60);
        // Property change marked node dirty
        expect(initialNode.needsLayout, isTrue);

        owner.flushLayout();
        expect(initialNode.size, const Size(120, 60));
        expect(initialNode.needsLayout, isFalse);

        unmountElement(element);
      },
    );

    test('constructors: shrink, expand, square, fromSize', () {
      const shrink = SizedBox.shrink();
      expect(shrink.width, 0.0);
      expect(shrink.height, 0.0);

      const expand = SizedBox.expand();
      expect(expand.width, double.infinity);
      expect(expand.height, double.infinity);

      const square = SizedBox.square(dimension: 42.0);
      expect(square.width, 42.0);
      expect(square.height, 42.0);

      final fromSize = SizedBox.fromSize(size: const Size(30, 40));
      expect(fromSize.width, 30.0);
      expect(fromSize.height, 40.0);
    });
  });

  group('Padding widget and element lifecycle', () {
    test('creates PaddingLayoutNode and attaches child layout node', () {
      const widget = Padding(
        padding: EdgeInsets.all(12),
        child: SizedBox(width: 80, height: 40),
      );

      final element = widget.createElement();
      element.mount(null, null);

      expect(element.layoutNode, isA<PaddingLayoutNode>());
      final paddingNode = element.layoutNode as PaddingLayoutNode;
      expect(paddingNode.padding, const EdgeInsets.all(12));

      // Child layout node attached
      expect(paddingNode.child, isA<SizedBoxLayoutNode>());
      final childNode = paddingNode.child as SizedBoxLayoutNode;
      expect(childNode.width, 80);
      expect(childNode.height, 40);

      // Perform layout
      final owner = LayoutOwner();
      paddingNode.attach(owner);
      paddingNode.layout(const BoxConstraints());

      expect(paddingNode.size, const Size(104, 64));
      final childParentData = childNode.parentData! as BoxParentData;
      expect(childParentData.offset, const Offset(12, 12));

      unmountElement(element);
      expect(paddingNode.child, isNull);
    });

    test('removing child detaches its LayoutNode before owner attachment', () {
      const widget = Padding(
        padding: EdgeInsets.all(10),
        child: SizedBox(width: 50, height: 50),
      );
      final element = widget.createElement();
      element.mount(null, null);

      final paddingNode = element.layoutNode as PaddingLayoutNode;
      final removedNode = paddingNode.child!;

      element.update(const Padding(padding: EdgeInsets.all(10)));

      expect(paddingNode.child, isNull);
      expect(removedNode.parent, isNull);
      expect(removedNode.owner, isNull);

      unmountElement(element);
    });

    test('removing child detaches its LayoutNode from an attached owner', () {
      const widget = Padding(
        padding: EdgeInsets.all(10),
        child: SizedBox(width: 50, height: 50),
      );
      final element = widget.createElement();
      element.mount(null, null);

      final paddingNode = element.layoutNode as PaddingLayoutNode;
      final removedNode = paddingNode.child!;
      final owner = LayoutOwner()..rootNode = paddingNode;
      paddingNode.layout(const BoxConstraints());

      expect(removedNode.owner, same(owner));

      element.update(const Padding(padding: EdgeInsets.all(10)));

      expect(paddingNode.child, isNull);
      expect(removedNode.parent, isNull);
      expect(removedNode.owner, isNull);
      expect(paddingNode.owner, same(owner));

      owner.rootNode = null;
      unmountElement(element);
    });

    test('updating padding invalidates layout while preserving LayoutNode', () {
      const widget1 = Padding(
        padding: EdgeInsets.all(10),
        child: SizedBox(width: 50, height: 50),
      );
      final element = widget1.createElement();
      element.mount(null, null);

      final paddingNode = element.layoutNode as PaddingLayoutNode;
      final owner = LayoutOwner();
      paddingNode.attach(owner);
      paddingNode.layout(const BoxConstraints());
      expect(paddingNode.size, const Size(70, 70));

      // Update padding
      const widget2 = Padding(
        padding: EdgeInsets.all(20),
        child: SizedBox(width: 50, height: 50),
      );
      element.update(widget2);

      expect(identical(element.layoutNode, paddingNode), isTrue);
      expect(paddingNode.padding, const EdgeInsets.all(20));
      expect(paddingNode.needsLayout, isTrue);

      owner.flushLayout();
      expect(paddingNode.size, const Size(90, 90));

      unmountElement(element);
    });
  });

  group('Align and Center widgets and element lifecycle', () {
    test('Align mounts AlignLayoutNode with correct alignment and factor', () {
      const widget = Align(
        alignment: Alignment.bottomRight,
        widthFactor: 2.0,
        heightFactor: 3.0,
        child: SizedBox(width: 40, height: 20),
      );

      final element = widget.createElement();
      element.mount(null, null);

      expect(element.layoutNode, isA<AlignLayoutNode>());
      final alignNode = element.layoutNode as AlignLayoutNode;
      expect(alignNode.alignment, Alignment.bottomRight);
      expect(alignNode.widthFactor, 2.0);
      expect(alignNode.heightFactor, 3.0);

      final owner = LayoutOwner();
      alignNode.attach(owner);
      alignNode.layout(const BoxConstraints());

      expect(alignNode.size, const Size(80, 60));
      final childParentData = alignNode.child!.parentData! as BoxParentData;
      expect(childParentData.offset, const Offset(40, 40));

      unmountElement(element);
    });

    test('Center creates CenterLayoutNode with Alignment.center', () {
      const widget = Center(child: SizedBox(width: 60, height: 30));

      final element = widget.createElement();
      element.mount(null, null);

      expect(element.layoutNode, isA<CenterLayoutNode>());
      final centerNode = element.layoutNode as CenterLayoutNode;
      expect(centerNode.alignment, Alignment.center);

      final owner = LayoutOwner();
      centerNode.attach(owner);
      centerNode.layout(BoxConstraints.tight(const Size(200, 100)));

      expect(centerNode.size, const Size(200, 100));
      final childParentData = centerNode.child!.parentData! as BoxParentData;
      expect(childParentData.offset, const Offset(70, 35));

      unmountElement(element);
    });
  });

  group('Element hierarchy and layout node attachment', () {
    test('nested widget tree builds and connects full LayoutNode tree', () {
      // Tree: SizedBox -> Padding -> Center -> SizedBox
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

      final rootNode = rootElement.layoutNode as SizedBoxLayoutNode;
      expect(rootNode.child, isA<PaddingLayoutNode>());

      final paddingNode = rootNode.child as PaddingLayoutNode;
      expect(paddingNode.child, isA<CenterLayoutNode>());

      final centerNode = paddingNode.child as CenterLayoutNode;
      expect(centerNode.child, isA<SizedBoxLayoutNode>());

      final leafNode = centerNode.child as SizedBoxLayoutNode;
      expect(leafNode.width, 50);
      expect(leafNode.height, 20);

      // Perform layout on root
      final owner = LayoutOwner();
      rootNode.attach(owner);
      rootNode.layout(BoxConstraints.tight(const Size(200, 100)));

      expect(rootNode.size, const Size(200, 100));
      expect(paddingNode.size, const Size(200, 100));
      expect(centerNode.size, const Size(180, 80));
      expect(leafNode.size, const Size(50, 20));

      final leafParentData = leafNode.parentData! as BoxParentData;
      // Center size is 180x80, child is 50x20. Center offset = ((180-50)/2, (80-20)/2) = (65, 30)
      expect(leafParentData.offset, const Offset(65, 30));

      // Unmounting root tears down correctly
      unmountElement(rootElement);
    });
  });
}
