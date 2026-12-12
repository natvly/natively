// FlexLayoutNode unit tests for Natively layout.
//
// Conforms to docs/LAYOUT.md and Flutter 3.47.2 compatibility baseline.

import 'dart:async';

import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  group('FlexLayoutNode', () {
    for (final axis in Axis.values) {
      for (final stretch in [false, true]) {
        test('$axis non-flex main axis is unbounded, stretch=$stretch', () {
          final node = FlexLayoutNode(
            textDirection: TextDirection.ltr,
            direction: axis,
            crossAxisAlignment: stretch
                ? CrossAxisAlignment.stretch
                : CrossAxisAlignment.center,
          );
          final child = SizedBoxLayoutNode(width: 400, height: 400);
          node.addChild(child);
          node.layout(const BoxConstraints(maxWidth: 100, maxHeight: 80));
          expect(
            child.constraints,
            axis == Axis.horizontal
                ? BoxConstraints(minHeight: stretch ? 80 : 0, maxHeight: 80)
                : BoxConstraints(minWidth: stretch ? 100 : 0, maxWidth: 100),
          );
          expect(
            child.size,
            axis == Axis.horizontal
                ? const Size(400, 80)
                : const Size(100, 400),
          );
        });
      }
    }
    test('finite Row overflow is diagnosed without throwing', () {
      final flex = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
      );
      flex.addChild(SizedBoxLayoutNode(width: 80, height: 20));
      flex.addChild(SizedBoxLayoutNode(width: 70, height: 20));

      final debugMessages = <String>[];
      runZoned<void>(
        () => flex.layout(BoxConstraints.tight(const Size(100, 40))),
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) {
            debugMessages.add(line);
          },
        ),
      );

      expect(flex.hasOverflow, isTrue);
      expect(flex.overflowDiagnostic, isNotNull);
      expect(flex.overflowDiagnostic!.axis, Axis.horizontal);
      expect(flex.overflowDiagnostic!.edge, FlexOverflowEdge.right);
      expect(flex.overflowDiagnostic!.overflow, 50.0);
      expect(flex.overflowDiagnostic!.availableMainAxisExtent, 100.0);
      expect(flex.overflowDiagnostic!.requiredMainAxisExtent, 150.0);
      expect(debugMessages, hasLength(1));
      expect(debugMessages.single, startsWith('[Natively.Layout] '));
      expect(
        debugMessages.single,
        contains('overflowed by 50.0 logical pixels on the right'),
      );
      expect(debugMessages.single, contains('available width'));
    });

    test('finite Column overflow reports vertical fitting guidance', () {
      final flex = FlexLayoutNode(direction: Axis.vertical);
      flex.addChild(SizedBoxLayoutNode(width: 20, height: 80));
      flex.addChild(SizedBoxLayoutNode(width: 20, height: 70));

      final debugMessages = <String>[];
      runZoned<void>(
        () => flex.layout(BoxConstraints.tight(const Size(40, 100))),
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => debugMessages.add(line),
        ),
      );

      expect(flex.size, const Size(40, 100));
      expect(flex.overflowDiagnostic!.overflow, 50);
      expect(debugMessages.single, contains('available=100.0, required=150.0'));
      expect(debugMessages.single, contains('available height'));
      expect(debugMessages.single, isNot(contains('Row')));
    });

    test('Scaffold bar overflow identifies its measured slots', () {
      final scaffold = MultiChildLayoutNode.measuredSlots(
        configureBody: (_, _, _, _, _) => (false, 0),
      );
      final body = SizedBoxLayoutNode();
      scaffold.addChild(body);
      scaffold.addChild(SizedBoxLayoutNode(height: 70));
      scaffold.addChild(SizedBoxLayoutNode(height: 65));

      final debugMessages = <String>[];
      runZoned<void>(
        () => scaffold.layout(BoxConstraints.tight(const Size(200, 100))),
        zoneSpecification: ZoneSpecification(
          print: (self, parent, zone, line) => debugMessages.add(line),
        ),
      );

      expect(body.size, const Size(200, 0));
      expect(debugMessages.single, contains('Scaffold'));
      expect(debugMessages.single, contains('bars'));
      expect(debugMessages.single, contains('available=100.0, required=135.0'));
      expect(debugMessages.single, isNot(contains('Flex')));
    });

    test(
      'overflow edge follows RTL/up direction and clears after relayout',
      () {
        final horizontal = FlexLayoutNode(
          textDirection: TextDirection.rtl,
          direction: Axis.horizontal,
        );
        final first = SizedBoxLayoutNode(width: 80, height: 20);
        final second = SizedBoxLayoutNode(width: 70, height: 20);
        horizontal.addChild(first);
        horizontal.addChild(second);
        final owner = LayoutOwner();
        horizontal.attach(owner);
        horizontal.layout(BoxConstraints.tight(const Size(100, 40)));

        expect(horizontal.overflowDiagnostic!.edge, FlexOverflowEdge.left);

        first.width = 30;
        second.width = 30;
        owner.flushLayout();
        expect(horizontal.hasOverflow, isFalse);
        expect(horizontal.overflowDiagnostic, isNull);

        final vertical = FlexLayoutNode(
          textDirection: TextDirection.ltr,
          direction: Axis.vertical,
          verticalDirection: VerticalDirection.up,
        );
        vertical.addChild(SizedBoxLayoutNode(width: 20, height: 80));
        vertical.addChild(SizedBoxLayoutNode(width: 20, height: 70));
        vertical.layout(BoxConstraints.tight(const Size(40, 100)));

        expect(vertical.overflowDiagnostic!.edge, FlexOverflowEdge.top);
        expect(vertical.overflowDiagnostic!.overflow, 50.0);
      },
    );

    test('child view stays live and rejects external mutations', () {
      final flex = FlexLayoutNode(textDirection: TextDirection.ltr);
      final view = flex.children;
      final first = SizedBoxLayoutNode(width: 10, height: 10);
      final second = SizedBoxLayoutNode(width: 20, height: 20);

      flex.addChild(first);
      flex.addChild(second);
      expect(view, [first, second]);
      expect(() => view.clear(), throwsUnsupportedError);
      expect(() => view[0] = second, throwsUnsupportedError);

      flex.moveChild(second, 0);
      expect(view, [second, first]);
      flex.removeChild(first);
      expect(view, [second]);
      flex.setChildren([first, second]);
      expect(view, [first, second]);
    });

    test(
      'Row with fixed children sizes to content when mainAxisSize is min',
      () {
        final flex = FlexLayoutNode(
          textDirection: TextDirection.ltr,
          direction: Axis.horizontal,
          mainAxisSize: MainAxisSize.min,
        );
        final child1 = SizedBoxLayoutNode(width: 40, height: 20);
        final child2 = SizedBoxLayoutNode(width: 60, height: 30);
        flex.insertChild(child1, 0);
        flex.insertChild(child2, 1);

        final owner = LayoutOwner();
        flex.attach(owner);
        flex.layout(const BoxConstraints(maxWidth: 300, maxHeight: 100));

        expect(flex.size, const Size(100, 30));
        expect(
          (child1.parentData! as BoxParentData).offset,
          const Offset(0, 5),
        ); // Center cross-axis
        expect(
          (child2.parentData! as BoxParentData).offset,
          const Offset(40, 0),
        );
      },
    );

    test(
      'Column with fixed children sizes to max available when mainAxisSize is max',
      () {
        final flex = FlexLayoutNode(
          textDirection: TextDirection.ltr,
          direction: Axis.vertical,
          mainAxisSize: MainAxisSize.max,
        );
        final child1 = SizedBoxLayoutNode(width: 50, height: 30);
        final child2 = SizedBoxLayoutNode(width: 40, height: 40);
        flex.insertChild(child1, 0);
        flex.insertChild(child2, 1);

        final owner = LayoutOwner();
        flex.attach(owner);
        flex.layout(const BoxConstraints(maxWidth: 200, maxHeight: 200));

        expect(flex.size, const Size(50, 200));
        expect(
          (child1.parentData! as BoxParentData).offset,
          const Offset(0, 0),
        );
        expect(
          (child2.parentData! as BoxParentData).offset,
          const Offset(5, 30),
        );
      },
    );

    test('MainAxisAlignment.start, end, center in Row', () {
      final flex = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.start,
      );
      final child = SizedBoxLayoutNode(width: 50, height: 20);
      flex.insertChild(child, 0);

      final owner = LayoutOwner();
      flex.attach(owner);
      flex.layout(BoxConstraints.tight(const Size(200, 50)));

      expect((child.parentData! as BoxParentData).offset.dx, 0.0);

      flex.mainAxisAlignment = MainAxisAlignment.end;
      owner.flushLayout();
      expect((child.parentData! as BoxParentData).offset.dx, 150.0);

      flex.mainAxisAlignment = MainAxisAlignment.center;
      owner.flushLayout();
      expect((child.parentData! as BoxParentData).offset.dx, 75.0);
    });

    test('MainAxisAlignment spaceBetween, spaceAround, spaceEvenly', () {
      final flex = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
        mainAxisSize: MainAxisSize.max,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
      );
      final c1 = SizedBoxLayoutNode(width: 20, height: 20);
      final c2 = SizedBoxLayoutNode(width: 20, height: 20);
      final c3 = SizedBoxLayoutNode(width: 20, height: 20);
      flex.insertChild(c1, 0);
      flex.insertChild(c2, 1);
      flex.insertChild(c3, 2);

      final owner = LayoutOwner();
      flex.attach(owner);
      // Width = 100, children total width = 60, remaining space = 40.
      flex.layout(BoxConstraints.tight(const Size(100, 50)));

      // spaceBetween: remaining space 40 divided by 2 intervals = 20 each.
      expect((c1.parentData! as BoxParentData).offset.dx, 0.0);
      expect((c2.parentData! as BoxParentData).offset.dx, 40.0); // 0 + 20 + 20
      expect((c3.parentData! as BoxParentData).offset.dx, 80.0); // 40 + 20 + 20

      // spaceAround: 40 / 3 intervals = 40/3, leading = 20/3.
      flex.mainAxisAlignment = MainAxisAlignment.spaceAround;
      owner.flushLayout();
      final spaceAroundGap = 40.0 / 3.0;
      expect(
        (c1.parentData! as BoxParentData).offset.dx,
        closeTo(spaceAroundGap / 2.0, 0.001),
      );
      expect(
        (c2.parentData! as BoxParentData).offset.dx,
        closeTo(spaceAroundGap / 2.0 + 20 + spaceAroundGap, 0.001),
      );

      // spaceEvenly: 40 / 4 intervals = 10 each.
      flex.mainAxisAlignment = MainAxisAlignment.spaceEvenly;
      owner.flushLayout();
      expect((c1.parentData! as BoxParentData).offset.dx, 10.0);
      expect((c2.parentData! as BoxParentData).offset.dx, 40.0); // 10 + 20 + 10
      expect((c3.parentData! as BoxParentData).offset.dx, 70.0); // 40 + 20 + 10
    });

    test('CrossAxisAlignment stretch imposes tight cross-axis constraints', () {
      final flex = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
        crossAxisAlignment: CrossAxisAlignment.stretch,
      );
      final child = SizedBoxLayoutNode(width: 50, height: 20);
      flex.insertChild(child, 0);

      final owner = LayoutOwner();
      flex.attach(owner);
      flex.layout(BoxConstraints.tight(const Size(200, 80)));

      expect(child.size.height, 80.0); // Forced to fill cross axis
      expect((child.parentData! as BoxParentData).offset, Offset.zero);
    });

    test('CrossAxisAlignment.baseline throws UnsupportedError', () {
      expect(
        () => FlexLayoutNode(
          textDirection: TextDirection.ltr,
          crossAxisAlignment: CrossAxisAlignment.baseline,
        ),
        throwsUnsupportedError,
      );
      final flex = FlexLayoutNode(textDirection: TextDirection.ltr);
      expect(
        () => flex.crossAxisAlignment = CrossAxisAlignment.baseline,
        throwsUnsupportedError,
      );
    });

    test('Expanded tight flex proportional allocation (1:1 and 1:2)', () {
      final flex = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
        mainAxisSize: MainAxisSize.max,
      );
      final c1 = SizedBoxLayoutNode();
      final c2 = SizedBoxLayoutNode();
      flex.insertChild(c1, 0);
      flex.insertChild(c2, 1);

      (c1.parentData! as FlexParentData).flex = 1;
      (c1.parentData! as FlexParentData).fit = FlexFit.tight;
      (c2.parentData! as FlexParentData).flex = 1;
      (c2.parentData! as FlexParentData).fit = FlexFit.tight;

      final owner = LayoutOwner();
      flex.attach(owner);
      flex.layout(BoxConstraints.tight(const Size(300, 100)));

      expect(c1.size.width, 150.0);
      expect(c2.size.width, 150.0);
      expect((c1.parentData! as BoxParentData).offset.dx, 0.0);
      expect((c2.parentData! as BoxParentData).offset.dx, 150.0);

      // Change flex to 1:2 ratio.
      (c2.parentData! as FlexParentData).flex = 2;
      flex.markNeedsLayout();
      owner.flushLayout();

      expect(c1.size.width, 100.0);
      expect(c2.size.width, 200.0);
      expect((c1.parentData! as BoxParentData).offset.dx, 0.0);
      expect((c2.parentData! as BoxParentData).offset.dx, 100.0);
    });

    test('Flexible loose fit does not force child to expand', () {
      final flex = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
        mainAxisSize: MainAxisSize.max,
      );
      final fixed = SizedBoxLayoutNode(width: 100, height: 50);
      // Loose child with intrinsic width 50, allocated 200.
      final loose = SizedBoxLayoutNode(width: 50, height: 50);
      flex.insertChild(fixed, 0);
      flex.insertChild(loose, 1);

      (loose.parentData! as FlexParentData).flex = 1;
      (loose.parentData! as FlexParentData).fit = FlexFit.loose;

      final owner = LayoutOwner();
      flex.attach(owner);
      flex.layout(BoxConstraints.tight(const Size(300, 100)));

      // Fixed child is 100, remaining space is 200.
      // Loose child receives max width 200, but chooses its preferred 50.
      expect(fixed.size.width, 100.0);
      expect(loose.size.width, 50.0);
      expect((fixed.parentData! as BoxParentData).offset.dx, 0.0);
      expect((loose.parentData! as BoxParentData).offset.dx, 100.0);
    });

    test('spacing inserts gaps between consecutive children', () {
      final flex = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
        mainAxisSize: MainAxisSize.min,
        spacing: 15.0,
      );
      final c1 = SizedBoxLayoutNode(width: 40, height: 20);
      final c2 = SizedBoxLayoutNode(width: 40, height: 20);
      final c3 = SizedBoxLayoutNode(width: 40, height: 20);
      flex.insertChild(c1, 0);
      flex.insertChild(c2, 1);
      flex.insertChild(c3, 2);

      final owner = LayoutOwner();
      flex.attach(owner);
      flex.layout(const BoxConstraints(maxWidth: 300, maxHeight: 100));

      // Total width: 40 + 15 + 40 + 15 + 40 = 150
      expect(flex.size.width, 150.0);
      expect((c1.parentData! as BoxParentData).offset.dx, 0.0);
      expect((c2.parentData! as BoxParentData).offset.dx, 55.0); // 40 + 15
      expect(
        (c3.parentData! as BoxParentData).offset.dx,
        110.0,
      ); // 55 + 40 + 15
    });

    test('Nested Flex layout: Column containing Row with Expanded', () {
      final outerColumn = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.vertical,
        mainAxisSize: MainAxisSize.max,
      );
      final header = SizedBoxLayoutNode(width: 200, height: 40);
      final row = FlexLayoutNode(
        textDirection: TextDirection.ltr,
        direction: Axis.horizontal,
        mainAxisSize: MainAxisSize.max,
      );
      outerColumn.insertChild(header, 0);
      outerColumn.insertChild(row, 1);

      (row.parentData! as FlexParentData).flex = 1;
      (row.parentData! as FlexParentData).fit = FlexFit.tight;

      final rowChild1 = SizedBoxLayoutNode(width: 50, height: 30);
      final rowChild2 = SizedBoxLayoutNode(height: 30);
      row.insertChild(rowChild1, 0);
      row.insertChild(rowChild2, 1);

      (rowChild2.parentData! as FlexParentData).flex = 1;
      (rowChild2.parentData! as FlexParentData).fit = FlexFit.tight;

      final owner = LayoutOwner();
      outerColumn.attach(owner);
      outerColumn.layout(BoxConstraints.tight(const Size(200, 300)));

      expect(outerColumn.size, const Size(200, 300));
      expect(header.size, const Size(200, 40));
      expect(row.size, const Size(200, 260)); // 300 - 40

      expect(rowChild1.size.width, 50.0);
      expect(rowChild2.size.width, 150.0); // 200 - 50
    });
  });
}
