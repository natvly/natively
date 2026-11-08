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

// Hand-recorded abstract line boxes test structural placement, not shaping.
// Independent UIKit/TextView fixtures separately verify native text geometry.
class _Native extends IntrinsicMeasurementService {
  int calls = 0;
  double occupied = 40;
  bool rtl = false;
  bool lastLineEmpty = false;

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
          size: Size(occupied.clamp(0, request.text.maxWidth), 40),
          baseline: 15,
          paragraph: NativeParagraphMetrics(
            left: rtl
                ? request.text.maxWidth - (lastLineEmpty ? 0 : occupied)
                : 0,
            right: rtl ? request.text.maxWidth : (lastLineEmpty ? 0 : occupied),
            top: 20,
            bottom: 40,
            baseline: 35,
            direction: rtl ? TextDirection.rtl : TextDirection.ltr,
          ),
        ),
    ];
  }
}

void main() {
  test(
    'native line geometry places footer on baseline and retains children',
    () {
      final native = _Native();
      final service = CachedIntrinsicMeasurementService(delegate: native);
      final body = NativeParagraphLayoutNode(
        content: 'Two lines',
        measurementService: service,
        context: _context,
        alignment: 0,
        direction: TextDirection.ltr,
      );
      final footer = IntrinsicLeafLayoutNode(
        content: '11:42',
        measurementService: service,
      );
      final layout = TrailingTextLayoutNode(gap: 6)
        ..add(body)
        ..add(footer);

      layout.layout(const BoxConstraints(maxWidth: 100));
      expect(layout.size, const Size(74, 40));
      expect((footer.parentData as BoxParentData).offset, const Offset(46, 26));
      final calls = native.calls;
      layout.markNeedsLayout();
      layout.layout(const BoxConstraints(maxWidth: 100));
      expect(native.calls, calls, reason: 'same metric inputs reuse the LRU');

      layout.layout(const BoxConstraints(maxWidth: 60));
      expect(layout.size, const Size(40, 58));
      expect((footer.parentData as BoxParentData).offset, const Offset(12, 46));
      expect(layout.children[0], same(body));
      expect(layout.children[1], same(footer));
    },
  );

  test('RTL placement is independent from final-line writing direction', () {
    final native = _Native()..rtl = true;
    final body = NativeParagraphLayoutNode(
      content: 'مرحبا 123',
      measurementService: native,
      context: _context,
      alignment: 1,
      direction: TextDirection.rtl,
    );
    final footer = SizedBoxLayoutNode(width: 28, height: 12);
    final layout = TrailingTextLayoutNode(gap: 6, direction: TextDirection.rtl)
      ..add(body)
      ..add(footer);

    layout.layout(const BoxConstraints(maxWidth: 100));
    expect(layout.size, const Size(74, 40));
    expect((footer.parentData as BoxParentData).offset, const Offset(0, 28));
  });

  test('trailing newline uses the empty native final line', () {
    final native = _Native()..lastLineEmpty = true;
    final body = NativeParagraphLayoutNode(
      content: 'Yes\n',
      measurementService: native,
      context: _context,
      alignment: 0,
      direction: TextDirection.ltr,
    );
    final layout = TrailingTextLayoutNode(gap: 6)
      ..add(body)
      ..add(SizedBoxLayoutNode(width: 28, height: 12));

    layout.layout(const BoxConstraints(maxWidth: 100));
    expect(layout.size, const Size(40, 40));
    expect((layout.children.last.parentData as BoxParentData).offset.dx, 12);
    expect(() => TrailingTextLayoutNode(gap: double.nan), throwsArgumentError);
    expect(() => layout.layout(const BoxConstraints()), throwsStateError);
  });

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
