// Stack and Positioned widget tests for Natively widgets.
//
// Conforms to docs/NODE_MODEL.md, docs/RECONCILIATION.md, and docs/LAYOUT.md.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Pass extends StatelessWidget {
  const _Pass(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

void main() {
  group('Stack and Positioned Widgets', () {
    test(
      'Stack and Positioned are virtualized (0 NativeNodes for containers)',
      () {
        final service = FakeIntrinsicMeasurementService()
          ..setHandler((_) => const MeasurementResult(size: Size(60, 18)));

        final root = NativeControlRoot(
          measurementService: service,
          child: const Stack(
            textDirection: TextDirection.ltr,
            children: [
              Text('Base Text'),
              Positioned(left: 10, top: 10, child: Text('Overlay Text')),
            ],
          ),
        ).createElement();

        final owner = LayoutOwner();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));

        final snapshot = root.materialise(root);

        // Total NativeNodes: 1 root (UIView) + 2 Text (NativeParagraph) = 3
        // Stack and Positioned MUST NOT produce NativeNodes!
        expect(snapshot.nodeCount, equals(3));
        final viewTypes =
            snapshot.nodes.values.map((n) => n.viewType.value).toList()..sort();
        expect(
          viewTypes,
          equals(['NativeParagraph', 'NativeParagraph', 'UIView']),
        );
      },
    );

    test('Positioned constructor validates mutually exclusive arguments', () {
      expect(
        () =>
            Positioned(left: 10, right: 10, width: 50, child: const SizedBox()),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => Positioned(
          top: 10,
          bottom: 10,
          height: 50,
          child: const SizedBox(),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test(
      'Positioned.fill constructor sets 0.0 default on all edges and null width/height',
      () {
        const fill = Positioned.fill(child: SizedBox());
        expect(fill.left, 0.0);
        expect(fill.top, 0.0);
        expect(fill.right, 0.0);
        expect(fill.bottom, 0.0);
        expect(fill.width, isNull);
        expect(fill.height, isNull);
      },
    );

    test('Positioned.fromRect sets left, top, width, height from Rect', () {
      final fromRect = Positioned.fromRect(
        rect: const Rect.fromLTWH(10, 20, 100, 50),
        child: const SizedBox(),
      );
      expect(fromRect.left, 10.0);
      expect(fromRect.top, 20.0);
      expect(fromRect.width, 100.0);
      expect(fromRect.height, 50.0);
      expect(fromRect.right, isNull);
      expect(fromRect.bottom, isNull);
    });

    test('Positioned outside any layout ancestor throws StateError', () {
      final element = const Positioned(
        left: 10,
        child: SizedBox(),
      ).createElement();

      expect(
        () => element.mount(null, null),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('none'),
          ),
        ),
      );
    });

    test('Positioned under non-Stack layout ancestor throws StateError', () {
      final element = const Padding(
        padding: EdgeInsets.all(8),
        child: Positioned(left: 10, child: SizedBox()),
      ).createElement();

      expect(
        () => element.mount(null, null),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('Positioned'),
              contains('Stack'),
              contains('Padding'),
            ),
          ),
        ),
      );
    });

    test(
      'Positioned connects through intermediate component widgets to ancestor Stack',
      () {
        final host = const Stack(
          textDirection: TextDirection.ltr,
          children: [
            _Pass(
              Positioned(
                left: 25,
                top: 15,
                child: SizedBox(width: 40, height: 40),
              ),
            ),
          ],
        ).createElement();

        host.mount(null, null);
        host.layoutNode.layout(BoxConstraints.tight(const Size(100, 100)));

        final stackNode = host.layoutNode as StackLayoutNode;
        expect(stackNode.children, hasLength(1));
        final childData =
            stackNode.children.first.parentData! as StackParentData;
        expect(childData.left, 25.0);
        expect(childData.top, 15.0);
        expect(childData.offset, const Offset(25, 15));
      },
    );

    test(
      'updating Positioned properties marks Stack layout dirty and updates offsets',
      () {
        final root = const NativeControlRoot(
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [
              Positioned(
                left: 10,
                top: 10,
                child: SizedBox(width: 50, height: 50),
              ),
            ],
          ),
        ).createElement();

        final owner = LayoutOwner();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 200)));

        final stackNode =
            (root.layoutNode as SizedBoxLayoutNode).child! as StackLayoutNode;
        expect(
          (stackNode.children.first.parentData! as StackParentData).offset,
          const Offset(10, 10),
        );

        // Update position: left 10 -> 40, top 10 -> 30
        root.update(
          const NativeControlRoot(
            child: Stack(
              textDirection: TextDirection.ltr,
              children: [
                Positioned(
                  left: 40,
                  top: 30,
                  child: SizedBox(width: 50, height: 50),
                ),
              ],
            ),
          ),
        );

        expect(stackNode.needsLayout, isTrue);
        owner.flushLayout();

        expect(
          (stackNode.children.first.parentData! as StackParentData).offset,
          const Offset(40, 30),
        );
      },
    );

    test(
      'Stack default alignment is AlignmentDirectional.topStart and resolves in LTR and RTL',
      () {
        // 1. In LTR: 50x50 child in 100x100 stack aligns to (0, 0)
        final ltrHost = const Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: [SizedBox(width: 50, height: 50)]),
        ).createElement();
        ltrHost.mount(null, null);
        final stackElement = ltrHost.child! as MultiChildLayoutElement;
        stackElement.layoutNode.layout(
          BoxConstraints.tight(const Size(100, 100)),
        );
        final stackNodeLtr = stackElement.layoutNode as StackLayoutNode;
        expect(
          (stackNodeLtr.children.first.parentData! as StackParentData).offset,
          Offset.zero,
        );

        // 2. In RTL: 50x50 child in 100x100 stack aligns to (50, 0)
        final rtlHost = const Directionality(
          textDirection: TextDirection.rtl,
          child: Stack(children: [SizedBox(width: 50, height: 50)]),
        ).createElement();
        rtlHost.mount(null, null);
        final stackElementRtl = rtlHost.child! as MultiChildLayoutElement;
        stackElementRtl.layoutNode.layout(
          BoxConstraints.tight(const Size(100, 100)),
        );
        final stackNodeRtl = stackElementRtl.layoutNode as StackLayoutNode;
        expect(
          (stackNodeRtl.children.first.parentData! as StackParentData).offset,
          const Offset(50, 0),
        );
      },
    );

    test(
      'Stack explicit textDirection override overrides ambient Directionality',
      () {
        // In RTL Directionality, but Stack has explicit textDirection: TextDirection.ltr
        final host = const Directionality(
          textDirection: TextDirection.rtl,
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [SizedBox(width: 50, height: 50)],
          ),
        ).createElement();
        host.mount(null, null);
        final stackElement = host.child! as MultiChildLayoutElement;
        stackElement.layoutNode.layout(
          BoxConstraints.tight(const Size(100, 100)),
        );
        final stackNode = stackElement.layoutNode as StackLayoutNode;
        expect(
          (stackNode.children.first.parentData! as StackParentData).offset,
          Offset
              .zero, // Aligned to left because textDirection: TextDirection.ltr
        );
      },
    );

    test('partially positioned children use resolved directional alignment', () {
      // In RTL: partially positioned child with only top: 20 should align horizontally to right
      final rtlHost = const Directionality(
        textDirection: TextDirection.rtl,
        child: Stack(
          children: [
            Positioned(top: 20, child: SizedBox(width: 40, height: 40)),
          ],
        ),
      ).createElement();
      rtlHost.mount(null, null);
      final stackElement = rtlHost.child! as MultiChildLayoutElement;
      stackElement.layoutNode.layout(
        BoxConstraints.tight(const Size(100, 100)),
      );
      final stackNode = stackElement.layoutNode as StackLayoutNode;
      final childData = stackNode.children.first.parentData! as StackParentData;
      // In 100 width, 40 width child aligned to right is at x = 60, y = 20
      expect(childData.offset, const Offset(60, 20));
    });

    test(
      'PositionedDirectional retains child Element identity across direction change',
      () {
        const positioned = PositionedDirectional(
          start: 10,
          top: 15,
          child: SizedBox(width: 40, height: 40),
        );

        // 1. Mount in LTR
        final treeLtr = const Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: [positioned]),
        );

        final element = treeLtr.createElement();
        element.mount(null, null);

        final stackElement = element.child! as MultiChildLayoutElement;
        final positionedElement =
            stackElement.children.first as StatelessElement;
        final positionedChildElement =
            positionedElement.child! as ParentDataElement;
        final childBoxElement = positionedChildElement.child!;

        // 2. Update to RTL
        final treeRtl = const Directionality(
          textDirection: TextDirection.rtl,
          child: Stack(children: [positioned]),
        );
        element.update(treeRtl);

        final updatedPositionedElement =
            stackElement.children.first as StatelessElement;
        final updatedPositionedChildElement =
            updatedPositionedElement.child! as ParentDataElement;
        final updatedChildBoxElement = updatedPositionedChildElement.child!;

        // Element identity must be strictly retained
        expect(identical(updatedChildBoxElement, childBoxElement), isTrue);
      },
    );
  });
}
