import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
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
    });
  });

  group('IntrinsicLeafLayoutNode', () {
    test('measures content and constrains produced size', () {
      final service = FakeIntrinsicMeasurementService();
      service.seed(
        const MeasurementRequest(
          content: 'Button Label',
          fontSize: 14.0,
          maxWidth: 200.0,
          maxHeight: 100.0,
        ),
        const Size(85.0, 24.0),
      );
      service.seed(
        const MeasurementRequest(
          content: 'Button Label',
          fontSize: 14.0,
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
  });
}
