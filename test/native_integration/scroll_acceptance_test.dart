// Phase 11 Scrolling Native Integration & Acceptance Test.
//
// Conforms to Phase 11 specification, docs/LAYOUT.md, and docs/NODE_MODEL.md.
// Proves:
//   - Primary Phase 11 Goal: SingleChildScrollView with Column, Text, FixedActionLeaf, and SizedBox
//   - Pure Dart-computed native child frames and content extent
//   - Native UIScrollView representation with correct content properties
//   - Retained native control identity across State updates
//   - Programmatic jumpTo emission of ScrollToMutation
//   - Ingress of native scroll offset events to ScrollController
//   - Native control interactivity preserved

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import '../../packages/natively_widgets/test/support/fixed_action_leaf.dart';

void main() {
  group('Phase 11 Scroll Acceptance', () {
    test(
      'Primary Phase Goal: SingleChildScrollView with Column, Text, and FixedActionLeaf',
      () {
        final consumer = _RecordingConsumer();
        final controller = ScrollController();
        final engine = NativelyEngine(
          consumer: consumer,
          layoutOwner: LayoutOwner(),
        );

        final root = NativeControlRoot(
          measurementService: _FixedParagraphMeasurement(),

          child: Directionality(
            textDirection: TextDirection.ltr,
            child: _ScrollAcceptanceWidget(controller: controller),
          ),
        ).createElement();

        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(390, 844)));

        engine.materializer = DelegateNativeTreeMaterializer(
          root.materialise,
          hasPendingNativeChanges: () => root.hasPendingNativeChanges,
          materialiseIncrementalCallback: (_, previous) {
            final snapshot = root.materialiseIncremental(previous);
            final additional = root.stagePendingMutations();
            return NativeMaterializationResult(
              snapshot: snapshot,
              changeSet: root.changeSet,
              materializedNodeCount: root.materializedNodeCount,
              additionalMutations: additional,
              onCommitSuccess: root.acknowledgePendingMutations,
              onCommitFailure: root.rollbackPendingMutations,
            );
          },
        );

        // 1. Initial Flush
        engine.flush();

        // Root, scroll view, two paragraphs and one button.
        expect(engine.committedSnapshot.nodeCount, 5);

        final scrollNode = engine.committedSnapshot.nodes.values.firstWhere(
          (n) => n.viewType.value == 'UIScrollView',
        );
        expect(scrollNode.frame.width, 390.0);
        expect(scrollNode.frame.height, 844.0);

        // Content height: Top (20) + 1000 + FixedActionLeaf (48) + 1000 + Bottom (20) = 2088
        final contentH =
            scrollNode.properties['contentHeight'] as NativeDoubleValue;
        expect(contentH.value, 2088.0);

        final buttonNode = engine.committedSnapshot.nodes.values.firstWhere(
          (n) => n.viewType.value == 'UIButton',
        );
        final buttonId = buttonNode.id;

        // FixedActionLeaf positioned at y: 20 + 1000 = 1020
        expect(buttonNode.frame.top, 1020.0);

        // 2. Programmatic jumpTo
        expect(controller.hasClients, isTrue);
        controller.jumpTo(500.0);
        expect(controller.offset, 500.0);

        engine.flush();
        expect(
          consumer.batches.last.mutations.whereType<ScrollToMutation>(),
          isNotEmpty,
        );
        final scrollMutation = consumer.batches.last.mutations
            .whereType<ScrollToMutation>()
            .first;
        expect(scrollMutation.id, scrollNode.id);
        expect(scrollMutation.offset, 500.0);

        // 3. User scroll ingress event
        final scrollElement = root
            .findDescendantElement<SingleChildScrollViewElement>()!;
        scrollElement.handleScrollEvent(750.0);
        expect(controller.offset, 750.0);

        // Zero layout invalidations caused by physical scrolling
        expect(root.layoutNode.needsLayout, isFalse);

        // 4. State update: FixedActionLeaf tap increments counter
        root.dispatchEvent(
          NativeEventDescriptor(nodeId: buttonId, eventType: 'onPressed'),
          null,
        );

        engine.layoutOwner!.flushLayout();
        engine.flush();

        // Identity preservation: FixedActionLeaf and ScrollView retain same NativeNodeId
        final updatedButtonNode = engine.committedSnapshot.nodes[buttonId];
        expect(updatedButtonNode, isNotNull);
        expect(
          updatedButtonNode!.properties['title'],
          const NativeStringValue('Increment (1)'),
        );
        expect(engine.committedSnapshot.nodes[scrollNode.id], isNotNull);
      },
    );
  });
}

class _ScrollAcceptanceWidget extends StatefulWidget {
  const _ScrollAcceptanceWidget({required this.controller});

  final ScrollController controller;

  @override
  State<_ScrollAcceptanceWidget> createState() =>
      _ScrollAcceptanceWidgetState();
}

class _ScrollAcceptanceWidgetState extends State<_ScrollAcceptanceWidget> {
  int _count = 0;

  void increment() {
    setState(() {
      _count++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      controller: widget.controller,

      child: Column(
        children: [
          const Text('Top'),

          const SizedBox(height: 1000),

          SizedBox(
            width: 200,
            height: 48,

            child: FixedActionLeaf(
              label: 'Increment ($_count)',
              onPressed: increment,
            ),
          ),

          const SizedBox(height: 1000),

          const Text('Bottom'),
        ],
      ),
    );
  }
}

class _FixedParagraphMeasurement extends FakeIntrinsicMeasurementService {
  @override
  MeasurementResult measure(MeasurementRequest request) {
    return const MeasurementResult(size: Size(100, 20));
  }

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) {
    return [for (final request in requests) measure(request.text)];
  }
}

class _RecordingConsumer implements MutationConsumer {
  final List<MutationBatch> batches = [];

  @override
  void consume(MutationBatch batch) {
    batches.add(batch);
  }
}

extension on Element {
  T? findDescendantElement<T extends Element>() {
    T? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is T) {
        found = e;
        return;
      }
      e.visitChildren(visit);
    }

    visitChildren(visit);
    return found;
  }
}
