import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

/// Test helper node that returns a fixed size.
class FixedSizeLayoutNode extends LayoutNode {
  FixedSizeLayoutNode(this.desiredSize);

  Size desiredSize;

  @override
  void performLayout() {
    size = constraints!.constrain(desiredSize);
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}

void main() {
  group('SizedBoxLayoutNode', () {
    test('without child, adopts tight explicit dimensions', () {
      final node = SizedBoxLayoutNode(width: 120.0, height: 60.0);
      node.layout(const BoxConstraints(maxWidth: 300.0, maxHeight: 300.0));
      expect(node.size, const Size(120.0, 60.0));
    });

    test('parent tight constraints override requested dimensions', () {
      final node = SizedBoxLayoutNode(width: 100.0, height: 50.0);
      node.layout(BoxConstraints.tight(const Size(200.0, 200.0)));
      expect(node.size, const Size(200.0, 200.0));
    });

    test('tightens constraints passed to child', () {
      final node = SizedBoxLayoutNode(width: 150.0, height: 75.0);
      final child = FixedSizeLayoutNode(const Size(10.0, 10.0));
      node.child = child;

      node.layout(const BoxConstraints(maxWidth: 500.0, maxHeight: 500.0));
      expect(child.constraints, BoxConstraints.tight(const Size(150.0, 75.0)));
      expect(child.size, const Size(150.0, 75.0));
      expect(node.size, const Size(150.0, 75.0));
    });

    test('null dimensions pass through incoming constraints', () {
      final node = SizedBoxLayoutNode(width: null, height: 80.0);
      final child = FixedSizeLayoutNode(const Size(60.0, 10.0));
      node.child = child;

      node.layout(const BoxConstraints(maxWidth: 300.0, maxHeight: 300.0));
      expect(child.constraints!.maxWidth, 300.0);
      expect(child.constraints!.minHeight, 80.0);
      expect(child.constraints!.maxHeight, 80.0);
      expect(node.size, const Size(60.0, 80.0));
    });

    test('property update marks node dirty', () {
      final node = SizedBoxLayoutNode(width: 100.0);
      node.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 200.0));
      expect(node.needsLayout, isFalse);

      node.width = 150.0;
      expect(node.needsLayout, isTrue);
    });
  });

  group('PaddingLayoutNode', () {
    test('without child, sizes to padding insets constrained', () {
      final node = PaddingLayoutNode(padding: const EdgeInsets.all(15.0));
      node.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 200.0));
      expect(node.size, const Size(30.0, 30.0));
    });

    test('deflates child constraints and insets child offset', () {
      final node = PaddingLayoutNode(
        padding: const EdgeInsets.fromLTRB(10.0, 20.0, 30.0, 40.0),
      );
      final child = FixedSizeLayoutNode(const Size(50.0, 50.0));
      node.child = child;

      node.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 200.0));
      // incoming: 200x200; horizontal insets: 40; vertical insets: 60
      expect(child.constraints!.maxWidth, 160.0);
      expect(child.constraints!.maxHeight, 140.0);
      expect(child.size, const Size(50.0, 50.0));

      // child offset = (left, top) = (10, 20)
      final childParentData = child.parentData! as BoxParentData;
      expect(childParentData.offset, const Offset(10.0, 20.0));

      // parent size = child size + insets = (50+40, 50+60) = (90, 110)
      expect(node.size, const Size(90.0, 110.0));
    });

    test('tight constraints deflate and preserve tight parent size', () {
      final node = PaddingLayoutNode(padding: const EdgeInsets.all(10.0));
      final child = FixedSizeLayoutNode(const Size(50.0, 50.0));
      node.child = child;

      node.layout(BoxConstraints.tight(const Size(100.0, 80.0)));
      expect(child.constraints, BoxConstraints.tight(const Size(80.0, 60.0)));
      expect(child.size, const Size(80.0, 60.0));
      expect(node.size, const Size(100.0, 80.0));
    });

    test('property change marks dirty', () {
      final node = PaddingLayoutNode(padding: const EdgeInsets.all(5.0));
      node.layout(const BoxConstraints(maxWidth: 100.0, maxHeight: 100.0));
      expect(node.needsLayout, isFalse);

      node.padding = const EdgeInsets.all(10.0);
      expect(node.needsLayout, isTrue);
    });
  });

  group('AlignLayoutNode', () {
    test('without child, expands or shrinkwraps', () {
      final node = AlignLayoutNode();
      node.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 100.0));
      // Without child and without factors: expands to incoming maximum
      expect(node.size, const Size(200.0, 100.0));

      final factorNode = AlignLayoutNode(widthFactor: 2.0, heightFactor: 2.0);
      factorNode.layout(
        const BoxConstraints(maxWidth: 200.0, maxHeight: 100.0),
      );
      // Without child, shrinkwrap gives 0 * factor = 0
      expect(factorNode.size, const Size(0.0, 0.0));
    });

    test('child receives loose constraints and is positioned by alignment', () {
      final node = AlignLayoutNode(alignment: Alignment.center);
      final child = FixedSizeLayoutNode(const Size(60.0, 40.0));
      node.child = child;

      node.layout(BoxConstraints.tight(const Size(200.0, 100.0)));
      expect(child.constraints, BoxConstraints.loose(const Size(200.0, 100.0)));
      expect(child.size, const Size(60.0, 40.0));
      expect(node.size, const Size(200.0, 100.0));

      final childParentData = child.parentData! as BoxParentData;
      // (200 - 60) / 2 = 70; (100 - 40) / 2 = 30
      expect(childParentData.offset, const Offset(70.0, 30.0));
    });

    test('all 9 standard alignments compute correct offsets', () {
      const parentSize = Size(200.0, 100.0);
      const childSize = Size(40.0, 20.0);
      // diff = (160, 80)
      final testCases = <Alignment, Offset>{
        Alignment.topLeft: const Offset(0.0, 0.0),
        Alignment.topCenter: const Offset(80.0, 0.0),
        Alignment.topRight: const Offset(160.0, 0.0),
        Alignment.centerLeft: const Offset(0.0, 40.0),
        Alignment.center: const Offset(80.0, 40.0),
        Alignment.centerRight: const Offset(160.0, 40.0),
        Alignment.bottomLeft: const Offset(0.0, 80.0),
        Alignment.bottomCenter: const Offset(80.0, 80.0),
        Alignment.bottomRight: const Offset(160.0, 80.0),
      };

      for (final entry in testCases.entries) {
        final node = AlignLayoutNode(alignment: entry.key);
        final child = FixedSizeLayoutNode(childSize);
        node.child = child;
        node.layout(BoxConstraints.tight(parentSize));
        final childParentData = child.parentData! as BoxParentData;
        expect(
          childParentData.offset,
          entry.value,
          reason: 'Alignment ${entry.key} offset mismatch',
        );
      }
    });

    test('widthFactor and heightFactor shrink-wrap child size', () {
      final node = AlignLayoutNode(
        alignment: Alignment.center,
        widthFactor: 2.0,
        heightFactor: 1.5,
      );
      final child = FixedSizeLayoutNode(const Size(50.0, 40.0));
      node.child = child;

      node.layout(const BoxConstraints(maxWidth: 300.0, maxHeight: 300.0));
      // size = (50 * 2.0, 40 * 1.5) = (100.0, 60.0)
      expect(node.size, const Size(100.0, 60.0));
      final childParentData = child.parentData! as BoxParentData;
      // center inside 100x60: (100-50)/2 = 25, (60-40)/2 = 10
      expect(childParentData.offset, const Offset(25.0, 10.0));
    });
  });

  group('CenterLayoutNode', () {
    test('centers child by default', () {
      final node = CenterLayoutNode();
      final child = FixedSizeLayoutNode(const Size(50.0, 20.0));
      node.child = child;

      node.layout(BoxConstraints.tight(const Size(200.0, 100.0)));
      expect(node.size, const Size(200.0, 100.0));
      final childParentData = child.parentData! as BoxParentData;
      expect(childParentData.offset, const Offset(75.0, 40.0));
    });

    test('supports widthFactor and heightFactor', () {
      final node = CenterLayoutNode(widthFactor: 2.0);
      final child = FixedSizeLayoutNode(const Size(40.0, 30.0));
      node.child = child;

      node.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 100.0));
      // widthFactor: 40 * 2 = 80; height expands to 100
      expect(node.size, const Size(80.0, 100.0));
      final childParentData = child.parentData! as BoxParentData;
      // x: (80 - 40) / 2 = 20; y: (100 - 30) / 2 = 35
      expect(childParentData.offset, const Offset(20.0, 35.0));
    });
  });
}
