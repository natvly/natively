// Unit tests for SingleChildScrollLayoutNode.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and ADR-0017.

import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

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
  group('SingleChildScrollLayoutNode', () {
    test('vertical scrolling: content larger than viewport', () {
      var layoutCallbackCalled = false;
      final scrollNode = SingleChildScrollLayoutNode(
        scrollDirection: Axis.vertical,
        onLayout: () => layoutCallbackCalled = true,
      );
      final child = FixedSizeLayoutNode(const Size(390.0, 2200.0));
      scrollNode.child = child;

      scrollNode.layout(BoxConstraints.tight(const Size(390.0, 844.0)));

      // Viewport size is constrained to incoming constraints
      expect(scrollNode.size, const Size(390.0, 844.0));
      // Content size is child's full extent
      expect(scrollNode.contentSize, const Size(390.0, 2200.0));
      // Child received unbounded height constraint with tight width constraint
      expect(child.constraints!.minWidth, equals(390.0));
      expect(child.constraints!.maxWidth, equals(390.0));
      expect(child.constraints!.minHeight, equals(0.0));
      expect(child.constraints!.maxHeight, equals(double.infinity));
      // Child offset is at (0, 0) relative to content container
      final parentData = child.parentData as BoxParentData;
      expect(parentData.offset, equals(Offset.zero));
      expect(layoutCallbackCalled, isTrue);
    });

    test(
      'vertical scrolling: content smaller than viewport under loose constraints',
      () {
        final scrollNode = SingleChildScrollLayoutNode(
          scrollDirection: Axis.vertical,
        );
        final child = FixedSizeLayoutNode(const Size(300.0, 400.0));
        scrollNode.child = child;

        scrollNode.layout(
          const BoxConstraints(maxWidth: 500.0, maxHeight: 800.0),
        );

        expect(scrollNode.size, const Size(300.0, 400.0));
        expect(scrollNode.contentSize, const Size(300.0, 400.0));
      },
    );

    test('horizontal scrolling: content larger than viewport', () {
      final scrollNode = SingleChildScrollLayoutNode(
        scrollDirection: Axis.horizontal,
      );
      final child = FixedSizeLayoutNode(const Size(1500.0, 300.0));
      scrollNode.child = child;

      scrollNode.layout(BoxConstraints.tight(const Size(400.0, 300.0)));

      expect(scrollNode.size, const Size(400.0, 300.0));
      expect(scrollNode.contentSize, const Size(1500.0, 300.0));
      expect(child.constraints!.minWidth, equals(0.0));
      expect(child.constraints!.maxWidth, equals(double.infinity));
      expect(child.constraints!.minHeight, equals(300.0));
      expect(child.constraints!.maxHeight, equals(300.0));
    });

    test(
      'horizontal scrolling: content smaller than viewport under loose constraints',
      () {
        final scrollNode = SingleChildScrollLayoutNode(
          scrollDirection: Axis.horizontal,
        );
        final child = FixedSizeLayoutNode(const Size(200.0, 250.0));
        scrollNode.child = child;

        scrollNode.layout(
          const BoxConstraints(maxWidth: 800.0, maxHeight: 500.0),
        );

        expect(scrollNode.size, const Size(200.0, 250.0));
        expect(scrollNode.contentSize, const Size(200.0, 250.0));
      },
    );

    test(
      'null child layout resolves to smallest constraints and zero content size',
      () {
        final scrollNode = SingleChildScrollLayoutNode();
        scrollNode.layout(
          const BoxConstraints(
            minWidth: 50.0,
            minHeight: 60.0,
            maxWidth: 300.0,
            maxHeight: 400.0,
          ),
        );

        expect(scrollNode.size, const Size(50.0, 60.0));
        expect(scrollNode.contentSize, equals(Size.zero));
      },
    );

    test('changing scrollDirection marks needs layout', () {
      final scrollNode = SingleChildScrollLayoutNode(
        scrollDirection: Axis.vertical,
      );
      scrollNode.layout(BoxConstraints.tight(const Size(200.0, 200.0)));
      expect(scrollNode.needsLayout, isFalse);

      scrollNode.scrollDirection = Axis.horizontal;
      expect(scrollNode.needsLayout, isTrue);
    });
  });
}
