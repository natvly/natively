// Phase 6 Mandatory Regression Tests for Native Text Measurement and Foundational Text Styling.
//
// Conforms to Section 21 of the Phase 6 specification and ADR-0012.
// Proves the five mandatory scenarios:
//   A. Colour must not remeasure (render-only change preserves measurement, geometry, and native identity).
//   B. Font size must remeasure (measurement-affecting change invalidates cache, updates geometry, preserves identity).
//   C. Content must remeasure (text change invalidates measurement, updates geometry, preserves identity).
//   D. Cache reuse (identical requests hit pure Dart cache with zero additional host calls).
//   E. Batched misses (N uncached requests batch into exactly one host crossing).

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _CountingMeasurementService extends IntrinsicMeasurementService {
  int measureCalls = 0;
  int measureBatchCalls = 0;
  int totalLeavesMeasured = 0;

  @override
  MeasurementResult measure(MeasurementRequest request) {
    measureCalls++;
    totalLeavesMeasured++;
    return MeasurementResult(
      size: Size(
        request.content.length * (request.fontSize * 0.5),
        request.fontSize * 1.2,
      ),
    );
  }

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) => [for (final request in requests) measure(request.text)];

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    measureBatchCalls++;
    totalLeavesMeasured += requests.length;
    return requests.map((req) {
      return MeasurementResult(
        size: Size(
          req.content.length * (req.fontSize * 0.5),
          req.fontSize * 1.2,
        ),
      );
    }).toList();
  }
}

