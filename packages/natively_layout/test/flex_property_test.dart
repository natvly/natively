// FlexLayoutNode property and invariant tests for Natively layout.
//
// Conforms to docs/LAYOUT.md and docs/QUALITY_BAR.md.

import 'dart:math' as math;

import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  group('FlexLayoutNode Invariant & Property Tests', () {
    test(
      'proportional flex factor allocation sums to available free space',
      () {
        final rng = math.Random(42); // Deterministic seed

        for (var iteration = 0; iteration < 50; iteration++) {
          final containerWidth = 200.0 + rng.nextInt(600);
          final containerHeight = 100.0 + rng.nextInt(300);

          final flex = FlexLayoutNode(
            textDirection: TextDirection.ltr,
            direction: Axis.horizontal,
            mainAxisSize: MainAxisSize.max,
          );

          final childCount = 2 + rng.nextInt(6);
          final flexFactors = <int>[];

          for (var i = 0; i < childCount; i++) {
            final isFlex = rng.nextBool();
            if (isFlex) {
              final f = 1 + rng.nextInt(5);
              flexFactors.add(f);
              final child = SizedBoxLayoutNode();
              flex.insertChild(child, i);
              (child.parentData! as FlexParentData).flex = f;
              (child.parentData! as FlexParentData).fit = FlexFit.tight;
            } else {
              final w = 10.0 + rng.nextInt(30);
              final child = SizedBoxLayoutNode(width: w, height: 20);
              flex.insertChild(child, i);
            }
          }

          if (flexFactors.isEmpty) continue;

          final owner = LayoutOwner();
          flex.attach(owner);
          flex.layout(
            BoxConstraints.tight(Size(containerWidth, containerHeight)),
          );

          // Invariant 1: container size satisfies constraints
          expect(flex.size.width, equals(containerWidth));
          expect(flex.size.height, equals(containerHeight));

          // Invariant 2: sum of child widths equals container width
          var totalChildWidth = 0.0;
          for (final child in flex.children) {
            totalChildWidth += child.size.width;
            // Invariant 3: every child size is non-negative and finite
            expect(child.size.width, greaterThanOrEqualTo(0.0));
            expect(child.size.width.isFinite, isTrue);
            expect(child.size.height.isFinite, isTrue);

            // Invariant 4: child offsets are finite
            final offset = (child.parentData! as BoxParentData).offset;
            expect(offset.dx.isFinite, isTrue);
            expect(offset.dy.isFinite, isTrue);
          }

          expect(totalChildWidth, closeTo(containerWidth, 0.001));
        }
      },
    );

    test(
      'deterministic repeatability: identical inputs produce identical geometry',
      () {
        FlexLayoutNode buildNode() {
          final node = FlexLayoutNode(
            textDirection: TextDirection.ltr,
            direction: Axis.vertical,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.center,
          );
          final c1 = SizedBoxLayoutNode(width: 80, height: 40);
          final c2 = SizedBoxLayoutNode(width: 120, height: 60);
          final c3 = SizedBoxLayoutNode(width: 60, height: 30);
          node.insertChild(c1, 0);
          node.insertChild(c2, 1);
          node.insertChild(c3, 2);
          (c2.parentData! as FlexParentData).flex = 2;
          (c2.parentData! as FlexParentData).fit = FlexFit.tight;
          return node;
        }

        final node1 = buildNode();
        final node2 = buildNode();

        final owner1 = LayoutOwner();
        final owner2 = LayoutOwner();

        node1.attach(owner1);
        node2.attach(owner2);

        const constraints = BoxConstraints(
          minWidth: 50,
          maxWidth: 200,
          minHeight: 100,
          maxHeight: 400,
        );

        node1.layout(constraints);
        node2.layout(constraints);

        expect(node1.size, equals(node2.size));
        for (var i = 0; i < 3; i++) {
          expect(node1.children[i].size, equals(node2.children[i].size));
          final o1 = (node1.children[i].parentData! as BoxParentData).offset;
          final o2 = (node2.children[i].parentData! as BoxParentData).offset;
          expect(o1, equals(o2));
        }
      },
    );
  });
}
