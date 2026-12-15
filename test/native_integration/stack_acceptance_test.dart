// Phase 8 Stack Native Integration & Acceptance Test.
//
// Conforms to Phase 8 specification, docs/LAYOUT.md, and docs/NODE_MODEL.md.
// Proves:
//   - Intrinsic text measurement under Stack
//   - Pure Dart-computed native child frames
//   - Overlapping child ordering
//   - Retained native control identity across State updates
//   - FixedActionLeaf event round-trip
//   - Complete virtualization of layout-only nodes (0 NativeNodes for Stack/Positioned)

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import '../../packages/natively_widgets/test/support/fixed_action_leaf.dart';

void main() {
  group('Phase 8 Stack Acceptance', () {
    test(
      'Stack acceptance tree with non-positioned base, positioned Text, and positioned FixedActionLeaf',
      () {
        final consumer = _RecordingConsumer();
        final fakeMeasurement = FakeIntrinsicMeasurementService()
          ..setHandler((req) {
            if (req.content.startsWith('Background Layer')) {
              return const MeasurementResult(size: Size(200, 100));
            } else if (req.content.startsWith('Overlay')) {
              return const MeasurementResult(size: Size(80, 20));
            }
            return const MeasurementResult(size: Size(50, 20));
          });

        final engine = NativelyEngine(
          consumer: consumer,
          layoutOwner: LayoutOwner(),
        );

        final root = NativeControlRoot(
          measurementService: fakeMeasurement,
          child: const _StackAcceptanceWidget(),
        ).createElement();

        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 300)));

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
        // 1 root (UIView) + 2 Text (NativeParagraph) + 1 FixedActionLeaf (UIButton) = 4 native nodes
        // Stack, Positioned, SizedBox MUST NOT produce NativeNodes
        expect(engine.committedSnapshot.nodeCount, 4);
        final viewTypes =
            engine.committedSnapshot.nodes.values
                .map((n) => n.viewType.value)
                .toList()
              ..sort();
        expect(viewTypes, [
          'NativeParagraph',
          'NativeParagraph',
          'UIButton',
          'UIView',
        ]);

        final buttonNode = engine.committedSnapshot.nodes.values.firstWhere(
          (n) => n.viewType.value == 'UIButton',
        );
        final buttonId = buttonNode.id;

        final bgNode = engine.committedSnapshot.nodes.values.firstWhere(
          (n) =>
              n.properties['text'] ==
              const NativeStringValue('Background Layer: 0'),
        );
        final bgId = bgNode.id;

        final overlayNode = engine.committedSnapshot.nodes.values.firstWhere(
          (n) => n.properties['text'] == const NativeStringValue('Overlay: 0'),
        );
        final overlayId = overlayNode.id;

        // Verify frames:
        // Background (non-positioned, centered in 300x300 stack):
        // (300 - 200)/2 = 50, (300 - 100)/2 = 100 -> Rect(50, 100, 200, 100)
        expect(bgNode.frame, const Rect.fromLTWH(50, 100, 200, 100));

        // Overlay Text: Positioned(left: 20, top: 50, width: 80, height: 20)
        expect(overlayNode.frame, const Rect.fromLTWH(20, 50, 80, 20));

        // Action FixedActionLeaf: Positioned(right: 15, bottom: 20, width: 100, height: 44)
        // x = 300 - 15 - 100 = 185, y = 300 - 20 - 44 = 236
        expect(buttonNode.frame, const Rect.fromLTWH(185, 236, 100, 44));

        // Verify subviews / child order: [Background, Overlay, FixedActionLeaf]
        final rootId = engine.committedSnapshot.rootId;
        expect(engine.committedSnapshot[rootId!]?.children, [
          bgId,
          overlayId,
          buttonId,
        ]);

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

        // State updated: Count is 1
        final afterBg = engine.committedSnapshot[bgId]!;
        final afterOverlay = engine.committedSnapshot[overlayId]!;
        final afterButton = engine.committedSnapshot[buttonId]!;

        expect(
          afterBg.properties['text'],
          const NativeStringValue('Background Layer: 1'),
        );
        expect(
          afterOverlay.properties['text'],
          const NativeStringValue('Overlay: 1'),
        );

        // Node identities MUST be preserved across state update (0 deletions, 0 creations)
        expect(updateBatch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(updateBatch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
        expect(afterButton.id, equals(buttonId));
        expect(afterButton.frame, equals(buttonNode.frame));
        expect(afterBg.id, equals(bgId));
        expect(afterOverlay.id, equals(overlayId));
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

class _StackAcceptanceWidget extends StatefulWidget {
  const _StackAcceptanceWidget();

  @override
  State<_StackAcceptanceWidget> createState() => _StackAcceptanceWidgetState();
}

class _StackAcceptanceWidgetState extends State<_StackAcceptanceWidget> {
  int count = 0;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Text('Background Layer: $count'),
        Positioned(
          left: 20,
          top: 50,
          width: 80,
          height: 20,
          child: Text('Overlay: $count'),
        ),
        Positioned(
          right: 15,
          bottom: 20,
          width: 100,
          height: 44,
          child: FixedActionLeaf(
            label: 'Tap Me',
            onPressed: () => setState(() => count++),
          ),
        ),
      ],
    );
  }
}
