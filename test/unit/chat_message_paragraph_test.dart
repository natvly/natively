import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/domain/chat_message.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/widgets/message_paragraph.dart';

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
            paragraph: _finalLine(request),
          ),
    ];
  }

  NativeParagraphMetrics _finalLine(ParagraphMeasurementRequest request) {
    final text = request.text;
    final scale = text.textScaleFactor;
    final extent = text.content.endsWith('\n') ? 0.0 : 30 * scale;
    final width = text.maxWidth;
    final rtl = request.direction == TextDirection.rtl;

    return NativeParagraphMetrics(
      left: rtl ? width - extent : 0,
      right: rtl ? width : extent,
      top: 40 * scale,
      bottom: 60 * scale,
      baseline: 55 * scale,
      direction: TextDirection.ltr,
    );
  }
}

class _LocalScale extends StatelessWidget {
  const _LocalScale({
    required this.scale,
    this.direction = TextDirection.ltr,
    this.text = 'First\nSecond\nThird',
  });

  final double scale;
  final TextDirection direction;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: direction,

      child: MediaQuery(
        data: MediaQueryData(textScaleFactor: scale),

        child: Theme(
          data: const ThemeData(brightness: .light),

          child: MessageParagraph(
            message: ChatMessage(
              id: 'fixture',
              text: text,
              outgoing: false,
              day: 'Today',
              time: '11:42',
            ),
          ),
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
      final footer = snapshot.nodes.values.singleWhere(
        (node) => node.properties['text'] == const NativeStringValue('11:42'),
      );
      expect(footer.frame.left - body.frame.left, 60);
      expect(footer.frame.top - body.frame.top, 46);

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

      root.layoutNode.layout(const BoxConstraints(maxWidth: 61));
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot[identity]!.frame.width, 45);
      expect(snapshot[identity]!.frame.height, 60);
      expect(native.requests.any((r) => r.text.maxWidth == 45), true);
      expect(
        snapshot[footer.id]!.frame.left - snapshot[identity]!.frame.left,
        25,
      );
      expect(
        snapshot[footer.id]!.frame.top - snapshot[identity]!.frame.top,
        66,
      );

      root.update(
        NativeControlRoot(
          measurementService: service,
          child: const _LocalScale(scale: 1, direction: TextDirection.rtl),
        ),
      );
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot[footer.id]!.frame.left, snapshot[identity]!.frame.left);
      expect(
        snapshot[footer.id]!.frame.top - snapshot[identity]!.frame.top,
        66,
      );

      root.update(
        NativeControlRoot(
          measurementService: service,
          child: const _LocalScale(
            scale: 1,
            direction: TextDirection.rtl,
            text: 'First\nSecond\n',
          ),
        ),
      );
      scheduler.flush();
      owner.flushLayout();
      snapshot = root.materialiseIncremental(snapshot);
      expect(snapshot[footer.id]!.frame.left, snapshot[identity]!.frame.left);
      expect(
        snapshot[footer.id]!.frame.top - snapshot[identity]!.frame.top,
        46,
      );

      root.deactivate();
      root.unmount();
    },
  );
}
