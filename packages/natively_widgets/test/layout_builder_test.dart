import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  test(
    'builds at layout and retains the sized child State and native leaf',
    () {
      final seen = <BoxConstraints>[];
      final states = <State>[];
      final fixture = _Fixture(
        LayoutBuilder(
          builder: (context, constraints) {
            seen.add(constraints);
            return _RetainedBox(
              width: constraints.maxWidth / 2,
              onBuild: states.add,
            );
          },
        ),
      );
      expect(seen, isEmpty);

      fixture.flush();
      expect(seen, [const BoxConstraints(maxWidth: 320, maxHeight: 200)]);
      final first = fixture.leaf;
      expect(first.frame.width, 160);
      expect(first.frame.height, 24);
      expect(first.frame.left, 80);
      expect(first.frame.top, 88);

      fixture.flush();
      expect(seen, hasLength(1));

      fixture.resize(240);
      fixture.flush();
      expect(seen.last, const BoxConstraints(maxWidth: 240, maxHeight: 200));
      expect(seen, hasLength(2));
      expect(states, hasLength(2));
      expect(states.last, same(states.first));
      expect(fixture.leaf.id, first.id);
      expect(fixture.leaf.frame.width, 120);
      expect(fixture.leaf.frame.left, 60);
    },
  );

  for (final direction in Axis.values) {
    test('preserves the unbounded main axis in a $direction Flex', () {
      BoxConstraints? seen;
      final fixture = _Fixture(
        Flex(
          direction: direction,
          textDirection: TextDirection.ltr,

          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                seen = constraints;
                return const SizedBox(
                  width: 37,
                  height: 23,

                  child: DecoratedBox(decoration: BoxDecoration()),
                );
              },
            ),
          ],
        ),
      );
      fixture.flush();

      expect(seen!.hasBoundedWidth, direction == Axis.vertical);
      expect(seen!.hasBoundedHeight, direction == Axis.horizontal);
      expect(fixture.leaf.frame.width, 37);
      expect(fixture.leaf.frame.height, 23);
    });
  }

  test('a compatible update consults updateShouldRebuild', () {
    final calls = <int>[];
    _SelectiveLayoutBuilder configure(int value, bool rebuild) {
      return _SelectiveLayoutBuilder(
        rebuild: rebuild,
        builder: (_, _) {
          calls.add(value);
          return const _Box(width: 37);
        },
      );
    }

    final fixture = _Fixture(configure(1, true));
    fixture.flush();
    fixture.update(configure(2, false));
    fixture.flush();
    expect(calls, [1]);

    fixture.resize(240);
    fixture.flush();
    expect(calls, [1, 2]);

    fixture.update(configure(3, true));
    expect(calls, [1, 2]);
    fixture.flush();
    expect(calls, [1, 2, 3]);
  });

  test('nested builders see updated dependencies in the same layout', () {
    final calls = <String>[];
    final inner = LayoutBuilder(
      builder: (context, constraints) {
        final data = MediaQuery.of(context);
        calls.add('inner ${data.padding.left}');
        return const _Box(width: 37);
      },
    );

    LayoutBuilder configure(double inset) {
      return LayoutBuilder(
        builder: (context, constraints) {
          calls.add('outer ${constraints.maxWidth}');
          return MediaQuery(
            data: MediaQueryData(padding: EdgeInsets.only(left: inset)),

            child: inner,
          );
        },
      );
    }

    final fixture = _Fixture(configure(11));
    fixture.flush();
    final first = fixture.leaf;
    fixture.update(configure(17));
    fixture.flush();

    expect(calls, ['outer 320.0', 'inner 11.0', 'outer 320.0', 'inner 17.0']);
    expect(fixture.leaf.id, first.id);
  });

  test('a failed callback leaves the committed snapshot until fresh input', () {
    final fixture = _Fixture(
      LayoutBuilder(builder: (_, _) => const _Box(width: 50)),
    );
    fixture.flush();
    final first = fixture.leaf;
    final committed = fixture.engine.committedSnapshot;
    final error = StateError('builder error');
    var calls = 0;

    fixture.update(
      LayoutBuilder(
        builder: (_, _) {
          calls++;
          throw error;
        },
      ),
    );
    expect(fixture.flush, throwsA(same(error)));
    expect(fixture.engine.committedSnapshot, same(committed));
    expect(fixture.transport.batches, hasLength(1));

    fixture.flush();
    expect(calls, 1);
    expect(fixture.engine.committedSnapshot, same(committed));

    fixture.update(LayoutBuilder(builder: (_, _) => const _Box(width: 80)));
    fixture.flush();
    expect(fixture.leaf.id, first.id);
    expect(fixture.leaf.frame.width, 80);
    expect(fixture.transport.batches, hasLength(2));
  });

  test('a failed incompatible child leaves no defunct slot during retry', () {
    final fixture = _Fixture(
      LayoutBuilder(builder: (_, _) => const _Box(width: 50)),
    );
    fixture.flush();
    final committed = fixture.engine.committedSnapshot;

    fixture.update(LayoutBuilder(builder: (_, _) => const _BrokenChild()));
    expect(fixture.flush, throwsStateError);
    expect(fixture.engine.committedSnapshot, same(committed));

    fixture.update(LayoutBuilder(builder: (_, _) => const _Box(width: 80)));
    fixture.flush();
    expect(fixture.leaf.frame.width, 80);

    fixture.update(const SizedBox.shrink());
    fixture.flush();
    expect(fixture.engine.committedSnapshot.rootNode!.children, isEmpty);
  });
}

