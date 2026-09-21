// Tests for directional widgets and their resolution against Directionality.
//
// Conforms to docs/LAYOUT.md, docs/NODE_MODEL.md, and Flutter 3.47.2 baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';

import 'package:test/test.dart';

void main() {
  group('Directional layout resolution', () {
    test(
      'Padding resolves EdgeInsetsDirectional start/end according to ambient Directionality',
      () {
        final scheduler = DeterministicScheduler();

        const paddingWidget = Padding(
          padding: EdgeInsetsDirectional.only(start: 20, end: 10),
          child: SizedBox(width: 50, height: 50),
        );

        // 1. Mount in LTR
        final tree1 = const Directionality(
          textDirection: TextDirection.ltr,
          child: paddingWidget,
        );

        final element = tree1.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        final paddingElement = element.child! as SingleChildLayoutElement;
        final layoutNode = paddingElement.layoutNode as PaddingLayoutNode;

        expect(layoutNode.padding.left, equals(20));
        expect(layoutNode.padding.right, equals(10));

        // 2. Switch to RTL
        final tree2 = const Directionality(
          textDirection: TextDirection.rtl,
          child: paddingWidget,
        );
        element.update(tree2);
        scheduler.flush();

        // In RTL: start -> right (20), end -> left (10)
        expect(layoutNode.padding.left, equals(10));
        expect(layoutNode.padding.right, equals(20));
      },
    );

    test(
      'Align resolves AlignmentDirectional according to ambient Directionality',
      () {
        final scheduler = DeterministicScheduler();

        const alignWidget = Align(
          alignment: AlignmentDirectional.centerStart,
          child: SizedBox(width: 50, height: 50),
        );

        // 1. Mount in LTR
        final tree1 = const Directionality(
          textDirection: TextDirection.ltr,
          child: alignWidget,
        );

        final element = tree1.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        final alignElement = element.child! as SingleChildLayoutElement;
        final layoutNode = alignElement.layoutNode as AlignLayoutNode;

        // In LTR: centerStart is (-1.0, 0.0) -> centerLeft
        expect(layoutNode.alignment.x, equals(-1.0));
        expect(layoutNode.alignment.y, equals(0.0));

        // 2. Switch to RTL
        final tree2 = const Directionality(
          textDirection: TextDirection.rtl,
          child: alignWidget,
        );
        element.update(tree2);
        scheduler.flush();

        // In RTL: centerStart is (1.0, 0.0) -> centerRight
        expect(layoutNode.alignment.x, equals(1.0));
        expect(layoutNode.alignment.y, equals(0.0));
      },
    );

    test(
      'Stack resolves AlignmentDirectional according to ambient Directionality',
      () {
        final scheduler = DeterministicScheduler();

        const stackWidget = Stack(
          alignment: AlignmentDirectional.topStart,
          children: [SizedBox(width: 50, height: 50)],
        );

        // 1. Mount in LTR
        final tree1 = const Directionality(
          textDirection: TextDirection.ltr,
          child: stackWidget,
        );

        final element = tree1.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        final stackElement = element.child! as MultiChildLayoutElement;
        final layoutNode = stackElement.layoutNode as StackLayoutNode;

        // In LTR: topStart -> topLeft (-1.0, -1.0)
        expect(layoutNode.alignment.x, equals(-1.0));
        expect(layoutNode.alignment.y, equals(-1.0));

        // 2. Switch to RTL
        final tree2 = const Directionality(
          textDirection: TextDirection.rtl,
          child: stackWidget,
        );
        element.update(tree2);
        scheduler.flush();

        // In RTL: topStart -> topRight (1.0, -1.0)
        expect(layoutNode.alignment.x, equals(1.0));
        expect(layoutNode.alignment.y, equals(-1.0));
      },
    );

    test(
      'PositionedDirectional resolves start/end into StackParentData and updates on direction flip',
      () {
        final scheduler = DeterministicScheduler();

        const positionedWidget = PositionedDirectional(
          start: 15,
          top: 25,
          width: 100,
          height: 60,
          child: SizedBox(width: 100, height: 60),
        );

        final stack = const Stack(children: [positionedWidget]);

        // 1. Mount in LTR
        final tree1 = Directionality(
          textDirection: TextDirection.ltr,
          child: stack,
        );

        final element = tree1.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        final stackElement = element.child! as MultiChildLayoutElement;
        final stackNode = stackElement.layoutNode as StackLayoutNode;
        expect(stackNode.children.length, equals(1));

        final childNode = stackNode.children.first;
        final parentData = childNode.parentData! as StackParentData;

        // In LTR: left = start (15), right = null
        expect(parentData.left, equals(15));
        expect(parentData.right, isNull);
        expect(parentData.top, equals(25));
        expect(parentData.width, equals(100));
        expect(parentData.height, equals(60));

        // Layout stack
        stackNode.layout(BoxConstraints.tight(const Size(300, 300)));
        expect(parentData.offset.dx, equals(15));
        expect(parentData.offset.dy, equals(25));

        // 2. Switch to RTL
        final tree2 = Directionality(
          textDirection: TextDirection.rtl,
          child: stack,
        );
        element.update(tree2);
        scheduler.flush();

        // In RTL: left = null, right = start (15)
        expect(parentData.left, isNull);
        expect(parentData.right, equals(15));
        expect(parentData.top, equals(25));

        // Re-layout stack
        stackNode.layout(BoxConstraints.tight(const Size(300, 300)));
        // width = 300, child width = 100, right = 15 -> dx = 300 - 15 - 100 = 185
        expect(parentData.offset.dx, equals(185));
        expect(parentData.offset.dy, equals(25));
      },
    );

    test(
      'PositionedDirectional preserves child Element identity across direction change',
      () {
        final scheduler = DeterministicScheduler();

        const childBox = SizedBox(width: 50, height: 50);
        const positioned = PositionedDirectional(start: 10, child: childBox);

        final tree1 = const Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: [positioned]),
        );

        final element = tree1.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        final stackElement = element.child! as MultiChildLayoutElement;
        final positionedElement =
            stackElement.children.first as StatelessElement;
        final positionedChildElement =
            positionedElement.child! as ParentDataElement;
        final childBoxElement = positionedChildElement.child!;

        // Change Directionality
        final tree2 = const Directionality(
          textDirection: TextDirection.rtl,
          child: Stack(children: [positioned]),
        );
        element.update(tree2);
        scheduler.flush();

        final updatedPositionedElement =
            stackElement.children.first as StatelessElement;
        final updatedPositionedChildElement =
            updatedPositionedElement.child! as ParentDataElement;
        final updatedChildBoxElement = updatedPositionedChildElement.child!;

        // Child Element identity is preserved! No recreations!
        expect(identical(updatedChildBoxElement, childBoxElement), isTrue);
      },
    );
  });
}
