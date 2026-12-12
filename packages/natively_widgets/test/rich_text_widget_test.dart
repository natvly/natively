import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _FakeMeasurementService extends IntrinsicMeasurementService {
  int measureCount = 0;

  @override
  MeasurementResult measure(MeasurementRequest request) {
    measureCount++;
    return const MeasurementResult(size: Size(150, 30), baseline: 24);
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    return requests.map(measure).toList();
  }

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) => [for (final request in requests) measure(request.text)];
}

void main() {
  group('Rich Text Widget and Layout Node Tests', () {
    test(
      'Text.rich creates passive NativeParagraph with attributed text in the text property',
      () {
        final root = const NativeControlRoot(
          child: Text.rich(
            TextSpan(
              text: 'Hello ',
              children: [
                TextSpan(
                  text: 'Rich',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFF0000),
                  ),
                ),
              ],
            ),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final node = snapshot[const NativeNodeId(1)]!;

        expect(node.viewType, const NativeViewType('NativeParagraph'));
        expect(node.properties.containsKey('text'), isTrue);
        final attrVal = node.properties['text'] as NativeAttributedTextValue;
        expect(attrVal.value.text, 'Hello Rich');
        expect(attrVal.value.runs.length, 2);
        expect(attrVal.value.runs[0].color, isNull);
        expect(attrVal.value.runs[1].color, 0xFFFF0000);
        expect(attrVal.value.runs[1].fontWeight, 700);
      },
    );

    test(
      'SelectableText.rich creates UITextView with attributed text in the text property',
      () {
        final root = const NativeControlRoot(
          child: SelectableText.rich(
            TextSpan(
              text: 'Selectable ',
              children: [
                TextSpan(
                  text: 'Span',
                  style: TextStyle(fontStyle: FontStyle.italic),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(250, 50)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final node = snapshot[const NativeNodeId(1)]!;

        expect(node.viewType, const NativeViewType('UITextView'));
        expect(node.properties.containsKey('text'), isTrue);
        final attrVal = node.properties['text'] as NativeAttributedTextValue;
        expect(attrVal.value.text, 'Selectable Span');
        expect(node.properties['textAlign'], const NativeIntValue(2)); // center
      },
    );

    test(
      'Text.rich forwards admitted alignment, direction, and semantics properties',
      () {
        final root = const NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Text.rich(
              TextSpan(text: 'مرحبا Natively'),
              textAlign: TextAlign.start,
              semanticsLabel: 'Hello Natively',
            ),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(250, 50)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final node = snapshot[const NativeNodeId(1)]!;
        expect(node.properties['textAlign'], const NativeIntValue(1));
        expect(node.properties['textDirection'], const NativeIntValue(0));
        expect(
          node.properties['semanticsLabel'],
          const NativeStringValue('Hello Natively'),
        );
      },
    );

    test('Plain Text keeps the string-value text fast path', () {
      final root = const NativeControlRoot(
        child: Text('Plain fast-path text'),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final node = snapshot[const NativeNodeId(1)]!;

      expect(
        node.properties['text'],
        const NativeStringValue('Plain fast-path text'),
      );
    });

    test(
      'Plain Text forwards admitted alignment, direction, and semantics properties',
      () {
        final root = const NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              'Plain RTL',
              textAlign: TextAlign.start,
              semanticsLabel: 'Accessible plain text',
            ),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(220, 50)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final node = snapshot[const NativeNodeId(1)]!;
        expect(node.properties['textAlign'], const NativeIntValue(1));
        expect(node.properties['textDirection'], const NativeIntValue(0));
        expect(
          node.properties['semanticsLabel'],
          const NativeStringValue('Accessible plain text'),
        );
      },
    );

    test(
      'Text alignment/direction/semantics updates preserve identity and clear removed properties',
      () {
        final root = const NativeControlRoot(
          child: Text(
            'Stable text',
            textAlign: TextAlign.center,
            textDirection: TextDirection.rtl,
            semanticsLabel: 'Initial label',
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(220, 50)));

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        const nodeId = NativeNodeId(1);
        expect(
          snapshot1[nodeId]!.properties['textAlign'],
          const NativeIntValue(2),
        );
        expect(
          snapshot1[nodeId]!.properties['textDirection'],
          const NativeIntValue(0),
        );
        expect(
          snapshot1[nodeId]!.properties['semanticsLabel'],
          const NativeStringValue('Initial label'),
        );

        root.update(
          const NativeControlRoot(
            child: Text('Stable text', textDirection: TextDirection.ltr),
          ),
        );

        final snapshot2 = root.materialiseIncremental(snapshot1);
        expect(
          snapshot2[nodeId]!.viewType,
          const NativeViewType('NativeParagraph'),
        );
        expect(snapshot2[nodeId]!.properties.containsKey('textAlign'), isFalse);
        expect(
          snapshot2[nodeId]!.properties['textDirection'],
          const NativeIntValue(1),
        );
        expect(
          snapshot2[nodeId]!.properties.containsKey('semanticsLabel'),
          isFalse,
        );
        expect(root.changeSet.removedNodeIds, isEmpty);
      },
    );

    test('Compatible update to Text.rich preserves NativeNodeId', () {
      final root = const NativeControlRoot(
        child: Text.rich(TextSpan(text: 'Initial')),
      ).createElement();

      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));

      final snapshot1 = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final initialNodeId = const NativeNodeId(1);
      expect(
        snapshot1[initialNodeId]!.viewType,
        const NativeViewType('NativeParagraph'),
      );

      root.update(
        const NativeControlRoot(
          child: Text.rich(
            TextSpan(
              text: 'Updated',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      );

      final snapshot2 = root.materialiseIncremental(snapshot1);
      expect(
        snapshot2[initialNodeId]!.viewType,
        const NativeViewType('NativeParagraph'),
      );
      expect(root.changeSet.isFullRebuild, isFalse);
      expect(root.changeSet.propertyChangedNodeIds, {initialNodeId});

      final attrVal =
          snapshot2[initialNodeId]!.properties['text']
              as NativeAttributedTextValue;
      expect(attrVal.value.text, 'Updated');
    });

    test(
      'Render-only property change (color) emits property update without marking layout dirty',
      () {
        final measurementService = _FakeMeasurementService();
        final root = NativeControlRoot(
          measurementService: measurementService,
          child: const Text.rich(
            TextSpan(
              text: 'Content',
              style: TextStyle(fontSize: 16, color: Color(0xFF000000)),
            ),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.loose(const Size(500, 500)));

        expect(measurementService.measureCount, 1);
        final layoutNode =
            (root.layoutNode as SingleChildLayoutNode).child
                as IntrinsicLeafLayoutNode;
        expect(layoutNode.needsLayout, isFalse);

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        // Update ONLY color (render-only change)
        root.update(
          NativeControlRoot(
            measurementService: measurementService,
            child: const Text.rich(
              TextSpan(
                text: 'Content',
                style: TextStyle(fontSize: 16, color: Color(0xFFFF0000)),
              ),
            ),
          ),
        );

        // Layout should NOT be marked dirty because metric runs (fontSize, fontWeight, etc.) did not change!
        expect(layoutNode.needsLayout, isFalse);

        final snapshot2 = root.materialiseIncremental(snapshot1);
        expect(root.changeSet.propertyChangedNodeIds, {const NativeNodeId(1)});
        final attrVal =
            snapshot2[const NativeNodeId(1)]!.properties['text']
                as NativeAttributedTextValue;
        expect(attrVal.value.runs[0].color, 0xFFFF0000);
      },
    );

    test(
      'colour-only changes that alter render run boundaries do not dirty layout',
      () {
        final measurementService = _FakeMeasurementService();
        final root = NativeControlRoot(
          measurementService: measurementService,
          child: const Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Hello ',
                  style: TextStyle(fontSize: 16, color: Color(0xFFFF0000)),
                ),
                TextSpan(
                  text: 'World',
                  style: TextStyle(fontSize: 16, color: Color(0xFF0000FF)),
                ),
              ],
            ),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.loose(const Size(500, 500)));

        final layoutNode =
            (root.layoutNode as SingleChildLayoutNode).child
                as IntrinsicLeafLayoutNode;
        expect(layoutNode.needsLayout, isFalse);
        expect(layoutNode.runs.length, 1);

        root.update(
          NativeControlRoot(
            measurementService: measurementService,
            child: const Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Hello ',
                    style: TextStyle(fontSize: 16, color: Color(0xFFFF0000)),
                  ),
                  TextSpan(
                    text: 'World',
                    style: TextStyle(fontSize: 16, color: Color(0xFFFF0000)),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(layoutNode.needsLayout, isFalse);
        expect(measurementService.measureCount, 1);
      },
    );

    test(
      'colour-only changes that split render run boundaries do not dirty layout',
      () {
        final measurementService = _FakeMeasurementService();
        final root = NativeControlRoot(
          measurementService: measurementService,
          child: const Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'Hello ',
                  style: TextStyle(fontSize: 16, color: Color(0xFFFF0000)),
                ),
                TextSpan(
                  text: 'World',
                  style: TextStyle(fontSize: 16, color: Color(0xFFFF0000)),
                ),
              ],
            ),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.loose(const Size(500, 500)));

        final layoutNode =
            (root.layoutNode as SingleChildLayoutNode).child
                as IntrinsicLeafLayoutNode;
        expect(layoutNode.needsLayout, isFalse);
        expect(layoutNode.runs.length, 1);

        root.update(
          NativeControlRoot(
            measurementService: measurementService,
            child: const Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: 'Hello ',
                    style: TextStyle(fontSize: 16, color: Color(0xFFFF0000)),
                  ),
                  TextSpan(
                    text: 'World',
                    style: TextStyle(fontSize: 16, color: Color(0xFF0000FF)),
                  ),
                ],
              ),
            ),
          ),
        );

        expect(layoutNode.needsLayout, isFalse);
        expect(measurementService.measureCount, 1);
      },
    );

    test(
      'Measurement-affecting style change (fontSize) marks layout dirty',
      () {
        final measurementService = _FakeMeasurementService();
        final root = NativeControlRoot(
          measurementService: measurementService,
          child: const Text.rich(
            TextSpan(text: 'Content', style: TextStyle(fontSize: 16)),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.loose(const Size(500, 500)));

        expect(measurementService.measureCount, 1);
        final layoutNode =
            (root.layoutNode as SingleChildLayoutNode).child
                as IntrinsicLeafLayoutNode;
        expect(layoutNode.needsLayout, isFalse);

        // Update fontSize (measurement-affecting change)
        root.update(
          NativeControlRoot(
            measurementService: measurementService,
            child: const Text.rich(
              TextSpan(text: 'Content', style: TextStyle(fontSize: 32)),
            ),
          ),
        );

        // Layout MUST be marked dirty
        expect(layoutNode.needsLayout, isTrue);

        owner.flushLayout();
        expect(measurementService.measureCount, 2);
      },
    );
  });
}
