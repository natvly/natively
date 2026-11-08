import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _MetricRecorder extends IntrinsicMeasurementService {
  final requests = <ParagraphMeasurementRequest>[];

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      throw StateError('Ordinary text must use configured native paragraphs.');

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
        MeasurementResult(
          size: Size(40, request.text.fontSize),
          baseline: request.text.fontSize * .75,
        ),
    ];
  }
}

class _NonlinearScaler extends TextScaler {
  const _NonlinearScaler();

  @override
  double scale(double fontSize) =>
      fontSize < 20 ? fontSize * 2 : fontSize * 1.5;

  @override
  double get textScaleFactor =>
      throw StateError('Do not estimate nonlinear scale.');
}

class _ScopedParagraph extends StatelessWidget {
  const _ScopedParagraph({
    this.wrap = false,
    this.align = TextAlign.end,
    this.limit = 2,
    this.color = const Color(0xff112233),
    this.localStyle,
    this.localWrap,
    this.localScale,
    this.rich = false,
  });

  final bool wrap;
  final TextAlign? align;
  final int? limit;
  final Color color;
  final TextStyle? localStyle;
  final bool? localWrap;
  final TextScaler? localScale;
  final bool rich;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,

      child: MediaQuery(
        data: const MediaQueryData(textScaleFactor: 1.6),

        child: DefaultTextStyle(
          style: TextStyle(fontSize: 16, color: color),
          softWrap: wrap,
          textAlign: align,
          maxLines: limit,

          child: rich
              ? Text.rich(
                  const TextSpan(
                    text: 'Small ',
                    children: [
                      TextSpan(text: 'BIG', style: TextStyle(fontSize: 30)),
                    ],
                  ),
                  style: localStyle,
                  softWrap: localWrap,
                  textScaler: localScale,
                )
              : Text(
                  'Garden\nשלום 👩🏽‍🌾',
                  style: localStyle,
                  softWrap: localWrap,
                  textScaler: localScale,
                ),
        ),
      ),
    );
  }
}

class _MergedParagraph extends StatelessWidget {
  const _MergedParagraph({this.limit = 2});

  final int? limit;

  @override
  Widget build(BuildContext context) {
    return DefaultTextStyle(
      style: const TextStyle(fontSize: 18, color: Color(0xff112233)),
      textAlign: TextAlign.right,
      maxLines: limit,

      child: DefaultTextStyle.merge(
        style: const TextStyle(fontWeight: FontWeight.bold),
        softWrap: false,

        child: const Text('Inherited\nparagraph'),
      ),
    );
  }
}