void main() {
  group('Phase 6 Mandatory Regression Tests (Section 21)', () {
    late _CountingMeasurementService countingDelegate;
    late MeasurementCache cache;
    late CachedIntrinsicMeasurementService cachedService;

    setUp(() {
      countingDelegate = _CountingMeasurementService();
      cache = MeasurementCache();
      cachedService = CachedIntrinsicMeasurementService(
        delegate: countingDelegate,
        cache: cache,
      );
    });

    test(
      'Scenario A: Colour must not remeasure or cause structural relayout',
      () {
        // Start with: Text('Hello Natively', style: TextStyle(fontSize: 16, color: Colors.black))
        final rootWidget1 = NativeControlRoot(
          measurementService: cachedService,
          child: const Text(
            'Hello Natively',
            style: TextStyle(fontSize: 16.0, color: Colors.black),
          ),
        );

        final rootElement = rootWidget1.createElement();
        rootElement.mount(null, null);

        final owner = LayoutOwner();
        rootElement.layoutNode.attach(owner);
        rootElement.layoutNode.layout(
          BoxConstraints.tight(const Size(200, 100)),
        );

        // Materialise initial tree incrementally from empty
        final initialSnapshot = rootElement.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        expect(initialSnapshot.nodeCount, 2); // root + text

        // Retrieve text element and layout node
        final textElement = rootElement.child! as NativeControlElement;
        final textLayoutNode = textElement.layoutNode;
        final nativeId = textElement.nativeId;
        final initialSize = textLayoutNode.size;

        expect(initialSize.width, greaterThan(0));
        expect(initialSize.height, greaterThan(0));
        expect(countingDelegate.totalLeavesMeasured, 1);
        expect(cache.count, 1);

        // Mutate: Change only black -> red
        final rootWidget2 = NativeControlRoot(
          measurementService: cachedService,
          child: const Text(
            'Hello Natively',
            style: TextStyle(fontSize: 16.0, color: Colors.red),
          ),
        );

        rootElement.update(rootWidget2);

        // Assert:
        // 1. Measurement call count unchanged
        expect(
          countingDelegate.totalLeavesMeasured,
          1,
          reason: 'Color change must NOT trigger any new measurement queries',
        );

        // 2. Layout measurement cache remains valid
        expect(cache.count, 1);

        // 3. No structural relayout caused solely by color
        expect(
          textLayoutNode.needsLayout,
          isFalse,
          reason:
              'Text layout node must not be marked dirty for a color change',
        );
        expect(textLayoutNode.size, equals(initialSize));

        // 4. Same NativeNodeId
        expect(textElement.nativeId, equals(nativeId));

        // 5. Incremental materialization emits only the property update
        expect(rootElement.hasPendingNativeChanges, isTrue);
        final incrementalSnapshot = rootElement.materialiseIncremental(
          initialSnapshot,
        );
        final changeSet = rootElement.changeSet;

        expect(
          changeSet.propertyChangedNodeIds,
          equals({nativeId}),
          reason: 'Only the text color property changed',
        );
        expect(changeSet.eventChangedNodeIds, isEmpty);

        // 6. Native text color property updated correctly
        final updatedNode = incrementalSnapshot[nativeId]!;
        expect(updatedNode.id, equals(nativeId));
        expect(updatedNode.frame.size, equals(initialSize));
        expect(
          updatedNode.properties['textColor'],
          equals(NativeColorValue(Colors.red.value)),
        );
      },
    );

    test(
      'Scenario B: Font size must remeasure and update geometry with stable identity',
      () {
        // Start with: Text('Hello Natively', style: TextStyle(fontSize: 16, color: Colors.black))
        final rootWidget1 = NativeControlRoot(
          measurementService: cachedService,
          child: const Text(
            'Hello Natively',
            style: TextStyle(fontSize: 16.0, color: Colors.black),
          ),
        );

        final rootElement = rootWidget1.createElement();
        rootElement.mount(null, null);

        final owner = LayoutOwner();
        rootElement.layoutNode.attach(owner);
        rootElement.layoutNode.layout(
          const BoxConstraints(maxWidth: 600, maxHeight: 200),
        );

        final initialSnapshot = rootElement.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textElement = rootElement.child! as NativeControlElement;
        final nativeId = textElement.nativeId;
        final size16 = textElement.layoutNode.size;

        expect(countingDelegate.totalLeavesMeasured, 1);

        // Change: fontSize 16 -> 22
        final rootWidget2 = NativeControlRoot(
          measurementService: cachedService,
          child: const Text(
            'Hello Natively',
            style: TextStyle(fontSize: 22.0, color: Colors.black),
          ),
        );

        rootElement.update(rootWidget2);

        // Assert:
        // 1. Text element marked dirty for layout
        expect(textElement.layoutNode.needsLayout, isTrue);

        // Perform layout pass via layout owner
        owner.flushLayout();

        // 2. New measurement occurred
        expect(countingDelegate.totalLeavesMeasured, 2);
        expect(cache.count, 2);

        // 3. Geometry updated
        final size22 = textElement.layoutNode.size;
        expect(size22.width, greaterThan(size16.width));
        expect(size22.height, greaterThan(size16.height));

        // 4. Stable native control identity preserved
        expect(textElement.nativeId, equals(nativeId));

        final updatedSnapshot = rootElement.materialiseIncremental(
          initialSnapshot,
        );
        final updatedNode = updatedSnapshot[nativeId]!;
        expect(updatedNode.id, equals(nativeId));
        expect(updatedNode.frame.size, equals(size22));
      },
    );

    test(
      'Scenario C: Content must remeasure and update geometry with stable identity',
      () {
        final rootWidget1 = NativeControlRoot(
          measurementService: cachedService,
          child: const Text('Short', style: TextStyle(fontSize: 16.0)),
        );

        final rootElement = rootWidget1.createElement();
        rootElement.mount(null, null);

        final owner = LayoutOwner();
        rootElement.layoutNode.attach(owner);
        rootElement.layoutNode.layout(
          const BoxConstraints(maxWidth: 600, maxHeight: 200),
        );

        final initialSnapshot = rootElement.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textElement = rootElement.child! as NativeControlElement;
        final nativeId = textElement.nativeId;
        final shortSize = textElement.layoutNode.size;

        expect(countingDelegate.totalLeavesMeasured, 1);

        // Change content to significantly longer text
        final rootWidget2 = NativeControlRoot(
          measurementService: cachedService,
          child: const Text(
            'A Much Longer String That Demands More Space',
            style: TextStyle(fontSize: 16.0),
          ),
        );

        rootElement.update(rootWidget2);
        expect(textElement.layoutNode.needsLayout, isTrue);

        owner.flushLayout();

        expect(countingDelegate.totalLeavesMeasured, 2);
        final longSize = textElement.layoutNode.size;
        expect(longSize.width, greaterThan(shortSize.width));

        // Native identity preserved
        expect(textElement.nativeId, equals(nativeId));

        final updatedSnapshot = rootElement.materialiseIncremental(
          initialSnapshot,
        );
        final updatedNode = updatedSnapshot[nativeId]!;
        expect(updatedNode.id, equals(nativeId));
        expect(
          updatedNode.properties['text'],
          equals(
            const NativeStringValue(
              'A Much Longer String That Demands More Space',
            ),
          ),
        );
        expect(updatedNode.frame.size, equals(longSize));
      },
    );

    test('Scenario D: Cache reuse yields zero additional host calls', () {
      const request = MeasurementRequest(content: 'Cache Me', fontSize: 14.0);

      // First query -> Cache miss, delegates to host
      final res1 = cachedService.measure(request);
      expect(countingDelegate.totalLeavesMeasured, 1);
      expect(cache.hits, 0);
      expect(cache.misses, 1);

      // Second query -> Cache hit, pure Dart
      final res2 = cachedService.measure(request);
      expect(countingDelegate.totalLeavesMeasured, 1);
      expect(cache.hits, 1);
      expect(cache.misses, 1);
      expect(res2, equals(res1));

      // Repeated 100 identical queries -> 100 hits, 0 additional calls
      for (var i = 0; i < 100; i++) {
        final res = cachedService.measure(request);
        expect(res, equals(res1));
      }

      expect(countingDelegate.totalLeavesMeasured, 1);
      expect(cache.hits, 101);
      expect(cache.misses, 1);
    });

    test(
      'Scenario E: Batched misses coalesce into exactly one host crossing',
      () {
        final requests = List.generate(10, (i) {
          return MeasurementRequest(
            content: 'Batch Item $i',
            fontSize: 14.0 + i,
          );
        });

        // 10 distinct uncached requests
        final results = cachedService.measureBatch(requests);
        expect(results.length, 10);

        // Exactly ONE batch call to delegate
        expect(countingDelegate.measureBatchCalls, 1);
        expect(countingDelegate.totalLeavesMeasured, 10);
        expect(cache.count, 10);

        // Now query the same batch again
        final cachedResults = cachedService.measureBatch(requests);
        expect(cachedResults, equals(results));

        // Zero new calls to delegate
        expect(countingDelegate.measureBatchCalls, 1);
        expect(countingDelegate.totalLeavesMeasured, 10);
        expect(cache.hits, 10);
      },
    );
  });
}
