import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

const _context = ConfiguredButtonMeasurementContext(
  platform: 1,
  mappingVersion: 1,
  metricContextSerial: 1,
  density: 3,
  locale: 'en',
  resourceIdentity: 'paragraph-retained-fixture',
  paragraphMetricsVersion: 1,
);

// Three explicit native line boxes; this fixture does not simulate shaping.
class _LineBoxes extends IntrinsicMeasurementService {
  final requests = <ParagraphMeasurementRequest>[];

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(20, 12), baseline: 9);

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) => [
    for (final request in requests) measure(request),
  ];

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) {
    this.requests.addAll(requests);

    return [
      for (final request in requests)
        if (request.softWrap != null)
          measure(request.text)
        else
          MeasurementResult(
            size: Size(
              (80 * request.text.textScaleFactor).clamp(
                0,
                request.text.maxWidth,
              ),
              60 * request.text.textScaleFactor,
            ),
            baseline: 15 * request.text.textScaleFactor,
            paragraph: NativeParagraphMetrics(
              left: 0,
              right: 30 * request.text.textScaleFactor,
              top: 40 * request.text.textScaleFactor,
              bottom: 60 * request.text.textScaleFactor,
              baseline: 55 * request.text.textScaleFactor,
              direction: TextDirection.ltr,
            ),
          ),
    ];
  }
}

class _LocalScale extends StatelessWidget {
  const _LocalScale({required this.scale});

  final double scale;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,

      child: MediaQuery(
        data: MediaQueryData(textScaleFactor: scale),

        child: const TextWithTrailing(
          text: Text('First\nSecond\nThird', style: TextStyle(fontSize: 16)),

          trailing: Text('11:42'),
        ),
      ),
    );
  }
}

void main() {
  test(
    'retained paragraph measures at its local paint scale and allocation',
    () {
      final native = _LineBoxes();
      final service = CachedIntrinsicMeasurementService(delegate: native);
      final scheduler = DeterministicScheduler();
      final root =
          NativeControlRoot(
              measurementService: service,
              child: const _LocalScale(scale: 1),
            ).createElement()
            ..assignScheduler(scheduler)
            ..updateMeasurementContext(_context)
            ..mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(const BoxConstraints(maxWidth: 200));
      var snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final body = snapshot.nodes.values.singleWhere(
        (node) =>
            node.properties['text'] ==
            const NativeStringValue('First\nSecond\nThird'),
      );
      expect(body.frame.height, 60);
      final identity = body.id;

      for (final scale in [1.6, 1.0]) {
        root.update(
          NativeControlRoot(
            measurementService: service,
            child: _LocalScale(scale: scale),
          ),
        );
        scheduler.flush();
        owner.flushLayout();
        snapshot = root.materialiseIncremental(snapshot);
        final updated = snapshot[identity]!;

        expect(updated.properties['fontSize'], NativeDoubleValue(16 * scale));
        expect(updated.frame.height, 60 * scale);
        expect(
          native.requests.any((r) => r.text.textScaleFactor == scale),
          true,
        );
        expect(
          snapshot.nodes.values.where(
            (n) =>
                n.viewType.value == 'UITextView' ||
                n.viewType.value == 'NativeParagraph',
          ),
          hasLength(2),
        );
      }

      root.layoutNode.layout(const BoxConstraints(maxWidth: 70));
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot[identity]!.frame.width, 70);
      expect(snapshot[identity]!.frame.height, 60);
      expect(native.requests.any((r) => r.text.maxWidth == 70), true);

      root.deactivate();
      root.unmount();
    },
  );
}