void main() {
  test(
    'overflow modes keep one paragraph and publish matching metric options',
    () {
      final recorder = _MetricRecorder();
      final root =
          NativeControlRoot(
                measurementService: recorder,

                child: const Text(
                  'One\nLong second paragraph',
                  softWrap: false,
                ),
              ).createElement()
              as NativeControlRootElement;
      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      var snapshot = const NativeTreeSnapshot.empty();
      root.layoutNode.layout(
        const BoxConstraints(maxWidth: 100, maxHeight: 40),
      );
      snapshot = root.materialiseIncremental(snapshot);
      final original = snapshot.nodes.values.singleWhere(
        (n) => n.viewType.value != 'UIView',
      );
      expect(original.viewType.value, 'NativeParagraph');

      for (final mode in TextOverflow.values) {
        root.update(
          NativeControlRoot(
            measurementService: recorder,

            child: Text.rich(
              const TextSpan(text: 'One\nLong second paragraph'),
              softWrap: false,
              overflow: mode,
            ),
          ),
        );
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 100, maxHeight: 40),
        );
        snapshot = root.materialiseIncremental(snapshot);
        final current = snapshot.nodes.values.singleWhere(
          (n) => n.viewType.value != 'UIView',
        );
        expect(current.id, original.id);
        expect(current.properties['textOverflow'], NativeIntValue(mode.index));
        expect(recorder.requests.last.overflow, mode.index);
      }

      root.update(
        NativeControlRoot(
          measurementService: recorder,

          child: const Text('One\nLong second paragraph'),
        ),
      );
      root.layoutNode.layout(
        const BoxConstraints(maxWidth: 100, maxHeight: 40),
      );
      snapshot = root.materialiseIncremental(snapshot);
      expect(
        snapshot.nodes.values
            .singleWhere((n) => n.viewType.value != 'UIView')
            .id,
        original.id,
      );
      expect(
        snapshot.nodes.values
            .singleWhere((n) => n.viewType.value != 'UIView')
            .properties['textOverflow'],
        const NativeIntValue(0),
      );
      expect(recorder.requests.last.overflow, 0);
      root.deactivate();
      root.unmount();
    },
  );

  test(
    'merged defaults preserve unspecified values and observe scope clearing',
    () {
      final recorder = _MetricRecorder();
      final scheduler = DeterministicScheduler();
      final root =
          NativeControlRoot(
              measurementService: recorder,

              child: const _MergedParagraph(),
            ).createElement()
            ..assignScheduler(scheduler)
            ..mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      var snapshot = const NativeTreeSnapshot.empty();
      NativeNodeId? identity;

      for (final limit in <int?>[2, null]) {
        root.update(
          NativeControlRoot(
            measurementService: recorder,

            child: _MergedParagraph(limit: limit),
          ),
        );
        scheduler.flush();

        root.layoutNode.layout(const BoxConstraints(maxWidth: 100));
        snapshot = root.materialiseIncremental(snapshot);
        final node = snapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'NativeParagraph',
        );
        identity ??= node.id;

        expect(node.id, identity);
        expect(node.properties['fontSize'], const NativeDoubleValue(18));
        expect(node.properties['fontWeight'], const NativeIntValue(700));
        expect(
          node.properties['textColor'],
          const NativeColorValue(0xff112233),
        );
        expect(node.properties['textSoftWrap'], const NativeBoolValue(false));
        expect(node.properties['textAlign'], const NativeIntValue(1));
        expect(
          node.properties['maxLines'],
          limit == null ? null : NativeIntValue(limit),
        );
        expect(recorder.requests.last.text.maxLines, limit);
      }

      root.deactivate();
      root.unmount();
    },
  );

  test('linear clamp preserves its strategy and unchanged identity', () {
    const scaler = TextScaler.linear(2);

    expect(scaler.clamp(maxScaleFactor: 3), same(scaler));
    expect(scaler.clamp(maxScaleFactor: 1.5), const TextScaler.linear(1.5));
    expect(scaler.clamp(minScaleFactor: 3, maxScaleFactor: 3).scale(16), 48);
    expect(() => scaler.clamp(minScaleFactor: -1), throwsArgumentError);
    expect(() => scaler.clamp(maxScaleFactor: double.nan), throwsArgumentError);
  });

  test(
    'inherited options invalidate metrics and clear on one retained native owner',
    () {
      final recorder = _MetricRecorder();
      final cache = CachedIntrinsicMeasurementService(delegate: recorder);
      final root = NativeControlRoot(
        measurementService: cache,

        child: const _ScopedParagraph(),
      ).createElement()..mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      var snapshot = const NativeTreeSnapshot.empty();
      NativeNodeId? id;
      final cases = [
        (widget: const _ScopedParagraph(), calls: 1),
        (widget: const _ScopedParagraph(color: Color(0xff998877)), calls: 1),
        (widget: const _ScopedParagraph(wrap: true), calls: 2),
        (
          widget: const _ScopedParagraph(wrap: true, limit: null, align: null),
          calls: 3,
        ),
        (
          widget: const _ScopedParagraph(
            wrap: true,
            limit: null,
            align: null,
            rich: true,
          ),
          calls: 4,
        ),
      ];

      for (final entry in cases) {
        root.update(
          NativeControlRoot(measurementService: cache, child: entry.widget),
        );
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 100, maxHeight: 60),
        );
        snapshot = root.materialiseIncremental(snapshot);
        final node = snapshot.nodes.values.singleWhere(
          (n) => n.viewType.value == 'NativeParagraph',
        );
        id ??= node.id;

        expect(node.id, id);
        expect(
          node.properties.containsKey('interactiveSelectionEnabled'),
          isFalse,
        );
        expect(
          node.properties['textSoftWrap'],
          NativeBoolValue(entry.widget.wrap),
        );
        expect(node.properties['textDirection'], const NativeIntValue(0));
        expect(recorder.requests.length, entry.calls);
        expect(recorder.requests.last.text.textScaleFactor, 1);
        expect(recorder.requests.last.text.fontSize, closeTo(25.6, 1e-9));
      }

      expect(snapshot[id!]!.properties.containsKey('textAlign'), false);
      expect(snapshot[id]!.properties.containsKey('maxLines'), false);
      expect(recorder.requests.last.alignment, -1);
      expect(recorder.requests.last.text.runs.map((r) => r.fontSize), [
        closeTo(25.6, 1e-9),
        48,
      ]);
      root.deactivate();
      root.unmount();
    },
  );

  test(
    'nonlinear scaling resolves every rich run and explicit overrides win',
    () {
      final recorder = _MetricRecorder();
      final root = NativeControlRoot(
        measurementService: recorder,

        child: const _ScopedParagraph(
          rich: true,
          localWrap: true,
          localScale: _NonlinearScaler(),
          localStyle: TextStyle(inherit: false, fontSize: 10),
        ),
      ).createElement()..mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(const BoxConstraints(maxWidth: 100));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final properties = snapshot.nodes.values
          .singleWhere((n) => n.viewType.value == 'NativeParagraph')
          .properties;
      final request = recorder.requests.single;

      expect(request.softWrap, true);
      expect(request.text.fontSize, 20);
      expect(request.text.runs.map((r) => r.fontSize), [20, 45]);
      expect(properties.containsKey('textColor'), false);
      expect(
        (properties['text'] as NativeAttributedTextValue).value.runs.map(
          (r) => r.fontSize,
        ),
        [20, 45],
      );
      root.deactivate();
      root.unmount();
    },
  );

  test(
    'zero scale stays zero, invalid scaling rejects and style overflow resolves',
    () {
      expect(
        const Text(
          'Zero',
          textScaler: TextScaler.linear(0),
        ).properties['fontSize'],
        const NativeDoubleValue(0),
      );
      expect(
        () => const Text(
          'Invalid',
          textScaleFactor: 2,
          textScaler: TextScaler.noScaling,
        ).properties,
        throwsArgumentError,
      );
      for (final mode in [
        TextOverflow.fade,
        TextOverflow.ellipsis,
        TextOverflow.visible,
      ]) {
        expect(
          Text('Explicit mode', overflow: mode).properties['textOverflow'],
          NativeIntValue(mode.index),
        );
        expect(
          Text.rich(
            const TextSpan(text: 'Inherited mode'),
            style: TextStyle(overflow: mode),
          ).properties['textOverflow'],
          NativeIntValue(mode.index),
        );
      }
      expect(
        const TextScaler.linear(
          2,
        ).clamp(minScaleFactor: 1, maxScaleFactor: 1.5).scale(16),
        24,
      );
    },
  );
}