class _Fixture {
  _Fixture(Widget child) {
    engine = NativelyEngine(layoutOwner: owner, consumer: transport);
    root =
        NativeControlRoot(
            measurementService: _Measurement(),

            child: Center(child: child),
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      materialiseIncrementalCallback: (_, previous) {
        final snapshot = root.materialiseIncremental(previous);
        return NativeMaterializationResult(
          snapshot: snapshot,
          changeSet: root.changeSet,
        );
      },
    );
    owner.rootNode = root.layoutNode;
    resize(320);
    addTearDown(() {
      owner.rootNode = null;
      root.deactivate();
      root.unmount();
    });
  }

  final owner = LayoutOwner();
  final transport = _Transport();
  late final NativeControlRootElement root;
  late final NativelyEngine engine;

  NativeNode get leaf {
    final snapshot = engine.committedSnapshot;
    return snapshot[snapshot.rootNode!.children.single]!;
  }

  void resize(double width) {
    owner.stageRootConstraints(
      BoxConstraints.tightFor(width: width, height: 200),
    );
  }

  void update(Widget child) {
    root.update(
      NativeControlRoot(
        measurementService:
            (root.widget as NativeControlRoot).measurementService,

        child: Center(child: child),
      ),
    );
  }

  void flush() => engine.flush();
}

class _Transport implements MutationConsumer {
  final batches = <MutationBatch>[];

  @override
  void consume(MutationBatch batch) => batches.add(batch);
}

class _Measurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measure(MeasurementRequest request) {
    throw StateError('A box-only layout should require no native measurement.');
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();
}

class _SelectiveLayoutBuilder extends LayoutBuilder {
  const _SelectiveLayoutBuilder({
    required this.rebuild,
    required super.builder,
  });

  final bool rebuild;

  @override
  bool updateShouldRebuild(LayoutBuilder oldWidget) => rebuild;
}

class _BrokenChild extends StatelessWidget {
  const _BrokenChild();

  @override
  Widget build(BuildContext context) => throw StateError('child mount error');
}

class _Box extends StatelessWidget {
  const _Box({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: 24,

      child: const DecoratedBox(decoration: BoxDecoration()),
    );
  }
}

class _RetainedBox extends StatefulWidget {
  const _RetainedBox({required this.width, required this.onBuild});

  final double width;
  final void Function(State) onBuild;

  @override
  State<_RetainedBox> createState() => _RetainedBoxState();
}

class _RetainedBoxState extends State<_RetainedBox> {
  @override
  Widget build(BuildContext context) {
    widget.onBuild(this);
    return _Box(width: widget.width);
  }
}
