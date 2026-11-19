import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

const _context = ConfiguredButtonMeasurementContext(
  platform: 1,
  mappingVersion: 1,
  metricContextSerial: 1,
  density: 3,
  locale: 'en',
  resourceIdentity: 'paragraph-fixture',
  paragraphMetricsVersion: 1,
);

class _Native extends IntrinsicMeasurementService {
  int calls = 0;

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(28, 12), baseline: 9);

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) => [
    for (final request in requests) measure(request),
  ];

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) {
    calls += requests.length;
    return [
      for (final request in requests)
        MeasurementResult(
          size: Size(40.0.clamp(0, request.text.maxWidth), 40),
          baseline: 15,
          paragraph: const NativeParagraphMetrics(
            left: 0,
            right: 40,
            top: 20,
            bottom: 40,
            baseline: 35,
            direction: TextDirection.ltr,
          ),
        ),
    ];
  }
}

void main() {
  test('metric inputs invalidate individually; paint-only rebuilds do not', () {
    final native = _Native();
    final service = CachedIntrinsicMeasurementService(delegate: native);
    ParagraphMeasurementRequest request({
      String content = 'Yes',
      double scale = 1,
      int alignment = 0,
      TextDirection direction = TextDirection.ltr,
    }) {
      return ParagraphMeasurementRequest(
        text: MeasurementRequest(
          content: content,
          maxWidth: 100,
          textScaleFactor: scale,
        ),
        context: _context,
        alignment: alignment,
        direction: direction,
      );
    }

    service.measureParagraph(request());
    service.measureParagraph(request());
    expect(native.calls, 1);
    service.measureParagraph(request(content: 'No'));
    service.measureParagraph(request(scale: 1.6));
    service.measureParagraph(request(alignment: 1));
    service.measureParagraph(request(direction: TextDirection.rtl));
    expect(native.calls, 5);
  });
}
