import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/testing.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

void main() {
  for (final scroll in [false, true]) {
    for (final rich in [false, true]) {
      test(
        'retained ${rich ? 'rich' : 'plain'} Text scale cycle in '
        '${scroll ? 'ListView' : 'Column'} keeps measurement and frames aligned',
        () {
          const status = 'A longer status that wraps onto additional lines';
          final requests = <MeasurementRequest>[];
          final delegate = FakeIntrinsicMeasurementService()
            ..setHandler((request) {
              requests.add(request);
              expect(request.maxWidth, 140);
              expect(request.textScaleFactor, 1.0);
              final scale = request.fontSize / 14;
              if (request.runs.isNotEmpty) {
                expect(request.runs.single.fontSize, request.fontSize);
              }
              // Independent fixture: a single line and a wrapping status line.
              return MeasurementResult(
                size: request.content == 'Short'
                    ? Size(35 * scale, 20 * scale)
                    : Size(140, scale == 1 ? 40 : 90),
              );
            });
          final service = CachedIntrinsicMeasurementService(
            delegate: delegate,
            cache: MeasurementCache(),
          );
          final scheduler = DeterministicScheduler();
          final root = NativeControlRoot(
            measurementService: service,
            child: _TextScaleRows(
              scale: 1,
              scroll: scroll,
              rich: rich,
              status: status,
            ),
          ).createElement();
          root.assignScheduler(scheduler);
          root.mount(null, null);
          final owner = LayoutOwner();
          root.layoutNode.attach(owner);
          root.layoutNode.layout(BoxConstraints.tight(const Size(140, 400)));
          var snapshot = root.materialiseIncremental(
            const NativeTreeSnapshot.empty(),
          );
          final elements = <Element>[];
          void collect(Element element) {
            if (element.widget is Text) elements.add(element);
            element.visitChildren(collect);
          }

          collect(root);
          final column = elements.first.parent as LayoutElement;
          expect(column.layoutNode.size, Size(140, scroll ? 60 : 400));
          final textIds = snapshot.nodes.values
              .where(
                (node) =>
                    node.viewType == const NativeViewType('NativeParagraph'),
              )
              .map((node) => node.id)
              .toList();
          expect(requests.length, 2);
          expect(snapshot[textIds[0]]!.frame.height, 20);
          expect(snapshot[textIds[1]]!.frame.height, 40);

          for (final scale in [1.5, 1.0]) {
            root.update(
              NativeControlRoot(
                measurementService: service,
                child: _TextScaleRows(
                  scale: scale,
                  scroll: scroll,
                  rich: rich,
                  status: status,
                ),
              ),
            );
            scheduler.flush();
            owner.flushLayout();
            snapshot = root.materialiseIncremental(snapshot);
            final short = snapshot[textIds[0]]!;
            final long = snapshot[textIds[1]]!;
            expect(short.frame.height, scale == 1 ? 20 : 30);
            expect(long.frame.height, scale == 1 ? 40 : 90);
            expect(long.frame.top, short.frame.bottom);
            expect(
              column.layoutNode.size,
              Size(140, scroll ? (scale == 1 ? 60 : 120) : 400),
            );
            if (!rich) {
              expect(
                short.properties['fontSize'],
                NativeDoubleValue(14 * scale),
              );
              expect(
                long.properties['fontSize'],
                NativeDoubleValue(14 * scale),
              );
            }
            expect(root.changeSet.propertyChangedNodeIds, contains(long.id));
            final retained = <Element>[];
            void collectRetained(Element element) {
              if (element.widget is Text) retained.add(element);
              element.visitChildren(collectRetained);
            }

            collectRetained(root);
            expect(retained, orderedEquals(elements));
            expect(root.changeSet.isFullRebuild, isFalse);
          }
          expect(
            requests.length,
            4,
            reason: 'Returning to 1.0 reuses the native measurement cache',
          );

          root.update(
            NativeControlRoot(
              measurementService: service,
              textScaleFactor: 2,
              child: _TextScaleRows(
                scale: 1,
                scroll: scroll,
                rich: rich,
                status: status,
              ),
            ),
          );
          scheduler.flush();
          owner.flushLayout();
          snapshot = root.materialiseIncremental(snapshot);
          expect(
            snapshot[textIds[0]]!.frame.height,
            20,
            reason:
                'An explicit local scale remains authoritative over root scale',
          );
          expect(requests.length, 4);
        },
      );
    }
  }

  test(
    'measured text under unchanged tight geometry materializes only itself',
    () {
      final service = FakeIntrinsicMeasurementService()
        ..setHandler((_) => const MeasurementResult(size: Size(60, 18)));
      final root = NativeControlRoot(
        measurementService: service,
        child: const Text('Count: 0'),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.update(
        NativeControlRoot(
          measurementService: service,
          child: const Text('Count: 1'),
        ),
      );
      owner.flushLayout();
      final after = root.materialiseIncremental(before);
      expect(root.materializedNodeCount, 1);
      expect(
        after[const NativeNodeId(1)]!.frame,
        before[const NativeNodeId(1)]!.frame,
      );
      expect(
        identical(after[const NativeNodeId(0)], before[const NativeNodeId(0)]),
        isTrue,
      );
    },
  );

  test(
    'compatible FixedActionLeaf replacement invokes latest closure without native change',
    () {
      var first = 0;
      var second = 0;
      final root = NativeControlRoot(
        child: FixedActionLeaf(label: 'Press', onPressed: () => first++),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'onPressed',
        ),
      );
      root.update(
        NativeControlRoot(
          child: FixedActionLeaf(label: 'Press', onPressed: () => second++),
        ),
      );
      final after = root.materialiseIncremental(before);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'onPressed',
        ),
      );
      expect(first, 1);
      expect(second, 1);
      expect(root.changeSet.isEmpty, isTrue);
      expect(identical(before, after), isTrue);
    },
  );
  test(
    'virtual padding geometry changes materialize only affected native frames',
    () {
      final root = const NativeControlRoot(
        child: Padding(padding: EdgeInsets.all(10), child: Text('a')),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.update(
        const NativeControlRoot(
          child: Padding(padding: EdgeInsets.all(20), child: Text('a')),
        ),
      );
      owner.flushLayout();
      final after = root.materialiseIncremental(before);
      expect(after.nodeCount, 2);
      expect(
        after[const NativeNodeId(1)]!.frame,
        const Rect.fromLTWH(20, 20, 160, 60),
      );
      expect(root.changeSet.isFullRebuild, isFalse);
      expect(root.changeSet.frameChangedNodeIds, {const NativeNodeId(1)});
      expect(root.materializedNodeCount, 1);
      expect(
        identical(after[const NativeNodeId(0)], before[const NativeNodeId(0)]),
        isTrue,
      );
    },
  );
  test('failed commit base can be retried after dirty flags were consumed', () {
    final root = const NativeControlRoot(child: Text('a')).createElement();
    root.mount(null, null);
    root.layoutNode.layout(BoxConstraints.tight(const Size(200, 50)));
    final before = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.update(const NativeControlRoot(child: Text('b')));
    final desired = root.materialiseIncremental(before);
    final retried = root.materialiseIncremental(before);
    expect(retried, desired);
    expect(root.changeSet.isFullRebuild, isTrue);
  });
  test(
    'native materialisation rejects unresolved layout geometry explicitly',
    () {
      final root = const NativeControlRoot(child: Text('a')).createElement();
      root.mount(null, null);

      expect(
        () => root.materialiseIncremental(const NativeTreeSnapshot.empty()),
        throwsA(
          isA<StateError>().having(
            (error) => error.toString(),
            'message',
            contains('Layout must complete successfully'),
          ),
        ),
      );
    },
  );

  test(
    'native measurement is never guessed under loose or unbounded constraints',
    () {
      for (final constraints in [
        const BoxConstraints(),
        const BoxConstraints(maxWidth: 200, maxHeight: 50),
      ]) {
        final root = const NativeControlRoot(child: Text('a')).createElement();
        root.mount(null, null);
        expect(() => root.layoutNode.layout(constraints), throwsStateError);
      }
    },
  );
  test('fixed fixture rejects incompatible constraints', () {
    final root = const NativeControlRoot(
      child: Phase4VerticalFixture(
        first: Text('A'),
        second: FixedActionLeaf(label: 'B', onPressed: _noop),
      ),
    ).createElement();
    root.mount(null, null);
    expect(
      () => root.layoutNode.layout(BoxConstraints.tight(const Size(100, 50))),
      throwsStateError,
    );
  });

  group('Text effective metric style', () {
    test(
      'default Text emits the same effective metric defaults it measures',
      () {
        const text = Text('Hello');
        expect(text.properties['fontSize'], const NativeDoubleValue(14.0));
        expect(text.properties['fontWeight'], const NativeIntValue(400));
        expect(text.properties['fontStyle'], const NativeIntValue(0));
        expect(text.properties.containsKey('fontFamily'), isFalse);
      },
    );

    test('color is excluded from canonical measurement identity', () {
      const black = TextStyle(fontSize: 16.0, color: Colors.black);
      const red = TextStyle(fontSize: 16.0, color: Colors.red);
      expect(black.metricsIdentity, red.metricsIdentity);
      expect(black.hasSameMetrics(red), isTrue);
    });
  });
}

void _noop() {}

class _TextScaleRows extends StatelessWidget {
  const _TextScaleRows({
    required this.scale,
    required this.scroll,
    required this.rich,
    required this.status,
  });

  final double scale;
  final bool scroll;
  final bool rich;
  final String status;

  @override
  Widget build(BuildContext context) {
    // Exercise both a const retained Text and a fresh widget with unchanged
    // content, whose inherited property update must still reach native views.
    final plain = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [const Text('Short'), Text(status)],
    );
    final attributed = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text.rich(TextSpan(text: 'Short')),
        Text.rich(TextSpan(text: status)),
      ],
    );
    final rows = rich ? attributed : plain;
    return MediaQuery(
      data: MediaQueryData(textScaleFactor: scale),
      child: scroll
          ? ListView(padding: EdgeInsets.zero, children: [rows])
          : rows,
    );
  }
}
