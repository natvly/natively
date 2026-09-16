// StackLayoutNode unit tests for Natively layout.
//
// Authoritative specification: docs/LAYOUT.md and Flutter 3.47.2 compatibility baseline.

import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  group('StackLayoutNode Pure Layout', () {
    test(
      'empty Stack under bounded constraints sizes to biggest allowed size',
      () {
        final stack = StackLayoutNode();
        stack.layout(
          const BoxConstraints(
            minWidth: 50,
            maxWidth: 200,
            minHeight: 40,
            maxHeight: 150,
          ),
        );
        expect(stack.size, const Size(200, 150));
      },
    );

    test(
      'empty Stack uses constraints.smallest when constraints.biggest is not finite',
      () {
        final stack = StackLayoutNode();
        stack.layout(
          const BoxConstraints(
            minWidth: 30,
            maxWidth: double.infinity,
            minHeight: 20,
            maxHeight: 100,
          ),
        );
        expect(stack.size, const Size(30, 20));
      },
    );

    test(
      'single non-positioned child shrink-wraps under loose constraints',
      () {
        final stack = StackLayoutNode();
        final child = SizedBoxLayoutNode(width: 80, height: 60);
        stack.addChild(child);

        stack.layout(const BoxConstraints(maxWidth: 300, maxHeight: 300));
        expect(stack.size, const Size(80, 60));
        expect((child.parentData! as StackParentData).offset, Offset.zero);
      },
    );

    test(
      'multiple non-positioned children sizes to maximum bounding dimensions',
      () {
        final stack = StackLayoutNode();
        final child1 = SizedBoxLayoutNode(width: 120, height: 40);
        final child2 = SizedBoxLayoutNode(width: 50, height: 100);
        stack.addChild(child1);
        stack.addChild(child2);

        stack.layout(const BoxConstraints(maxWidth: 300, maxHeight: 300));
        expect(stack.size, const Size(120, 100));
      },
    );

    test(
      'StackFit.loose passes loosened constraints to non-positioned children',
      () {
        final stack = StackLayoutNode(fit: StackFit.loose);
        final child = SizedBoxLayoutNode(width: 50, height: 50);
        stack.addChild(child);

        stack.layout(
          const BoxConstraints(
            minWidth: 100,
            maxWidth: 200,
            minHeight: 100,
            maxHeight: 200,
          ),
        );
        expect(
          child.constraints,
          const BoxConstraints(
            minWidth: 0,
            maxWidth: 200,
            minHeight: 0,
            maxHeight: 200,
          ),
        );
        expect(
          stack.size,
          const Size(100, 100),
        ); // Clamped by incoming minWidth/minHeight
      },
    );

    test(
      'StackFit.expand forces non-positioned children to expand to maximum constraints',
      () {
        final stack = StackLayoutNode(fit: StackFit.expand);
        final child = SizedBoxLayoutNode(width: 50, height: 50);
        stack.addChild(child);

        stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 150));
        expect(child.constraints, BoxConstraints.tight(const Size(200, 150)));
        expect(stack.size, const Size(200, 150));
      },
    );

    test(
      'StackFit.passthrough passes incoming constraints directly to non-positioned children',
      () {
        final stack = StackLayoutNode(fit: StackFit.passthrough);
        final child = SizedBoxLayoutNode(width: 50, height: 50);
        stack.addChild(child);

        const incoming = BoxConstraints(
          minWidth: 100,
          maxWidth: 200,
          minHeight: 80,
          maxHeight: 160,
        );
        stack.layout(incoming);
        expect(child.constraints, incoming);
        expect(stack.size, const Size(100, 80));
      },
    );

    test(
      'all 9 absolute alignments position non-positioned children correctly',
      () {
        const alignments = [
          (Alignment.topLeft, 0.0, 0.0),
          (Alignment.topCenter, 50.0, 0.0),
          (Alignment.topRight, 100.0, 0.0),
          (Alignment.centerLeft, 0.0, 50.0),
          (Alignment.center, 50.0, 50.0),
          (Alignment.centerRight, 100.0, 50.0),
          (Alignment.bottomLeft, 0.0, 100.0),
          (Alignment.bottomCenter, 50.0, 100.0),
          (Alignment.bottomRight, 100.0, 100.0),
        ];

        for (final (alignment, expectedX, expectedY) in alignments) {
          final stack = StackLayoutNode(alignment: alignment);
          final base = SizedBoxLayoutNode(width: 200, height: 200);
          final child = SizedBoxLayoutNode(width: 100, height: 100);
          stack.addChild(base);
          stack.addChild(child);

          stack.layout(const BoxConstraints(maxWidth: 300, maxHeight: 300));
          final offset = (child.parentData! as StackParentData).offset;
          expect(
            offset.dx,
            closeTo(expectedX, 0.001),
            reason: 'Alignment $alignment X failed',
          );
          expect(
            offset.dy,
            closeTo(expectedY, 0.001),
            reason: 'Alignment $alignment Y failed',
          );
        }
      },
    );

    test(
      'positioned child with left and right anchors derives width and centers vertically',
      () {
        final stack = StackLayoutNode(alignment: Alignment.center);
        final base = SizedBoxLayoutNode(width: 200, height: 200);
        final positioned = SizedBoxLayoutNode(height: 60);
        final parentData = StackParentData()
          ..left = 20
          ..right = 40;
        positioned.parentData = parentData;

        stack.addChild(base);
        stack.addChild(positioned);

        stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200));
        expect(positioned.size.width, 140); // 200 - 20 - 40
        expect(positioned.size.height, 60);
        expect(
          (positioned.parentData! as StackParentData).offset,
          const Offset(20, 70),
        ); // (200 - 60)/2 = 70
      },
    );

    test(
      'positioned child with top and bottom anchors derives height and centers horizontally',
      () {
        final stack = StackLayoutNode(alignment: Alignment.center);
        final base = SizedBoxLayoutNode(width: 200, height: 200);
        final positioned = SizedBoxLayoutNode(width: 80);
        final parentData = StackParentData()
          ..top = 30
          ..bottom = 50;
        positioned.parentData = parentData;

        stack.addChild(base);
        stack.addChild(positioned);

        stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200));
        expect(positioned.size.width, 80);
        expect(positioned.size.height, 120); // 200 - 30 - 50
        expect(
          (positioned.parentData! as StackParentData).offset,
          const Offset(60, 30),
        ); // (200 - 80)/2 = 60
      },
    );

    test(
      'positioned child with left and width anchors sets exact width and left offset',
      () {
        final stack = StackLayoutNode();
        final base = SizedBoxLayoutNode(width: 200, height: 200);
        final positioned = SizedBoxLayoutNode(height: 50);
        final parentData = StackParentData()
          ..left = 15
          ..width = 110;
        positioned.parentData = parentData;

        stack.addChild(base);
        stack.addChild(positioned);

        stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200));
        expect(positioned.size.width, 110);
        expect(
          (positioned.parentData! as StackParentData).offset,
          const Offset(15, 0),
        );
      },
    );

    test(
      'positioned child with right and width anchors calculates left offset correctly',
      () {
        final stack = StackLayoutNode();
        final base = SizedBoxLayoutNode(width: 200, height: 200);
        final positioned = SizedBoxLayoutNode(height: 50);
        final parentData = StackParentData()
          ..right = 25
          ..width = 90;
        positioned.parentData = parentData;

        stack.addChild(base);
        stack.addChild(positioned);

        stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200));
        expect(positioned.size.width, 90);
        expect(
          (positioned.parentData! as StackParentData).offset,
          const Offset(85, 0),
        ); // 200 - 25 - 90 = 85
      },
    );

    test(
      'positioned child with top and height anchors sets exact height and top offset',
      () {
        final stack = StackLayoutNode();
        final base = SizedBoxLayoutNode(width: 200, height: 200);
        final positioned = SizedBoxLayoutNode(width: 70);
        final parentData = StackParentData()
          ..top = 20
          ..height = 80;
        positioned.parentData = parentData;

        stack.addChild(base);
        stack.addChild(positioned);

        stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200));
        expect(positioned.size.height, 80);
        expect(
          (positioned.parentData! as StackParentData).offset,
          const Offset(0, 20),
        );
      },
    );

    test(
      'positioned child with bottom and height anchors calculates top offset correctly',
      () {
        final stack = StackLayoutNode();
        final base = SizedBoxLayoutNode(width: 200, height: 200);
        final positioned = SizedBoxLayoutNode(width: 70);
        final parentData = StackParentData()
          ..bottom = 35
          ..height = 65;
        positioned.parentData = parentData;

        stack.addChild(base);
        stack.addChild(positioned);

        stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200));
        expect(positioned.size.height, 65);
        expect(
          (positioned.parentData! as StackParentData).offset,
          const Offset(0, 100),
        ); // 200 - 35 - 65 = 100
      },
    );

    test('single left/top anchors leave measurement axes unbounded', () {
      final stack = StackLayoutNode();
      final base = SizedBoxLayoutNode(width: 200, height: 200);
      final positioned = SizedBoxLayoutNode(width: 500, height: 300);
      positioned.parentData = StackParentData()
        ..left = 15
        ..top = 25;

      stack.addChild(base);
      stack.addChild(positioned);
      stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200));

      expect(
        positioned.constraints,
        const BoxConstraints(),
        reason:
            'A single edge positions the child but must not cap its natural size.',
      );
      expect(positioned.size, const Size(500, 300));
      expect(
        (positioned.parentData! as StackParentData).offset,
        const Offset(15, 25),
      );
    });

    test('single right/bottom anchors leave measurement axes unbounded', () {
      final stack = StackLayoutNode();
      final base = SizedBoxLayoutNode(width: 200, height: 200);
      final positioned = SizedBoxLayoutNode(width: 250, height: 220);
      positioned.parentData = StackParentData()
        ..right = 10
        ..bottom = 20;

      stack.addChild(base);
      stack.addChild(positioned);
      stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200));

      expect(positioned.constraints, const BoxConstraints());
      expect(positioned.size, const Size(250, 220));
      expect(
        (positioned.parentData! as StackParentData).offset,
        const Offset(-60, -40),
      );
    });

    test(
      'conflicting horizontal constraints (left + right + width) throws ArgumentError',
      () {
        final stack = StackLayoutNode();
        final base = SizedBoxLayoutNode(width: 200, height: 200);
        final positioned = SizedBoxLayoutNode();
        final parentData = StackParentData()
          ..left = 10
          ..right = 10
          ..width = 50;
        positioned.parentData = parentData;

        stack.addChild(base);
        stack.addChild(positioned);

        expect(
          () =>
              stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200)),
          throwsArgumentError,
        );
      },
    );

    test(
      'conflicting vertical constraints (top + bottom + height) throws ArgumentError',
      () {
        final stack = StackLayoutNode();
        final base = SizedBoxLayoutNode(width: 200, height: 200);
        final positioned = SizedBoxLayoutNode();
        final parentData = StackParentData()
          ..top = 10
          ..bottom = 10
          ..height = 50;
        positioned.parentData = parentData;

        stack.addChild(base);
        stack.addChild(positioned);

        expect(
          () =>
              stack.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200)),
          throwsArgumentError,
        );
      },
    );

    test(
      'only-positioned children sizes to constraints.biggest and lays out children',
      () {
        final stack = StackLayoutNode();
        final positioned = SizedBoxLayoutNode(width: 40, height: 40);
        positioned.parentData = StackParentData()
          ..left = 10
          ..top = 15;
        stack.addChild(positioned);

        stack.layout(
          const BoxConstraints(
            minWidth: 100,
            maxWidth: 250,
            minHeight: 80,
            maxHeight: 200,
          ),
        );
        expect(stack.size, const Size(250, 200));
        expect(
          (positioned.parentData! as StackParentData).offset,
          const Offset(10, 15),
        );
      },
    );

    test(
      'overflowing positioned child computes exact deterministic coordinates without clamping',
      () {
        final stack = StackLayoutNode();
        final base = SizedBoxLayoutNode(width: 100, height: 100);
        final overflowing = SizedBoxLayoutNode(width: 50, height: 50);
        overflowing.parentData = StackParentData()
          ..left = 150
          ..top = -20;
        stack.addChild(base);
        stack.addChild(overflowing);

        stack.layout(const BoxConstraints(maxWidth: 100, maxHeight: 100));
        expect(stack.size, const Size(100, 100));
        expect(overflowing.size, const Size(50, 50));
        expect(overflowing.constraints, const BoxConstraints());
        expect(
          (overflowing.parentData! as StackParentData).offset,
          const Offset(150, -20),
        );
      },
    );
  });
}
