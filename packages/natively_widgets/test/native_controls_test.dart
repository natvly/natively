import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/testing.dart';
import 'package:test/test.dart';

void main() {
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
    'compatible Button replacement invokes latest closure without native change',
    () {
      var first = 0;
      var second = 0;
      final root = NativeControlRoot(
        child: Button(title: 'Press', onPressed: () => first++),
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
          child: Button(title: 'Press', onPressed: () => second++),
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
        second: Button(title: 'B', onPressed: _noop),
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
