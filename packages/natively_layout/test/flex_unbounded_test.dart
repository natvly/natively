// FlexLayoutNode unbounded constraint error tests for Natively layout.
//
// Conforms to docs/LAYOUT.md and Flutter 3.47.2 compatibility baseline.

import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  group('FlexLayoutNode Unbounded Constraints', () {
    for (final axis in Axis.values) {
      test('$axis stretch rejects an unbounded cross axis', () {
        final node = FlexLayoutNode(
          textDirection: TextDirection.ltr,
          direction: axis,
          crossAxisAlignment: CrossAxisAlignment.stretch,
        )..addChild(SizedBoxLayoutNode(width: 20, height: 30));
        expect(
          () => node.layout(
            axis == Axis.horizontal
                ? const BoxConstraints(maxWidth: 100)
                : const BoxConstraints(maxHeight: 100),
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              contains('bounded cross axis'),
            ),
          ),
        );
      });
      for (final mainSize in MainAxisSize.values) {
        for (final fit in FlexFit.values) {
          test('$axis unbounded $mainSize with $fit', () {
            final node = FlexLayoutNode(
              textDirection: TextDirection.ltr,
              direction: axis,
              mainAxisSize: mainSize,
              spacing: 7,
            );
            final fixed = SizedBoxLayoutNode(width: 20, height: 30);
            final flexible = SizedBoxLayoutNode(width: 40, height: 50);
            node.setChildren([fixed, flexible]);
            final data = flexible.parentData! as FlexParentData;
            data.flex = 2;
            data.fit = fit;
            final constraints = axis == Axis.horizontal
                ? const BoxConstraints(maxHeight: 100)
                : const BoxConstraints(maxWidth: 100);
            if (mainSize == MainAxisSize.max || fit == FlexFit.tight) {
              expect(() => node.layout(constraints), throwsStateError);
            } else {
              node.layout(constraints);
              expect(flexible.size, const Size(40, 50));
              expect(
                node.size,
                axis == Axis.horizontal
                    ? const Size(67, 50)
                    : const Size(40, 87),
              );
              expect(
                axis == Axis.horizontal
                    ? flexible.constraints!.maxWidth
                    : flexible.constraints!.maxHeight,
                double.infinity,
              );
            }
          });
        }
      }
    }
    test(
      'Column with flex child under unbounded maxHeight throws StateError',
      () {
        final column = FlexLayoutNode(
          textDirection: TextDirection.ltr,
          direction: Axis.vertical,
          mainAxisSize: MainAxisSize.max,
        );
        final child = SizedBoxLayoutNode();
        column.insertChild(child, 0);

        (child.parentData! as FlexParentData).flex = 1;
        (child.parentData! as FlexParentData).fit = FlexFit.tight;

        final owner = LayoutOwner();
        column.attach(owner);

        expect(
          () => column.layout(
            const BoxConstraints(maxWidth: 200, maxHeight: double.infinity),
          ),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains('unbounded main-axis constraint'),
                contains('vertical'),
                contains('Flexible or Expanded with flex > 0'),
              ),
            ),
          ),
        );
      },
    );

    test('Row with flex child under unbounded maxWidth throws StateError', () {
      final row = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
        mainAxisSize: MainAxisSize.max,
      );
      final child = SizedBoxLayoutNode();
      row.insertChild(child, 0);

      (child.parentData! as FlexParentData).flex = 1;
      (child.parentData! as FlexParentData).fit = FlexFit.tight;

      final owner = LayoutOwner();
      row.attach(owner);

      expect(
        () => row.layout(
          const BoxConstraints(maxWidth: double.infinity, maxHeight: 200),
        ),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            allOf(
              contains('unbounded main-axis constraint'),
              contains('horizontal'),
              contains('Flexible or Expanded with flex > 0'),
            ),
          ),
        ),
      );
    });

    test(
      'Row with only non-flex children under unbounded maxWidth succeeds',
      () {
        final row = FlexLayoutNode(
          textDirection: TextDirection.ltr,
          direction: Axis.horizontal,
          mainAxisSize: MainAxisSize.max,
        );
        final c1 = SizedBoxLayoutNode(width: 50, height: 30);
        final c2 = SizedBoxLayoutNode(width: 70, height: 40);
        row.insertChild(c1, 0);
        row.insertChild(c2, 1);

        final owner = LayoutOwner();
        row.attach(owner);
        row.layout(
          const BoxConstraints(maxWidth: double.infinity, maxHeight: 100),
        );

        expect(row.size, const Size(120, 40));
        expect((c1.parentData! as BoxParentData).offset, const Offset(0, 5));
        expect((c2.parentData! as BoxParentData).offset, const Offset(50, 0));
      },
    );

    test(
      'Column with only non-flex children under unbounded maxHeight succeeds',
      () {
        final column = FlexLayoutNode(
          textDirection: TextDirection.ltr,
          direction: Axis.vertical,
          mainAxisSize: MainAxisSize.max,
        );
        final c1 = SizedBoxLayoutNode(width: 50, height: 30);
        final c2 = SizedBoxLayoutNode(width: 70, height: 40);
        column.insertChild(c1, 0);
        column.insertChild(c2, 1);

        final owner = LayoutOwner();
        column.attach(owner);
        column.layout(
          const BoxConstraints(maxWidth: 100, maxHeight: double.infinity),
        );

        expect(column.size, const Size(70, 70));
        expect((c1.parentData! as BoxParentData).offset, const Offset(10, 0));
        expect((c2.parentData! as BoxParentData).offset, const Offset(0, 30));
      },
    );
  });
}
