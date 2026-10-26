import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

/// Test helper node that records performLayout calls.
class MockLayoutNode extends SingleChildLayoutNode {
  MockLayoutNode({this.fixedSize, this.onPerformLayout});

  Size? fixedSize;
  void Function(MockLayoutNode node)? onPerformLayout;
  int layoutCount = 0;

  @override
  void performLayout() {
    layoutCount++;
    if (onPerformLayout != null) {
      onPerformLayout!(this);
      return;
    }
    if (fixedSize != null) {
      size = constraints!.constrain(fixedSize!);
    } else if (child != null) {
      child!.layout(constraints!, parentUsesSize: true);
      size = child!.size;
    } else {
      size = constraints!.smallest;
    }
  }
}

void main() {
  test(
    'lazy viewport isolates row work under loose cross-axis constraints',
    () {
      final owner = LayoutOwner();
      final column = FlexLayoutNode(direction: Axis.vertical);
      final viewport = LazyScrollLayoutNode();
      column.addChild(viewport);
      final data = viewport.parentData! as FlexParentData;
      data.flex = 1;
      data.fit = FlexFit.tight;
      owner.rootNode = column;
      owner.stageRootConstraints(BoxConstraints.tight(const Size(100, 200)));
      owner.flushLayout();
      expect(viewport.constraints!.isTight, isFalse);
      expect(viewport.size, const Size(100, 200));

      final row = MockLayoutNode(fixedSize: const Size(100, 50));
      viewport.addChild(row);
      expect(column.needsLayout, isFalse);
      expect(owner.workIsConfinedTo(viewport), isTrue);
      owner.flushLayout();
      row.fixedSize = const Size(100, 80);
      row.markNeedsLayout();
      expect(column.needsLayout, isFalse);
      owner.flushLayout();
      expect(row.size, const Size(100, 80));
      expect(viewport.size, const Size(100, 200));

      // A real parent/environment change still escapes the scoped request and
      // recomputes both the viewport and its children's cross-axis dimensions.
      owner.stageRootConstraints(BoxConstraints.tight(const Size(160, 300)));
      expect(owner.workIsConfinedTo(viewport), isFalse);
      owner.flushLayout();
      expect(column.size, const Size(160, 300));
      expect(viewport.size, const Size(160, 300));
      expect(row.size, const Size(160, 80));
      viewport.removeChild(row);
      expect(column.needsLayout, isFalse);
      expect(owner.workIsConfinedTo(viewport), isTrue);
      owner.flushLayout();
      expect(owner.hasPendingLayout, isFalse);
    },
  );

  test(
    'failed clean node with new constraints retries identical constraints',
    () {
      final node = MockLayoutNode();
      node.layout(BoxConstraints.tight(const Size(40, 40)));
      node.onPerformLayout = (_) => throw StateError('measurement');
      const changed = BoxConstraints.tightFor(width: 60, height: 60);
      expect(() => node.layout(changed), throwsStateError);
      expect(node.needsLayout, isTrue);
      expect(node.layoutCount, 2);
      node.onPerformLayout = (current) => current.size = const Size(60, 60);
      node.layout(changed);
      expect(node.layoutCount, 3);
      expect(node.size, const Size(60, 60));
    },
  );

  test('root staging defers first layout and coalesces finite constraints', () {
    final owner = LayoutOwner();
    final node = MockLayoutNode();
    owner.rootNode = node;
    expect(node.constraints, isNull);
    owner.stageRootConstraints(BoxConstraints.tight(const Size(40, 80)));
    owner.stageRootConstraints(BoxConstraints.tight(const Size(60, 90)));
    expect(node.layoutCount, 0);
    expect(owner.pendingLayoutCount, 1);
    expect(owner.flushLayout(), 1);
    expect(node.size, const Size(60, 90));
    expect(owner.hasPendingLayout, isFalse);
    expect(
      () => owner.stageRootConstraints(const BoxConstraints()),
      throwsArgumentError,
    );
  });

  test(
    'failed staged root retains newest request and rejects staging during layout',
    () {
      final owner = LayoutOwner();
      final node = MockLayoutNode();
      owner.rootNode = node;
      owner.stageRootConstraints(BoxConstraints.tight(const Size(40, 80)));
      owner.flushLayout();
      node.onPerformLayout = (_) => throw StateError('measurement');
      owner.stageRootConstraints(BoxConstraints.tight(const Size(60, 90)));
      expect(owner.flushLayout, throwsStateError);
      expect(owner.hasPendingLayout, isTrue);
      owner.stageRootConstraints(BoxConstraints.tight(const Size(70, 100)));
      node.onPerformLayout = (_) =>
          owner.stageRootConstraints(BoxConstraints.tight(const Size(80, 110)));
      expect(owner.flushLayout, throwsStateError);
      node.onPerformLayout = (current) =>
          current.size = current.constraints!.biggest;
      expect(owner.flushLayout(), 1);
      expect(node.size, const Size(70, 100));
      expect(owner.hasPendingLayout, isFalse);
      owner.rootNode = null;
      expect(
        () => owner.stageRootConstraints(
          BoxConstraints.tight(const Size(40, 80)),
        ),
        throwsStateError,
      );
    },
  );

  test('recursive layout-owner flush rejects and restores its guard', () {
    final owner = LayoutOwner();
    final node = MockLayoutNode()..attach(owner);
    node.layout(BoxConstraints.tight(const Size(40, 40)));
    node.onPerformLayout = (_) => owner.flushLayout();
    node.markNeedsLayout();
    expect(owner.flushLayout, throwsStateError);
    expect(owner.hasPendingLayout, isTrue);
    node.onPerformLayout = (current) => current.size = const Size(40, 40);
    owner.flushLayout();
    expect(owner.hasPendingLayout, isFalse);
  });
  group('LayoutNode Core Lifecycle', () {
    test('adoptChild and dropChild update parent, depth, and parentData', () {
      final parent = MockLayoutNode();
      final child = MockLayoutNode();

      expect(child.parent, isNull);
      expect(child.parentData, isNull);
      expect(child.depth, 0);

      parent.child = child;

      expect(child.parent, equals(parent));
      expect(child.parentData, isA<BoxParentData>());
      expect(child.depth, 1);

      parent.child = null;

      expect(child.parent, isNull);
      expect(child.parentData, isNull);
      expect(child.depth, 0);
    });

    test('attach and detach propagate owner recursively', () {
      final owner = LayoutOwner();
      final parent = MockLayoutNode();
      final child = MockLayoutNode();
      parent.child = child;

      owner.rootNode = parent;

      expect(parent.owner, equals(owner));
      expect(child.owner, equals(owner));

      owner.rootNode = null;

      expect(parent.owner, isNull);
      expect(child.owner, isNull);
    });

    test('reparenting a subtree updates descendant depths recursively', () {
      final firstParent = MockLayoutNode();
      final subtreeRoot = MockLayoutNode();
      final subtreeChild = MockLayoutNode();
      subtreeRoot.child = subtreeChild;
      firstParent.child = subtreeRoot;

      expect(subtreeRoot.depth, 1);
      expect(subtreeChild.depth, 2);

      firstParent.child = null;
      expect(subtreeRoot.depth, 0);
      expect(subtreeChild.depth, 1);

      final newRoot = MockLayoutNode();
      final middle = MockLayoutNode();
      final newParent = MockLayoutNode();
      newRoot.child = middle;
      middle.child = newParent;
      newParent.child = subtreeRoot;

      expect(newParent.depth, 2);
      expect(subtreeRoot.depth, 3);
      expect(subtreeChild.depth, 4);
    });

    test('constraints flow downward and size flows upward', () {
      final parent = MockLayoutNode();
      final child = MockLayoutNode(fixedSize: const Size(60.0, 40.0));
      parent.child = child;

      const incoming = BoxConstraints(maxWidth: 200.0, maxHeight: 200.0);
      parent.layout(incoming, parentUsesSize: true);

      expect(parent.constraints, equals(incoming));
      expect(child.constraints, equals(incoming));
      expect(child.size, const Size(60.0, 40.0));
      expect(parent.size, const Size(60.0, 40.0));
      expect(parent.needsLayout, isFalse);
      expect(child.needsLayout, isFalse);
    });

    test('clean nodes are not unnecessarily laid out if constraints match', () {
      final parent = MockLayoutNode();
      final child = MockLayoutNode(fixedSize: const Size(50.0, 50.0));
      parent.child = child;

      const constraints = BoxConstraints(maxWidth: 100.0, maxHeight: 100.0);
      parent.layout(constraints, parentUsesSize: true);

      expect(parent.layoutCount, 1);
      expect(child.layoutCount, 1);

      // Relayout parent with same constraints: clean child should NOT be laid out again!
      parent.markNeedsLayout();
      parent.layout(constraints, parentUsesSize: true);

      expect(parent.layoutCount, 2);
      expect(child.layoutCount, 1); // Clean subtree skip!
    });

    test('changing constraints triggers relayout on clean child', () {
      final parent = MockLayoutNode();
      final child = MockLayoutNode(fixedSize: const Size(50.0, 50.0));
      parent.child = child;

      parent.layout(
        const BoxConstraints(maxWidth: 100.0, maxHeight: 100.0),
        parentUsesSize: true,
      );
      expect(child.layoutCount, 1);

      // Parent receives different constraints: child must be laid out with new constraints!
      parent.layout(
        const BoxConstraints(maxWidth: 200.0, maxHeight: 200.0),
        parentUsesSize: true,
      );
      expect(child.layoutCount, 2);
    });
  });

  group('Layout Invalidation & Relayout Boundaries', () {
    test('tight constraints establish relayout boundary isolating parent', () {
      final owner = LayoutOwner();
      final parent = MockLayoutNode();
      final child = MockLayoutNode(fixedSize: const Size(50.0, 50.0));
      parent.child = child;
      owner.rootNode = parent;

      // Parent lays out child under tight constraints.
      // A tight child becomes its own relayout boundary!
      parent.onPerformLayout = (p) {
        p.child!.layout(
          const BoxConstraints.tightFor(width: 50.0, height: 50.0),
          parentUsesSize: true,
        );
        p.size = p.child!.size;
      };

      parent.layout(
        const BoxConstraints(maxWidth: 200.0, maxHeight: 200.0),
        parentUsesSize: true,
      );

      expect(child.relayoutBoundary, equals(child));
      expect(parent.needsLayout, isFalse);
      expect(child.needsLayout, isFalse);

      // Marking child dirty should NOT dirty parent because child is a relayout boundary!
      child.markNeedsLayout();

      expect(child.needsLayout, isTrue);
      expect(parent.needsLayout, isFalse); // Parent remains clean!
      expect(owner.hasPendingLayout, isTrue);
      expect(owner.pendingLayoutCount, 1);

      // Flushing layout lays out only child!
      owner.flushLayout();

      expect(child.needsLayout, isFalse);
      expect(parent.needsLayout, isFalse);
      expect(child.layoutCount, 2);
      expect(parent.layoutCount, 1);
    });

    test(
      'loose constraints propagate dirty state up to non-tight parent boundary',
      () {
        final owner = LayoutOwner();
        final parent = MockLayoutNode();
        final child = MockLayoutNode(fixedSize: const Size(50.0, 50.0));
        parent.child = child;
        owner.rootNode = parent;

        // Parent lays out child under loose constraints, using child size.
        parent.onPerformLayout = (p) {
          p.child!.layout(
            const BoxConstraints(maxWidth: 100.0, maxHeight: 100.0),
            parentUsesSize: true,
          );
          p.size = p.child!.size;
        };

        parent.layout(
          const BoxConstraints(maxWidth: 200.0, maxHeight: 200.0),
          parentUsesSize: false,
        );

        // Parent is root, so parent is boundary. Child's boundary is parent!
        expect(parent.relayoutBoundary, equals(parent));
        expect(child.relayoutBoundary, equals(parent));

        child.markNeedsLayout();

        // Invalidation propagated to parent!
        expect(child.needsLayout, isTrue);
        expect(parent.needsLayout, isTrue);
        expect(owner.pendingLayoutCount, 1);

        owner.flushLayout();

        expect(parent.needsLayout, isFalse);
        expect(child.needsLayout, isFalse);
      },
    );

    test('LayoutOwner preserves first-scheduled order at equal depth', () {
      final owner = LayoutOwner();
      final first = MockLayoutNode(fixedSize: const Size(10.0, 10.0));
      final second = MockLayoutNode(fixedSize: const Size(20.0, 20.0));

      first.attach(owner);
      second.attach(owner);
      const constraints = BoxConstraints(maxWidth: 100.0, maxHeight: 100.0);
      first.layout(constraints);
      second.layout(constraints);

      final layoutOrder = <MockLayoutNode>[];
      first.onPerformLayout = (node) {
        layoutOrder.add(node);
        node.size = const Size(10.0, 10.0);
      };
      second.onPerformLayout = (node) {
        layoutOrder.add(node);
        node.size = const Size(20.0, 20.0);
      };

      first.markNeedsLayout();
      second.markNeedsLayout();

      owner.flushLayout();

      expect(layoutOrder, [first, second]);
    });

    test('LayoutOwner coalesces runtime wake-ups while work is queued', () {
      var wakeUps = 0;
      final owner = LayoutOwner(onNeedsLayout: () => wakeUps++);
      final first = MockLayoutNode(fixedSize: const Size(10.0, 10.0));
      final second = MockLayoutNode(fixedSize: const Size(20.0, 20.0));

      first.attach(owner);
      second.attach(owner);
      const constraints = BoxConstraints.tightFor(width: 20.0, height: 20.0);
      first.layout(constraints);
      second.layout(constraints);

      first.markNeedsLayout();
      expect(wakeUps, equals(1));

      // The second dirty node is handled by the already-requested flush and
      // must not enqueue another runtime wake-up.
      second.markNeedsLayout();
      expect(wakeUps, equals(1));
      expect(owner.pendingLayoutCount, equals(2));

      owner.flushLayout();
      expect(owner.hasPendingLayout, isFalse);

      // Once the queue drains, the next dirty transition needs a fresh wake-up.
      second.markNeedsLayout();
      expect(wakeUps, equals(2));
    });

    test('LayoutOwner restores failed layout work for deterministic retry', () {
      final owner = LayoutOwner();
      final node = MockLayoutNode(fixedSize: const Size(20.0, 20.0));
      node.attach(owner);
      const constraints = BoxConstraints.tightFor(width: 20.0, height: 20.0);
      node.layout(constraints);

      node.onPerformLayout = (_) {
        throw StateError('simulated layout failure');
      };
      node.markNeedsLayout();

      expect(() => owner.flushLayout(), throwsStateError);
      expect(node.needsLayout, isTrue);
      expect(owner.hasPendingLayout, isTrue);
      expect(owner.pendingLayoutCount, 1);

      node.onPerformLayout = (current) {
        current.size = const Size(20.0, 20.0);
      };
      final laidOut = owner.flushLayout();

      expect(laidOut, 1);
      expect(node.needsLayout, isFalse);
      expect(owner.hasPendingLayout, isFalse);
    });

    test('LayoutOwner handles large dirty sets without selection scans', () {
      final owner = LayoutOwner();
      const constraints = BoxConstraints.tightFor(width: 10.0, height: 10.0);
      final nodes = <MockLayoutNode>[];

      for (var i = 0; i < 2000; i++) {
        final node = MockLayoutNode(fixedSize: const Size(10.0, 10.0));
        node.attach(owner);
        node.layout(constraints);
        node.markNeedsLayout();
        nodes.add(node);
      }

      expect(owner.pendingLayoutCount, equals(2000));
      final laidOut = owner.flushLayout(maxIterations: 2500);
      expect(laidOut, equals(2000));
      expect(owner.pendingLayoutCount, equals(0));
      expect(nodes.every((node) => !node.needsLayout), isTrue);
    });

    test('LayoutOwner re-buckets scheduled nodes across depth changes', () {
      final owner = LayoutOwner();
      final oldParent = MockLayoutNode();
      final moved = MockLayoutNode(fixedSize: const Size(10.0, 10.0));
      oldParent.child = moved;
      oldParent.attach(owner);

      const constraints = BoxConstraints.tightFor(width: 10.0, height: 10.0);
      moved.layout(constraints);
      moved.markNeedsLayout();
      expect(owner.pendingLayoutCount, equals(1));

      // Detaching from the old parent moves the scheduled node from depth 1 to
      // depth 0. Attaching it beneath a deeper attached parent then changes its
      // live depth again before flush. The queue must not process it using the
      // stale depth.
      oldParent.child = null;

      final newRoot = MockLayoutNode();
      final middle = MockLayoutNode();
      final newParent = MockLayoutNode(fixedSize: const Size(10.0, 10.0));
      newRoot.child = middle;
      middle.child = newParent;
      newRoot.attach(owner);
      newParent.child = moved;

      newParent.layout(constraints);
      final order = <MockLayoutNode>[];
      newParent.onPerformLayout = (node) {
        order.add(node);
        node.size = const Size(10.0, 10.0);
      };
      moved.onPerformLayout = (node) {
        order.add(node);
        node.size = const Size(10.0, 10.0);
      };
      newParent.markNeedsLayout();

      expect(newParent.depth, equals(2));
      expect(moved.depth, equals(3));
      owner.flushLayout();
      expect(order, [newParent, moved]);
    });

    test('LayoutOwner flushes nodes in depth order (shallowest first)', () {
      final owner = LayoutOwner();
      final grandParent = MockLayoutNode();
      final parent = MockLayoutNode();
      final child = MockLayoutNode();
      grandParent.child = parent;
      parent.child = child;
      owner.rootNode = grandParent;

      // Make every node its own boundary
      grandParent.onPerformLayout = (gp) {
        gp.child!.layout(
          const BoxConstraints.tightFor(width: 50.0, height: 50.0),
        );
        gp.size = const Size(100.0, 100.0);
      };
      parent.onPerformLayout = (p) {
        p.child!.layout(
          const BoxConstraints.tightFor(width: 20.0, height: 20.0),
        );
        p.size = const Size(50.0, 50.0);
      };
      child.onPerformLayout = (c) {
        c.size = const Size(20.0, 20.0);
      };

      grandParent.layout(BoxConstraints.tight(const Size(100.0, 100.0)));

      // Mark all nodes dirty in reverse order (child first, then parent, then grandParent)
      child.markNeedsLayout();
      parent.markNeedsLayout();
      grandParent.markNeedsLayout();

      final layoutOrder = <MockLayoutNode>[];
      grandParent.onPerformLayout = (gp) {
        layoutOrder.add(gp);
        gp.size = const Size(100.0, 100.0);
      };
      parent.onPerformLayout = (p) {
        layoutOrder.add(p);
        p.size = const Size(50.0, 50.0);
      };
      child.onPerformLayout = (c) {
        layoutOrder.add(c);
        c.size = const Size(20.0, 20.0);
      };

      owner.flushLayout();

      // Must be laid out shallowest first: grandParent (depth 0), parent (depth 1), child (depth 2)
      expect(layoutOrder, [grandParent, parent, child]);
    });
  });
}
