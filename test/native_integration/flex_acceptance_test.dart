// Phase 7 Flex Native Integration & Acceptance Test.
//
// Conforms to Phase 7 specification, docs/LAYOUT.md, and docs/NODE_MODEL.md.
// Proves:
//   - Intrinsic text measurement under Flex
//   - Proportional flex allocation
//   - Pure Dart-computed native child frames
//   - Retained native control identity across State updates
//   - Button event round-trip
//   - Complete virtualization of layout-only nodes (0 NativeNodes for Flex/Row/Column/Expanded/Flexible)

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Phase 7 Flex Acceptance', () {
    test(
      'Flex acceptance tree with Column, Row, Expanded, Flexible, Text, and Button',
      () {
        final consumer = _RecordingConsumer();
        final fakeMeasurement = FakeIntrinsicMeasurementService();

        // Seed measurement responses for text contents
        fakeMeasurement.seed(
          const MeasurementRequest(
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
            wrappingMode: 'wrap',
            content: 'Heading: 0',
            maxWidth: 300,
            maxHeight: double.infinity,
          ),
          const Size(80, 20),
        );
        fakeMeasurement.seed(
          const MeasurementRequest(
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
            wrappingMode: 'wrap',
            content: 'Heading: 1',
            maxWidth: 300,
            maxHeight: double.infinity,
          ),
          const Size(80, 20),
        );
        fakeMeasurement.seed(
          const MeasurementRequest(
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
            wrappingMode: 'wrap',
            content: 'Prefix: ',
            maxWidth: double.infinity,
            maxHeight: double.infinity,
          ),
          const Size(50, 18),
        );
        // Row is 300 wide. 'Prefix: ' is 50 wide. Remaining for Expanded is 250 wide.
        fakeMeasurement.seed(
          const MeasurementRequest(
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
            wrappingMode: 'wrap',
            content: 'Dynamic details 0',
            maxWidth: 250,
            maxHeight: double.infinity,
          ),
          const Size(120, 18),
        );
        fakeMeasurement.seed(
          const MeasurementRequest(
            fontWeight: FontWeight.normal,
            fontStyle: FontStyle.normal,
            wrappingMode: 'wrap',
            content: 'Dynamic details 1',
            maxWidth: 250,
            maxHeight: double.infinity,
          ),
          const Size(120, 18),
        );

        final engine = NativelyEngine(
          consumer: consumer,
          layoutOwner: LayoutOwner(),
        );

        final root = NativeControlRoot(
          measurementService: fakeMeasurement,
          child: const _FlexAcceptanceWidget(),
        ).createElement();

        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

        engine.materializer = DelegateNativeTreeMaterializer(
          root.materialise,
          hasPendingNativeChanges: () => root.hasPendingNativeChanges,
          materialiseIncrementalCallback: (_, previous) {
            final snapshot = root.materialiseIncremental(previous);
            return NativeMaterializationResult(
              snapshot: snapshot,
              changeSet: root.changeSet,
              materializedNodeCount: root.materializedNodeCount,
            );
          },
        );

        // Materialize initial tree
        engine.flush();

        // Verify layout virtualization:
        // 1 root (UIView) + 3 Text (UILabel) + 1 Button (UIButton) = 5 native nodes
        // Column, Row, Expanded, Flexible, SizedBox MUST NOT produce NativeNodes
        expect(engine.committedSnapshot.nodeCount, 5);
        final viewTypes =
            engine.committedSnapshot.nodes.values
                .map((n) => n.viewType.value)
                .toList()
              ..sort();
        expect(viewTypes, [
          'UIButton',
          'UILabel',
          'UILabel',
          'UILabel',
          'UIView',
        ]);

        final buttonNode = engine.committedSnapshot.nodes.values.firstWhere(
          (n) => n.viewType.value == 'UIButton',
        );
        final buttonId = buttonNode.id;

        final headingNode = engine.committedSnapshot.nodes.values.firstWhere(
          (n) => n.properties['text'] == const NativeStringValue('Heading: 0'),
        );
        final headingId = headingNode.id;

        final prefixNode = engine.committedSnapshot.nodes.values.firstWhere(
          (n) => n.properties['text'] == const NativeStringValue('Prefix: '),
        );
        final prefixId = prefixNode.id;

        final detailsNode = engine.committedSnapshot.nodes.values.firstWhere(
          (n) =>
              n.properties['text'] ==
              const NativeStringValue('Dynamic details 0'),
        );
        final detailsId = detailsNode.id;

        // Verify frames:
        // Heading: top at y=0, size 80x20
        expect(headingNode.frame, const Rect.fromLTWH(0, 0, 80, 20));
        // Row starts after heading at y=20. Row cross axis height = 18.
        // Prefix is at x=0, y=20, size 50x18.
        expect(prefixNode.frame, const Rect.fromLTWH(0, 20, 50, 18));
        // Expanded child is at x=50, y=20, allocated width 250, height 18.
        expect(detailsNode.frame, const Rect.fromLTWH(50, 20, 250, 18));

        // Register event callback and trigger button press
        final event = NativeEventDescriptor(
          nodeId: buttonId,
          eventType: 'onPressed',
        );
        engine.registerEventCallback(
          event,
          (payload) => root.dispatchEvent(event, payload),
        );

        // Fire button click
        root.dispatchEvent(event, null);

        // Rebuild and flush
        final updateBatch = engine.flush();

        // State updated: Heading is now 'Heading: 1', details is 'Dynamic details 1'
        final afterHeading = engine.committedSnapshot[headingId]!;
        final afterDetails = engine.committedSnapshot[detailsId]!;
        final afterButton = engine.committedSnapshot[buttonId]!;
        final afterPrefix = engine.committedSnapshot[prefixId]!;

        expect(
          afterHeading.properties['text'],
          const NativeStringValue('Heading: 1'),
        );
        expect(
          afterDetails.properties['text'],
          const NativeStringValue('Dynamic details 1'),
        );

        // Node identities MUST be preserved across state update (0 deletions, 0 creations)
        expect(updateBatch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(updateBatch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
        expect(afterButton.id, equals(buttonNode.id));
        expect(afterButton.frame, equals(buttonNode.frame));
        expect(afterPrefix.id, equals(prefixNode.id));
        expect(afterPrefix.frame, equals(prefixNode.frame));
      },
    );
  });
}

class _RecordingConsumer implements MutationConsumer {
  final List<MutationBatch> batches = [];
  @override
  void consume(MutationBatch batch) {
    batches.add(batch);
  }
}

class _FlexAcceptanceWidget extends StatefulWidget {
  const _FlexAcceptanceWidget();

  @override
  State<_FlexAcceptanceWidget> createState() => _FlexAcceptanceWidgetState();
}

class _FlexAcceptanceWidgetState extends State<_FlexAcceptanceWidget> {
  int count = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      textDirection: TextDirection.ltr,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Heading: $count'),
        Row(
          textDirection: TextDirection.ltr,
          children: [
            const Text('Prefix: '),
            Expanded(child: Text('Dynamic details $count')),
          ],
        ),
        const Expanded(
          child: Column(
            textDirection: TextDirection.ltr,
            children: [
              Flexible(
                flex: 1,
                fit: FlexFit.loose,
                child: SizedBox(width: 200, height: 30),
              ),
            ],
          ),
        ),
        SizedBox(
          width: 100,
          height: 44,
          child: Button(
            label: 'Action',
            onPressed: () => setState(() => count++),
          ),
        ),
      ],
    );
  }
}
