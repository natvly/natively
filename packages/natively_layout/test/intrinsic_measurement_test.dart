import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  test(
    'intrinsic minimum surplus respects constraints and reserved content',
    () {
      final service = FakeIntrinsicMeasurementService()
        ..setHandler(
          (request) => MeasurementResult(
            size: Size(30, request.content == 'reserved' ? 90 : 18),
          ),
        );
      final node = IntrinsicLeafLayoutNode(
        content: 'line',
        measurementService: service,
        contentPadding: const EdgeInsets.all(16),
        minimumHeight: 56,
      );
      node.layout(const BoxConstraints(maxWidth: 300, maxHeight: 300));
      expect(node.size.height, 56);
      expect(node.minimumHeightSurplus, 6);
      node.layout(const BoxConstraints(maxWidth: 300, maxHeight: 53));
      expect(node.size.height, 53);
      expect(node.minimumHeightSurplus, 3);
      node.layout(const BoxConstraints(maxWidth: 300, maxHeight: 40));
      expect(node.minimumHeightSurplus, 0);
      node.layout(BoxConstraints.tight(const Size(300, 100)));
      expect(node.minimumHeightSurplus, 6);
      node.secondaryContent = 'reserved';
      node.secondaryTextMetricsIdentity = const TextMetricsIdentity();
      node.layout(const BoxConstraints(maxWidth: 300, maxHeight: 300));
      expect(node.size.height, 122);
      expect(node.minimumHeightSurplus, 0);
    },
  );

  group('FakeIntrinsicMeasurementService', () {
    test('static seed lookup uses the complete request key', () {
      final service = FakeIntrinsicMeasurementService();
      const request = MeasurementRequest(content: 'Title', maxWidth: 200.0);
      service.seed(request, const Size(64.0, 20.0), baseline: 16.0);

      final result = service.measure(request);
      expect(result.size, const Size(64.0, 20.0));
      expect(result.baseline, 16.0);
    });

    test('custom handler', () {
      final service = FakeIntrinsicMeasurementService();
      service.setHandler((request) {
        return MeasurementResult(
          size: Size(request.content.length * 8.0, 18.0),
        );
      });

      final result = service.measure(
        const MeasurementRequest(content: 'Hello World', maxWidth: 100.0),
      );
      expect(result.size, const Size(88.0, 18.0));
    });

    test('unseeded requests fail loudly instead of using a heuristic', () {
      final service = FakeIntrinsicMeasurementService();

      expect(
        () => service.measure(
          const MeasurementRequest(content: '12345', maxWidth: 40.0),
        ),
        throwsStateError,
      );
    });

    test('maxHeight is a post-measure constraint, not intrinsic identity', () {
      const shortHeight = MeasurementRequest(
        content: 'Hello',
        maxWidth: 120.0,
        maxHeight: 20.0,
      );
      const tallHeight = MeasurementRequest(
        content: 'Hello',
        maxWidth: 120.0,
        maxHeight: 200.0,
      );

      expect(shortHeight, tallHeight);
      expect(shortHeight.hashCode, tallHeight.hashCode);
    });

    test('request equality includes all measurement-affecting inputs', () {
      const base = MeasurementRequest(
        content: 'Hello',
        wrappingMode: 'wrap',
        environmentVersion: 'env-1',
        properties: {'letterSpacing': 1.0},
      );

      expect(
        base,
        equals(
          const MeasurementRequest(
            content: 'Hello',
            wrappingMode: 'wrap',
            environmentVersion: 'env-1',
            properties: {'letterSpacing': 1.0},
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const MeasurementRequest(
              content: 'Hello',
              wrappingMode: 'noWrap',
              environmentVersion: 'env-1',
              properties: {'letterSpacing': 1.0},
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const MeasurementRequest(
              content: 'Hello',
              wrappingMode: 'wrap',
              environmentVersion: 'env-2',
              properties: {'letterSpacing': 1.0},
            ),
          ),
        ),
      );
      expect(
        base,
        isNot(
          equals(
            const MeasurementRequest(
              content: 'Hello',
              wrappingMode: 'wrap',
              environmentVersion: 'env-1',
              properties: {'letterSpacing': 2.0},
            ),
          ),
        ),
      );

      const richBase = MeasurementRequest(
        content: 'Hello World',
        runs: [
          TextRunMetrics(start: 0, end: 5, fontSize: 14.0),
          TextRunMetrics(
            start: 6,
            end: 11,
            fontSize: 20.0,
            fontWeight: FontWeight.bold,
          ),
        ],
      );
      const richEqual = MeasurementRequest(
        content: 'Hello World',
        runs: [
          TextRunMetrics(start: 0, end: 5, fontSize: 14.0),
          TextRunMetrics(
            start: 6,
            end: 11,
            fontSize: 20.0,
            fontWeight: FontWeight.bold,
          ),
        ],
      );
      const richDiff = MeasurementRequest(
        content: 'Hello World',
        runs: [
          TextRunMetrics(start: 0, end: 5, fontSize: 14.0),
          TextRunMetrics(
            start: 6,
            end: 11,
            fontSize: 16.0,
            fontWeight: FontWeight.bold,
          ),
        ],
      );

      expect(richBase, equals(richEqual));
      expect(richBase.hashCode, equals(richEqual.hashCode));
      expect(richBase, isNot(equals(richDiff)));
      expect(
        richBase,
        isNot(equals(const MeasurementRequest(content: 'Hello World'))),
      );
    });
  });

  group('IntrinsicLeafLayoutNode', () {
    test('measures content and constrains produced size', () {
      final service = FakeIntrinsicMeasurementService();
      service.seed(
        const MeasurementRequest(
          content: 'Button Label',
          fontSize: 14.0,
          wrappingMode: 'wrap',
          maxWidth: 200.0,
          maxHeight: 100.0,
        ),
        const Size(85.0, 24.0),
      );
      service.seed(
        const MeasurementRequest(
          content: 'Button Label',
          fontSize: 14.0,
          wrappingMode: 'wrap',
          maxWidth: 100.0,
          maxHeight: 30.0,
        ),
        const Size(85.0, 24.0),
      );

      final leaf = IntrinsicLeafLayoutNode(
        content: 'Button Label',
        measurementService: service,
      );

      leaf.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 100.0));
      expect(leaf.size, const Size(85.0, 24.0));

      // Tight constraints enforce exact size
      leaf.layout(BoxConstraints.tight(const Size(100.0, 30.0)));
      expect(leaf.size, const Size(100.0, 30.0));
    });

    test(
      'text scale participates in measurement identity and invalidates layout',
      () {
        final service = FakeIntrinsicMeasurementService();
        final seenRequests = <MeasurementRequest>[];
        service.setHandler((request) {
          seenRequests.add(request);
          return MeasurementResult(
            size: Size(
              50.0 * request.textScaleFactor,
              20.0 * request.textScaleFactor,
            ),
          );
        });

        final leaf = IntrinsicLeafLayoutNode(
          content: 'Scaled text',
          measurementService: service,
        );
        const constraints = BoxConstraints(maxWidth: 300.0, maxHeight: 100.0);

        leaf.layout(constraints);
        expect(seenRequests.single.textScaleFactor, 1.0);
        expect(leaf.needsLayout, isFalse);

        leaf.textScaleFactor = 1.5;
        expect(leaf.needsLayout, isTrue);
        leaf.layout(constraints);

        expect(seenRequests.last.textScaleFactor, 1.5);
        expect(leaf.size, const Size(75.0, 30.0));
      },
    );

    test('content change invalidates layout', () {
      final service = FakeIntrinsicMeasurementService();
      service.setHandler(
        (_) => const MeasurementResult(size: Size(10.0, 20.0)),
      );
      final leaf = IntrinsicLeafLayoutNode(
        content: 'A',
        measurementService: service,
      );

      leaf.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 100.0));
      expect(leaf.needsLayout, isFalse);

      leaf.content = 'New Content';
      expect(leaf.needsLayout, isTrue);
    });

    test(
      'no-wrap measurement uses unconstrained width and includes content insets',
      () {
        final service = FakeIntrinsicMeasurementService();
        MeasurementRequest? request;
        service.setHandler((value) {
          request = value;
          return const MeasurementResult(size: Size(320.0, 24.0));
        });
        final leaf = IntrinsicLeafLayoutNode(
          content: 'a long single-line editable value',
          measurementService: service,
          softWrap: false,
          maxLines: 1,
          contentPadding: const EdgeInsets.fromLTRB(10, 7, 14, 9),
          minimumHeight: 48,
        );

        leaf.layout(const BoxConstraints(maxWidth: 120.0, maxHeight: 200.0));

        expect(request!.maxWidth, double.infinity);
        expect(request!.maxLines, 1);
        expect(request!.wrappingMode, 'noWrap');
        expect(leaf.size, const Size(120.0, 48.0));
      },
    );

    test('wrapped measurement receives the content box width', () {
      final service = FakeIntrinsicMeasurementService();
      MeasurementRequest? request;
      service.setHandler((value) {
        request = value;
        return const MeasurementResult(size: Size(80.0, 60.0));
      });
      final leaf = IntrinsicLeafLayoutNode(
        content: 'multiline editable value',
        measurementService: service,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      );

      leaf.layout(const BoxConstraints(maxWidth: 100.0, maxHeight: 200.0));

      expect(request!.maxWidth, 80.0);
      expect(request!.wrappingMode, 'wrap');
      expect(leaf.size, const Size(100.0, 76.0));
    });

    test('secondary text metrics contribute to intrinsic height', () {
      final service = FakeIntrinsicMeasurementService();
      final requests = <MeasurementRequest>[];
      service.setHandler((request) {
        requests.add(request);
        return MeasurementResult(size: Size(20.0, request.fontSize));
      });
      final leaf = IntrinsicLeafLayoutNode(
        content: ' ',
        measurementService: service,
        secondaryContent: 'Large hint',
        secondaryTextMetricsIdentity: const TextMetricsIdentity(fontSize: 30),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
      );

      leaf.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 200.0));

      expect(requests.map((request) => request.fontSize), [14.0, 30.0]);
      expect(leaf.size.height, 50.0);
    });

    test('runs change invalidates layout and passes runs to measurement', () {
      final service = FakeIntrinsicMeasurementService();
      MeasurementRequest? lastRequest;
      service.setHandler((request) {
        lastRequest = request;
        return const MeasurementResult(size: Size(50.0, 20.0));
      });
      final leaf = IntrinsicLeafLayoutNode(
        content: 'Hello World',
        measurementService: service,
        runs: const [TextRunMetrics(start: 0, end: 5, fontSize: 14.0)],
      );

      leaf.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 100.0));
      expect(leaf.needsLayout, isFalse);
      expect(lastRequest?.runs.length, 1);
      expect(lastRequest?.runs.first.fontSize, 14.0);

      // Setting equal runs does not invalidate layout
      leaf.runs = const [TextRunMetrics(start: 0, end: 5, fontSize: 14.0)];
      expect(leaf.needsLayout, isFalse);

      // Setting different runs invalidates layout
      leaf.runs = const [
        TextRunMetrics(start: 0, end: 5, fontSize: 14.0),
        TextRunMetrics(
          start: 6,
          end: 11,
          fontSize: 24.0,
          fontWeight: FontWeight.bold,
        ),
      ];
      expect(leaf.needsLayout, isTrue);

      leaf.layout(const BoxConstraints(maxWidth: 200.0, maxHeight: 100.0));
      expect(lastRequest?.runs.length, 2);
      expect(lastRequest?.runs.last.fontSize, 24.0);
    });
  });
}
