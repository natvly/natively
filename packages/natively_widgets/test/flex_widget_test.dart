// Flex, Row, Column, and Expanded widget tests for Natively widgets.
//
// Conforms to docs/NODE_MODEL.md and docs/RECONCILIATION.md.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

void _noop() {}

void main() {
  test('Row preserves missing direction on creation and update', () {
    final missing = const Row(
      children: [SizedBox(width: 10, height: 10)],
    ).createElement()..mount(null, null);
    expect(
      () =>
          missing.layoutNode.layout(BoxConstraints.tight(const Size(100, 40))),
      throwsStateError,
    );
    final independent = const Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [SizedBox(width: 10, height: 10)],
    ).createElement()..mount(null, null);
    independent.layoutNode.layout(BoxConstraints.tight(const Size(100, 40)));
    final row = const Row(
      textDirection: TextDirection.rtl,
      children: [SizedBox(width: 10, height: 10)],
    ).createElement()..mount(null, null);
    row.layoutNode.layout(BoxConstraints.tight(const Size(100, 40)));
    row.update(const Row(children: [SizedBox(width: 10, height: 10)]));
    expect((row.layoutNode as FlexLayoutNode).textDirection, isNull);
    expect(
      () => row.layoutNode.layout(BoxConstraints.tight(const Size(100, 40))),
      throwsStateError,
    );
  });

  test('Row resolves ambient Directionality and updates when it changes', () {
    final scheduler = DeterministicScheduler();
    final host = const Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          SizedBox(width: 10, height: 10),
          SizedBox(width: 10, height: 10),
        ],
      ),
    ).createElement();
    host.assignScheduler(scheduler);
    host.mount(null, null);

    final rowElement = host.child! as MultiChildLayoutElement;
    final rowNode = rowElement.layoutNode as FlexLayoutNode;
    expect(rowNode.textDirection, TextDirection.ltr);

    rowNode.layout(BoxConstraints.tight(const Size(100, 40)));
    expect(
      (rowNode.children.first.parentData! as BoxParentData).offset.dx,
      0.0,
    );

    host.update(
      const Directionality(
        textDirection: TextDirection.rtl,
        child: Row(
          children: [
            SizedBox(width: 10, height: 10),
            SizedBox(width: 10, height: 10),
          ],
        ),
      ),
    );
    scheduler.flush();

    expect(identical(host.child, rowElement), isTrue);
    expect(rowNode.textDirection, TextDirection.rtl);
    rowNode.layout(BoxConstraints.tight(const Size(100, 40)));
    expect(
      (rowNode.children.first.parentData! as BoxParentData).offset.dx,
      90.0,
    );
  });

  test('Column start alignment resolves ambient Directionality', () {
    final host = const Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [SizedBox(width: 20, height: 10)],
      ),
    ).createElement();
    host.mount(null, null);

    final columnElement = host.child! as MultiChildLayoutElement;
    final columnNode = columnElement.layoutNode as FlexLayoutNode;
    expect(columnNode.textDirection, TextDirection.rtl);

    columnNode.layout(BoxConstraints.tight(const Size(100, 80)));
    expect(
      (columnNode.children.first.parentData! as BoxParentData).offset.dx,
      80.0,
    );
  });

  test('Flex explicit textDirection overrides ambient Directionality', () {
    final host = const Directionality(
      textDirection: TextDirection.rtl,
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          SizedBox(width: 10, height: 10),
          SizedBox(width: 10, height: 10),
        ],
      ),
    ).createElement();
    host.mount(null, null);

    final rowElement = host.child! as MultiChildLayoutElement;
    final rowNode = rowElement.layoutNode as FlexLayoutNode;
    expect(rowNode.textDirection, TextDirection.ltr);

    rowNode.layout(BoxConstraints.tight(const Size(100, 40)));
    expect(
      (rowNode.children.first.parentData! as BoxParentData).offset.dx,
      0.0,
    );
  });

  group('Flex, Row, Column Widgets', () {
    test('Row and Column layout-only nodes are virtualized (0 NativeNodes)', () {
      final service = FakeIntrinsicMeasurementService()
        ..setHandler((_) => const MeasurementResult(size: Size(60, 18)));

      final root = NativeControlRoot(
        measurementService: service,
        child: const Column(
          textDirection: TextDirection.ltr,
          children: [
            Padding(
              padding: EdgeInsets.all(8),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  Text('Child 1'),
                  Expanded(child: Text('Child 2')),
                ],
              ),
            ),
            SizedBox(
              width: 100,
              height: 40,
              child: FixedActionLeaf(label: 'Action', onPressed: _noop),
            ),
          ],
        ),
      ).createElement();

      final owner = LayoutOwner();
      root.mount(null, null);
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 200)));

      final snapshot = root.materialise(root);

      // Total NativeNodes: 1 root (UIView) + 2 Text (NativeParagraph) + 1 FixedActionLeaf (UIButton) = 4
      // Column, Padding, Row, Expanded MUST NOT produce NativeNodes!
      expect(snapshot.nodeCount, 4);
      final viewTypes =
          snapshot.nodes.values.map((n) => n.viewType.value).toList()..sort();
      expect(viewTypes, [
        'NativeParagraph',
        'NativeParagraph',
        'UIButton',
        'UIView',
      ]);
    });

    test(
      'reconciles and preserves keyed child identity across reordering in Row',
      () {
        final service = FakeIntrinsicMeasurementService()
          ..setHandler((_) => const MeasurementResult(size: Size(60, 18)));
        final key1 = const ValueKey('k1');
        final key2 = const ValueKey('k2');

        final root = NativeControlRoot(
          measurementService: service,
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              Text('First', key: key1),
              Text('Second', key: key2),
            ],
          ),
        ).createElement();

        final owner = LayoutOwner();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

        final initialSnapshot = root.materialise(root);
        final text1Id = initialSnapshot.nodes.values
            .firstWhere(
              (n) => n.properties['text'] == const NativeStringValue('First'),
            )
            .id;
        final text2Id = initialSnapshot.nodes.values
            .firstWhere(
              (n) => n.properties['text'] == const NativeStringValue('Second'),
            )
            .id;

        // Reorder children in Row
        root.update(
          NativeControlRoot(
            measurementService: service,
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                Text('Second', key: key2),
                Text('First', key: key1),
              ],
            ),
          ),
        );

        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));
        final updatedSnapshot = root.materialise(root);

        // Node IDs must be preserved by key identity
        expect(
          updatedSnapshot.nodes.values
              .firstWhere(
                (n) => n.properties['text'] == const NativeStringValue('First'),
              )
              .id,
          equals(text1Id),
        );
        expect(
          updatedSnapshot.nodes.values
              .firstWhere(
                (n) =>
                    n.properties['text'] == const NativeStringValue('Second'),
              )
              .id,
          equals(text2Id),
        );
      },
    );

    test(
      'updating flex factor on Expanded marks layout dirty and recalculates frames',
      () {
        final root = const NativeControlRoot(
          child: Row(
            textDirection: TextDirection.ltr,
            children: [
              Expanded(flex: 1, child: SizedBox(height: 50)),
              Expanded(flex: 1, child: SizedBox(height: 50)),
            ],
          ),
        ).createElement();

        final owner = LayoutOwner();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

        final flexNode =
            (root.layoutNode as SizedBoxLayoutNode).child! as FlexLayoutNode;
        expect(flexNode.children[0].size.width, 100.0);
        expect(flexNode.children[1].size.width, 100.0);

        // Update flex ratio to 1:3
        root.update(
          const NativeControlRoot(
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                Expanded(flex: 1, child: SizedBox(height: 50)),
                Expanded(flex: 3, child: SizedBox(height: 50)),
              ],
            ),
          ),
        );

        expect(flexNode.needsLayout, isTrue);
        owner.flushLayout();

        expect(flexNode.children[0].size.width, 50.0);
        expect(flexNode.children[1].size.width, 150.0);
      },
    );

    test('negative flex factor fails loudly with assertion error', () {
      expect(
        () => Flexible(flex: -1, child: const SizedBox()),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
