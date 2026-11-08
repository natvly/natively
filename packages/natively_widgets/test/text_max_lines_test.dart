import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Measurement extends IntrinsicMeasurementService {
  final requests = <MeasurementRequest>[];

  @override
  MeasurementResult measure(MeasurementRequest request) {
    requests.add(request);
    return MeasurementResult(size: Size(80, request.maxLines == 1 ? 20 : 60));
  }

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) => [for (final request in requests) measure(request.text)];

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();
}

class _LineLimitedContent extends StatelessWidget {
  const _LineLimitedContent({
    required this.limit,
    this.scale = 1,
    this.color = const Color(0xff000000),
    this.rich = true,
  });

  final int? limit;
  final double scale;
  final Color color;
  final bool rich;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(textScaleFactor: scale),

      child: rich
          ? Text.rich(
              TextSpan(
                text: 'Garden ',
                style: TextStyle(fontSize: 16, color: color),

                children: const [
                  TextSpan(
                    text: 'שלום 👩🏽‍🌾\nOnline',
                    style: TextStyle(fontSize: 24),
                  ),
                ],
              ),
              maxLines: limit,
            )
          : Text(
              'Garden שלום 👩🏽‍🌾\nOnline',
              style: TextStyle(fontSize: 16, color: color),
              maxLines: limit,
            ),
    );
  }
}

void main() {
  test('line limits and inherited scale invalidate only their metric keys', () {
    final delegate = _Measurement();
    final service = CachedIntrinsicMeasurementService(delegate: delegate);
    final root = NativeControlRoot(
      measurementService: service,

      child: const _LineLimitedContent(limit: 1),
    ).createElement()..mount(null, null);
    root.layoutNode.attach(LayoutOwner());

    var snapshot = const NativeTreeSnapshot.empty();
    NativeNodeId? labelId;
    final steps = [
      (content: const _LineLimitedContent(limit: 1), calls: 1),
      (
        content: const _LineLimitedContent(limit: 1, color: Color(0xffff0000)),
        calls: 1,
      ),
      (content: const _LineLimitedContent(limit: 2), calls: 2),
      (content: const _LineLimitedContent(limit: 1), calls: 2),
      (content: const _LineLimitedContent(limit: null), calls: 3),
      (content: const _LineLimitedContent(limit: null, scale: 1.6), calls: 4),
      (
        content: const _LineLimitedContent(
          limit: null,
          scale: 1.6,
          rich: false,
        ),
        calls: 5,
      ),
      (content: const _LineLimitedContent(limit: null, scale: 1.6), calls: 5),
    ];

    for (final step in steps) {
      root.update(
        NativeControlRoot(measurementService: service, child: step.content),
      );
      root.layoutNode.layout(
        const BoxConstraints(maxWidth: 80, maxHeight: 100),
      );
      snapshot = root.materialiseIncremental(snapshot);
      final label = snapshot.nodes.values.singleWhere(
        (node) => node.viewType == const NativeViewType('NativeParagraph'),
      );

      labelId ??= label.id;
      expect(label.id, labelId);
      expect(delegate.requests.length, step.calls);
      expect(
        label.properties['maxLines'],
        step.content.limit == null
            ? isNull
            : NativeIntValue(step.content.limit!),
      );
    }

    expect(service.cache.hits, greaterThanOrEqualTo(2));
    expect(delegate.requests[3].runs.map((run) => run.fontSize), [
      closeTo(25.6, 1e-10),
      closeTo(38.4, 1e-10),
    ]);
    final text =
        snapshot[labelId!]!.properties['text'] as NativeAttributedTextValue;
    expect(text.value.runs.map((run) => run.fontSize), [
      closeTo(25.6, 1e-10),
      closeTo(38.4, 1e-10),
    ]);
    expect(text.value.runs.map((run) => run.color), [0xff000000, 0xff000000]);

    root.deactivate();
    root.unmount();
  });

  test(
    'plain and rich Text retain identity while line limits update and clear',
    () {
      for (final rich in [false, true]) {
        final measurement = _Measurement();
        final initial = rich
            ? const Text.rich(
                TextSpan(text: 'Full accessible text'),
                maxLines: 1,
              )
            : const Text('Full accessible text', maxLines: 1);
        final root = NativeControlRoot(
          measurementService: measurement,

          child: initial,
        ).createElement()..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 80, maxHeight: 100),
        );
        var snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final id = snapshot.nodes.values
            .singleWhere(
              (node) =>
                  node.viewType == const NativeViewType('NativeParagraph'),
            )
            .id;
        expect(measurement.requests.last.maxLines, 1);
        expect(snapshot[id]!.properties['maxLines'], const NativeIntValue(1));

        for (final limit in [2, null]) {
          root.update(
            NativeControlRoot(
              measurementService: measurement,

              child: rich
                  ? Text.rich(
                      const TextSpan(text: 'Full accessible text'),
                      maxLines: limit,
                    )
                  : Text('Full accessible text', maxLines: limit),
            ),
          );
          root.layoutNode.layout(
            const BoxConstraints(maxWidth: 80, maxHeight: 100),
          );
          snapshot = root.materialiseIncremental(snapshot);
          expect(
            snapshot.nodes.values
                .singleWhere(
                  (node) =>
                      node.viewType == const NativeViewType('NativeParagraph'),
                )
                .id,
            id,
          );
          expect(measurement.requests.last.maxLines, limit);
          expect(
            snapshot[id]!.properties['maxLines'],
            limit == null ? isNull : NativeIntValue(limit),
          );
        }
        root.deactivate();
        root.unmount();
      }
    },
  );

  test('invalid line counts reject before native materialization', () {
    for (final limit in [0, -1, 0x80000000]) {
      expect(
        () => Text('Invalid', maxLines: limit).properties,
        throwsArgumentError,
      );
      expect(
        () => Text.rich(
          const TextSpan(text: 'Invalid'),
          maxLines: limit,
        ).properties,
        throwsArgumentError,
      );
    }
  });
}
