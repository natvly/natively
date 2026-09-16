// StackLayoutNode property and invariant tests for Natively layout.
//
// Authoritative specification: docs/LAYOUT.md and docs/QUALITY_BAR.md.

import 'dart:math' as math;

import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  group('StackLayoutNode Invariant & Property Tests', () {
    test('geometric invariants hold across 100 randomized valid Stack trees', () {
      final rng = math.Random(1337);

      for (var iteration = 0; iteration < 100; iteration++) {
        final minW = 50.0 + rng.nextInt(50);
        final maxW = minW + 50.0 + rng.nextInt(200);
        final minH = 50.0 + rng.nextInt(50);
        final maxH = minH + 50.0 + rng.nextInt(200);
        final incoming = BoxConstraints(
          minWidth: minW,
          maxWidth: maxW,
          minHeight: minH,
          maxHeight: maxH,
        );

        final stack = StackLayoutNode(
          alignment: Alignment(
            rng.nextDouble() * 2 - 1,
            rng.nextDouble() * 2 - 1,
          ),
          fit: StackFit.values[rng.nextInt(StackFit.values.length)],
        );

        final childCount = 1 + rng.nextInt(8);
        for (var i = 0; i < childCount; i++) {
          final isPositioned = rng.nextBool();
          final w = 10.0 + rng.nextInt(100);
          final h = 10.0 + rng.nextInt(100);
          final child = SizedBoxLayoutNode(width: w, height: h);
          stack.addChild(child);

          if (isPositioned) {
            final pd = child.parentData! as StackParentData;
            final mode = rng.nextInt(5);
            switch (mode) {
              case 0: // left + right
                pd.left = 5.0 + rng.nextInt(20);
                pd.right = 5.0 + rng.nextInt(20);
              case 1: // left + width
                pd.left = 5.0 + rng.nextInt(20);
                pd.width = 20.0 + rng.nextInt(60);
              case 2: // top + bottom
                pd.top = 5.0 + rng.nextInt(20);
                pd.bottom = 5.0 + rng.nextInt(20);
              case 3: // top + height
                pd.top = 5.0 + rng.nextInt(20);
                pd.height = 20.0 + rng.nextInt(60);
              case 4: // fully positioned
                pd.left = 5.0 + rng.nextInt(20);
                pd.right = 5.0 + rng.nextInt(20);
                pd.top = 5.0 + rng.nextInt(20);
                pd.bottom = 5.0 + rng.nextInt(20);
            }
          }
        }

        final owner = LayoutOwner();
        stack.attach(owner);
        stack.layout(incoming);

        // Invariant 1: Stack size satisfies incoming constraints
        expect(stack.size.width, greaterThanOrEqualTo(incoming.minWidth));
        expect(stack.size.width, lessThanOrEqualTo(incoming.maxWidth));
        expect(stack.size.height, greaterThanOrEqualTo(incoming.minHeight));
        expect(stack.size.height, lessThanOrEqualTo(incoming.maxHeight));

        // Invariant 2: Every child has non-negative finite size and finite offset
        for (final child in stack.children) {
          expect(child.size.width, greaterThanOrEqualTo(0.0));
          expect(child.size.width.isFinite, isTrue);
          expect(child.size.height, greaterThanOrEqualTo(0.0));
          expect(child.size.height.isFinite, isTrue);

          final offset = (child.parentData! as StackParentData).offset;
          expect(offset.dx.isFinite, isTrue);
          expect(offset.dy.isFinite, isTrue);

          final pd = child.parentData! as StackParentData;
          // Invariant 3: Constraint derivation equations hold exactly
          if (pd.left != null && pd.right != null) {
            final expectedWidth = math.max(
              0.0,
              stack.size.width - pd.right! - pd.left!,
            );
            expect(child.size.width, closeTo(expectedWidth, 0.001));
            expect(offset.dx, closeTo(pd.left!, 0.001));
          } else if (pd.left != null && pd.width != null) {
            expect(child.size.width, closeTo(pd.width!, 0.001));
            expect(offset.dx, closeTo(pd.left!, 0.001));
          } else if (pd.right != null && pd.width != null) {
            expect(child.size.width, closeTo(pd.width!, 0.001));
            expect(
              offset.dx,
              closeTo(stack.size.width - pd.right! - pd.width!, 0.001),
            );
          }

          if (pd.top != null && pd.bottom != null) {
            final expectedHeight = math.max(
              0.0,
              stack.size.height - pd.bottom! - pd.top!,
            );
            expect(child.size.height, closeTo(expectedHeight, 0.001));
            expect(offset.dy, closeTo(pd.top!, 0.001));
          } else if (pd.top != null && pd.height != null) {
            expect(child.size.height, closeTo(pd.height!, 0.001));
            expect(offset.dy, closeTo(pd.top!, 0.001));
          } else if (pd.bottom != null && pd.height != null) {
            expect(child.size.height, closeTo(pd.height!, 0.001));
            expect(
              offset.dy,
              closeTo(stack.size.height - pd.bottom! - pd.height!, 0.001),
            );
          }
        }
      }
    });

    test(
      'deterministic repeatability: identical inputs produce bit-identical geometry',
      () {
        StackLayoutNode buildTree() {
          final stack = StackLayoutNode(
            alignment: Alignment.center,
            fit: StackFit.loose,
          );
          final c1 = SizedBoxLayoutNode(width: 100, height: 80);
          final c2 = SizedBoxLayoutNode(height: 50);
          c2.parentData = StackParentData()
            ..left = 10
            ..width = 80;
          final c3 = SizedBoxLayoutNode(width: 60);
          c3.parentData = StackParentData()
            ..top = 15
            ..bottom = 25;
          stack.addChild(c1);
          stack.addChild(c2);
          stack.addChild(c3);
          return stack;
        }

        final treeA = buildTree();
        final treeB = buildTree();

        const constraints = BoxConstraints(
          minWidth: 50,
          maxWidth: 300,
          minHeight: 40,
          maxHeight: 300,
        );
        treeA.layout(constraints);
        treeB.layout(constraints);

        expect(treeA.size, equals(treeB.size));
        for (var i = 0; i < treeA.childCount; i++) {
          expect(treeA.children[i].size, equals(treeB.children[i].size));
          expect(
            (treeA.children[i].parentData! as StackParentData).offset,
            equals((treeB.children[i].parentData! as StackParentData).offset),
          );
        }
      },
    );
  });
}
