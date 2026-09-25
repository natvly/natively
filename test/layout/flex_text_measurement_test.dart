// Flex integration with Phase 6 intrinsic text measurement.
//
// Conforms to docs/LAYOUT.md, ADR-0012, and docs/PERFORMANCE_ARCHITECTURE.md.

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Flex Text Measurement Integration', () {
    for (final axis in Axis.values) {
      test('$axis oversized non-flex Text precedes Expanded', () {
        final service = FakeIntrinsicMeasurementService();
        service.seed(
          MeasurementRequest(
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
            wrappingMode: 'wrap',
            content: 'Long text exceeds the parent extent',
            maxWidth: axis == Axis.horizontal ? double.infinity : 100,
            maxHeight: axis == Axis.horizontal ? 80 : double.infinity,
          ),
          axis == Axis.horizontal ? const Size(400, 20) : const Size(60, 400),
        );
        final root = NativeControlRoot(
          measurementService: service,
          child: Flex(
            textDirection: TextDirection.ltr,
            direction: axis,
            children: const [
              Text('Long text exceeds the parent extent'),
              Expanded(child: SizedBox(width: 10, height: 10)),
            ],
          ),
        ).createElement();
        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 80)));
        final flex =
            (root.layoutNode as SizedBoxLayoutNode).child! as FlexLayoutNode;
        expect(
          flex.children.first.size,
          axis == Axis.horizontal ? const Size(400, 20) : const Size(60, 400),
        );
        expect(
          axis == Axis.horizontal
              ? flex.children.last.size.width
              : flex.children.last.size.height,
          0,
        );
        final snapshot = root.materialise(root);
        final text = snapshot.nodes.values.singleWhere(
          (node) => node.properties.containsKey('text'),
        );
        expect(
          axis == Axis.horizontal ? text.frame.width : text.frame.height,
          400,
        );
        root.deactivate();
        root.unmount();
      });
    }
    test(
      'Row with intrinsic Text and Expanded Text uses measurement service',
      () {
        final fakeService = FakeIntrinsicMeasurementService();
        // Seed request for 'Hello' (fontSize 14)
        fakeService.seed(
          const MeasurementRequest(
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
            wrappingMode: 'wrap',
            content: 'Hello',
            maxWidth: double.infinity,
            maxHeight: 100,
          ),
          const Size(45, 18),
        );
        // Seed request for 'Expanded World' under allocated width 255 (300 - 45)
        fakeService.seed(
          const MeasurementRequest(
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
            wrappingMode: 'wrap',
            content: 'Expanded World',
            maxWidth: 255,
            maxHeight: 100,
          ),
          const Size(110, 18),
        );

        final root = NativeControlRoot(
          measurementService: fakeService,
          child: const Row(
            textDirection: TextDirection.ltr,
            children: [
              Text('Hello'),
              Expanded(child: Text('Expanded World')),
            ],
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 100)));

        final snapshot = root.materialise(root);

        final text1Node = snapshot.nodes.values.firstWhere(
          (n) => n.properties['text'] == const NativeStringValue('Hello'),
        );
        final text2Node = snapshot.nodes.values.firstWhere(
          (n) =>
              n.properties['text'] == const NativeStringValue('Expanded World'),
        );

        expect(
          text1Node.frame,
          const Rect.fromLTWH(0, 41, 45, 18),
        ); // Centered vertically: (100 - 18) / 2 = 41
        expect(
          text2Node.frame,
          const Rect.fromLTWH(45, 41, 255, 18),
        ); // Expanded allocated width = 255
      },
    );

    test(
      'changing Text color in Flex triggers no remeasurement and no relayout',
      () {
        final fakeService = FakeIntrinsicMeasurementService();
        fakeService.seed(
          const MeasurementRequest(
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
            wrappingMode: 'wrap',
            content: 'Status',
            maxWidth: double.infinity,
            maxHeight: 100,
          ),
          const Size(50, 20),
        );

        final root = NativeControlRoot(
          measurementService: fakeService,
          child: const Row(
            textDirection: TextDirection.ltr,
            children: [
              Text('Status', style: TextStyle(color: Color(0xFF000000))),
            ],
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));

        final initialBatch = engine.differ.diff(
          previous: const NativeTreeSnapshot.empty(),
          next: root.materialise(root),
        );
        expect(
          initialBatch.mutations.any((m) => m is CreateNodeMutation),
          isTrue,
        );

        final beforeSnapshot = root.materialise(root);
        final flexNode =
            (root.layoutNode as SizedBoxLayoutNode).child! as FlexLayoutNode;

        // Update text color only (non-metric property)
        root.update(
          NativeControlRoot(
            measurementService: fakeService,
            child: const Row(
              textDirection: TextDirection.ltr,
              children: [
                Text('Status', style: TextStyle(color: Color(0xFFFF0000))),
              ],
            ),
          ),
        );

        // FlexLayoutNode must NOT need layout!
        expect(flexNode.needsLayout, isFalse);

        final updateBatch = engine.differ.diff(
          previous: beforeSnapshot,
          next: root.materialiseIncremental(beforeSnapshot),
        );

        // Emits only 1 property mutation for textColor
        expect(updateBatch.mutations, [
          const SetPropertyMutation(
            id: NativeNodeId(1),
            name: 'textColor',
            value: NativeColorValue(0xFFFF0000),
          ),
        ]);
      },
    );
  });
}
