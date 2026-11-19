import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Measurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      measure(request.text);

  final progress = <ProgressIndicatorMeasurementRequest>[];
  @override
  MeasurementResult measure(MeasurementRequest r) =>
      MeasurementResult(size: Size(r.content.length * 8, 20));
  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> r) =>
      r.map(measure).toList();
  @override
  List<MeasurementResult> measureProgressBatch(
    List<ProgressIndicatorMeasurementRequest> r,
  ) => [for (final request in r) _progress(request)];
  MeasurementResult _progress(ProgressIndicatorMeasurementRequest request) {
    request.validate();
    progress.add(request);
    return MeasurementResult(
      size: Size(
        20.clamp(request.minWidth, request.maxWidth).toDouble(),
        20.clamp(request.minHeight, request.maxHeight).toDouble(),
      ),
    );
  }

  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) {
    request.validate();
    return MeasurementResult(size: Size(request.width, 64));
  }
}

class _Consumer implements MutationConsumer {
  int batches = 0;
  final history = <MutationBatch>[];

  @override
  void consume(MutationBatch batch) {
    batches++;
    history.add(batch);
  }
}

class _Fixture {
  _Fixture(
    Widget content, {
    int platform = 2,
    int progress = 1,
    int passive = 1,
    _Consumer? consumer,
    _Measurement? measurement,
  }) : consumer = consumer ?? _Consumer(),
       measurement = measurement ?? _Measurement() {
    engine = NativelyEngine(layoutOwner: owner, consumer: this.consumer);
    root = wrap(content).createElement()
      ..assignScheduler(engine.dirtyQueue)
      ..updateMeasurementContext(
        ConfiguredButtonMeasurementContext(
          platform: platform,
          mappingVersion: platform == 1 ? 1 : 3,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'progress-test',
          circularProgressVersion: progress,
          passiveAppBarActionsVersion: passive,
          appBarSubtreeVersion: 1,
          staticAppBarMeasurementVersion: 5,
        ),
      );
    root.mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer(root.materialise);
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(
      const BoxConstraints(maxWidth: 400, maxHeight: 800),
    );
    engine.flush();
  }
  final owner = LayoutOwner();
  final _Measurement measurement;
  final _Consumer consumer;
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  NativeControlRoot wrap(Widget child) => NativeControlRoot(
    measurementService: measurement,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: child,
      ),
    ),
  );

  void update(Widget content) {
    root.update(wrap(content));
    engine.flush();
  }

  Iterable<NativeNode> get nodes => engine.committedSnapshot.nodes.values;
  NativeNode get indicator =>
      nodes.singleWhere((n) => n.viewType.value == 'NativeCircularProgress');
}

void main() {
  for (final platform in [1, 2]) {
    test(
      '$platform layout overrides preserve parent offers and intrinsic sizing',
      () {
        for (final offer in [
          (
            constraints: const BoxConstraints(maxWidth: 400, maxHeight: 800),
            padded: const Size(20, 20),
            outer: const Size(24, 24),
            cleared: const Size(20, 20),
          ),
          (
            constraints: const BoxConstraints(maxWidth: 15, maxHeight: 17),
            padded: const Size(11, 13),
            outer: const Size(15, 17),
            cleared: const Size(15, 17),
          ),
          (
            constraints: const BoxConstraints.tightFor(width: 60, height: 50),
            padded: const Size(56, 46),
            outer: const Size(60, 50),
            cleared: const Size(60, 50),
          ),
          (
            constraints: const BoxConstraints.tightFor(width: 0, height: 0),
            padded: Size.zero,
            outer: Size.zero,
            cleared: Size.zero,
          ),
        ]) {
          final f = _Fixture(
            const CircularProgressIndicator(),
            platform: platform,
          );
          final id = f.indicator.id;
          final previousBatches = f.consumer.history.length;
          f.owner.stageRootConstraints(offer.constraints);
          f.update(const CircularProgressIndicator(padding: EdgeInsets.all(2)));
          expect(f.indicator.frame.size, offer.padded);
          expect(f.indicator.frame.left, 2);
          expect(f.indicator.frame.top, 2);
          expect(f.root.layoutNode.size, offer.outer);
          f.update(const CircularProgressIndicator());
          expect(f.indicator.frame.size, offer.cleared);
          expect(f.indicator.frame.left, 0);
          expect(f.indicator.frame.top, 0);
          expect(f.root.layoutNode.size, offer.cleared);
          expect(f.indicator.id, id);
          final changes = f.consumer.history
              .skip(previousBatches)
              .expand((b) => b.mutations);
          expect(changes.whereType<CreateNodeMutation>(), isEmpty);
          expect(changes.whereType<DeleteNodeMutation>(), isEmpty);
        }
      },
    );

    test(
      '$platform live direction changes reposition the retained progress',
      () {
        final f = _Fixture(
          const Directionality(
            textDirection: TextDirection.ltr,
            child: CircularProgressIndicator(
              padding: EdgeInsetsDirectional.fromSTEB(7, 11, 13, 17),
            ),
          ),
          platform: platform,
        );
        final id = f.indicator.id;
        for (final direction in [TextDirection.rtl, TextDirection.ltr]) {
          f.update(
            Directionality(
              textDirection: direction,
              child: const CircularProgressIndicator(
                padding: EdgeInsetsDirectional.fromSTEB(7, 11, 13, 17),
              ),
            ),
          );
          expect(f.indicator.id, id);
          expect(
            f.indicator.frame.left,
            direction == TextDirection.rtl ? 13 : 7,
          );
          expect(f.indicator.frame.top, 11);
          expect(f.root.layoutNode.size, const Size(40, 48));
        }
      },
    );

    for (final direction in TextDirection.values) {
      for (final scenario in ['padding', 'constraints', 'combined']) {
        test(
          '$platform $direction $scenario layout updates retain progress',
          () {
            const inset = EdgeInsetsDirectional.fromSTEB(7, 11, 13, 17);
            const small = BoxConstraints.tightFor(width: 30, height: 24);
            const large = BoxConstraints.tightFor(width: 42, height: 28);
            // Expectations come from the fake native intrinsic 20 x 20 and
            // independently specified padding/constraints, not layout helpers.
            final steps = switch (scenario) {
              'padding' => [
                (padding: null, constraints: null, size: const Size(20, 20)),
                (padding: inset, constraints: null, size: const Size(40, 48)),
                (
                  padding: const EdgeInsets.all(2),
                  constraints: null,
                  size: const Size(24, 24),
                ),
                (padding: null, constraints: null, size: const Size(20, 20)),
              ],
              'constraints' => [
                (padding: null, constraints: null, size: const Size(20, 20)),
                (padding: null, constraints: small, size: const Size(30, 24)),
                (padding: null, constraints: large, size: const Size(42, 28)),
                (padding: null, constraints: null, size: const Size(20, 20)),
              ],
              _ => [
                (padding: null, constraints: null, size: const Size(20, 20)),
                (padding: inset, constraints: small, size: const Size(50, 52)),
                (
                  padding: const EdgeInsets.all(2),
                  constraints: large,
                  size: const Size(46, 32),
                ),
                (padding: inset, constraints: large, size: const Size(62, 56)),
                (padding: inset, constraints: null, size: const Size(40, 48)),
                (padding: inset, constraints: small, size: const Size(50, 52)),
                (padding: null, constraints: small, size: const Size(30, 24)),
                (padding: null, constraints: null, size: const Size(20, 20)),
              ],
            };
            final f = _Fixture(
              Directionality(
                textDirection: direction,
                child: const CircularProgressIndicator(),
              ),
              platform: platform,
              progress: 2,
            );
            final id = f.indicator.id;
            for (var i = 0; i < steps.length; i++) {
              final step = steps[i];
              final previousBatches = f.consumer.history.length;
              f.update(
                Directionality(
                  textDirection: direction,
                  child: CircularProgressIndicator(
                    padding: step.padding,
                    constraints: step.constraints,
                    androidVariant: i.isOdd
                        ? AndroidCircularProgressVariant.wavy
                        : null,
                    iosStyle: i.isOdd ? IOSActivityIndicatorStyle.large : null,
                    color: i.isOdd ? const Color(0xff123456) : null,
                    value: i.isOdd ? .25 : null,
                    semanticsLabel: 'Step $i',
                    semanticsValue: 'Status $i',
                  ),
                ),
              );
              final node = f.indicator;
              final changes = f.consumer.history
                  .skip(previousBatches)
                  .expand((batch) => batch.mutations)
                  .toList();
              expect(node.id, id, reason: '$scenario step $i');
              expect(changes.whereType<CreateNodeMutation>(), isEmpty);
              expect(changes.whereType<DeleteNodeMutation>(), isEmpty);
              expect(changes.whereType<RemoveChildMutation>(), isEmpty);
              final padded = step.padding != null;
              final directional = identical(step.padding, inset);
              expect(
                node.frame.left,
                !padded
                    ? 0
                    : directional
                    ? (direction == TextDirection.ltr ? 7 : 13)
                    : 2,
              );
              expect(
                node.frame.top,
                !padded
                    ? 0
                    : directional
                    ? 11
                    : 2,
              );
              expect(
                node.frame.size,
                step.constraints == small
                    ? const Size(30, 24)
                    : step.constraints == large
                    ? const Size(42, 28)
                    : const Size(20, 20),
              );
              expect(f.root.layoutNode.size, step.size);
              expect(
                node.properties['progressColor'],
                i.isOdd ? const NativeValue.color(0xff123456) : null,
              );
              expect(
                node.properties['progressValue'],
                platform == 2 && i.isOdd ? const NativeValue.double(.25) : null,
              );
              expect(
                node.properties['semanticsLabel'],
                NativeValue.string('Step $i'),
              );
              expect(
                node.properties['semanticsValue'],
                NativeValue.string('Status $i'),
              );
              expect(
                node.properties['progressAndroidVariant'],
                platform == 2 && i.isOdd
                    ? const NativeValue.string('wavy')
                    : null,
              );
              expect(
                node.properties['progressIOSStyle'],
                platform == 1 && i.isOdd
                    ? const NativeValue.string('large')
                    : null,
              );
            }
          },
        );
      }
    }

    test(
      '$platform explicit progress key replacement replaces native identity',
      () {
        final f = _Fixture(
          const CircularProgressIndicator(key: ValueKey('a')),
          platform: platform,
        );
        final old = f.indicator.id;
        f.update(
          const CircularProgressIndicator(
            key: ValueKey('a'),
            padding: EdgeInsets.all(3),
          ),
        );
        expect(f.indicator.id, old);
        final previousBatches = f.consumer.history.length;
        f.update(const CircularProgressIndicator(key: ValueKey('b')));
        expect(f.indicator.id, isNot(old));
        final changes = f.consumer.history
            .skip(previousBatches)
            .expand((b) => b.mutations);
        expect(
          changes.whereType<DeleteNodeMutation>().map((m) => m.id),
          contains(old),
        );
        expect(
          changes.whereType<CreateNodeMutation>().map((m) => m.id),
          contains(f.indicator.id),
        );
      },
    );
  }

  test('platform selectors are independent, retained and cleared', () {
    for (final platform in [1, 2]) {
      final f = _Fixture(
        const CircularProgressIndicator(
          androidVariant: AndroidCircularProgressVariant.wavy,
          iosStyle: IOSActivityIndicatorStyle.large,
          semanticsLabel: 'Loading',
        ),
        platform: platform,
        progress: 2,
      );
      final id = f.indicator.id;
      expect(
        f.indicator.properties['progressMappingVersion'],
        const NativeValue.int(2),
      );
      expect(
        f.indicator.properties['progressAndroidVariant'],
        platform == 2 ? const NativeValue.string('wavy') : null,
      );
      expect(
        f.indicator.properties['progressIOSStyle'],
        platform == 1 ? const NativeValue.string('large') : null,
      );
      expect(f.measurement.progress.last.androidVariant, platform == 2 ? 2 : 0);
      expect(f.measurement.progress.last.iosStyle, platform == 1 ? 2 : 0);
      f.update(
        const CircularProgressIndicator(
          androidVariant: AndroidCircularProgressVariant.flat,
          iosStyle: IOSActivityIndicatorStyle.medium,
        ),
      );
      expect(f.indicator.id, id);
      f.update(const CircularProgressIndicator());
      expect(f.indicator.id, id);
      expect(
        f.indicator.properties['progressMappingVersion'],
        const NativeValue.int(1),
      );
      expect(
        f.indicator.properties.containsKey('progressAndroidVariant'),
        false,
      );
      expect(f.indicator.properties.containsKey('progressIOSStyle'), false);
    }
  });

  test('inactive selector is normalized before capability and measurement', () {
    final android = _Fixture(
      const CircularProgressIndicator(
        iosStyle: IOSActivityIndicatorStyle.large,
      ),
    );
    final ios = _Fixture(
      const CircularProgressIndicator(
        androidVariant: AndroidCircularProgressVariant.wavy,
      ),
      platform: 1,
    );
    for (final f in [android, ios]) {
      expect(f.measurement.progress.last.mappingVersion, 1);
      expect(
        f.indicator.properties['progressMappingVersion'],
        const NativeValue.int(1),
      );
    }
  });

  test('old host rejects active selectors before fitting or publication', () {
    for (final platform in [1, 2]) {
      final consumer = _Consumer();
      final measurement = _Measurement();
      expect(
        () => _Fixture(
          const CircularProgressIndicator(
            androidVariant: AndroidCircularProgressVariant.wavy,
            iosStyle: IOSActivityIndicatorStyle.large,
          ),
          platform: platform,
          consumer: consumer,
          measurement: measurement,
        ),
        throwsUnsupportedError,
      );
      expect(consumer.batches, 0);
      expect(measurement.progress, isEmpty);
    }
  });
  test(
    'clamp and clear retain identity without events or synthetic defaults',
    () {
      final f = _Fixture(
        const CircularProgressIndicator(value: 2, color: Color(0xff112233)),
      );
      final id = f.indicator.id;
      expect(
        f.indicator.properties['progressValue'],
        const NativeValue.double(1),
      );
      expect(f.indicator.eventTypes, isEmpty);
      f.update(const CircularProgressIndicator(value: -.5));
      expect(f.indicator.id, id);
      expect(
        f.indicator.properties['progressValue'],
        const NativeValue.double(0),
      );
      expect(f.indicator.properties.containsKey('progressColor'), isFalse);
      f.update(const CircularProgressIndicator());
      expect(f.indicator.id, id);
      expect(f.indicator.properties.containsKey('progressValue'), isFalse);
    },
  );

  test('explicit padding surrounds constrained native leaf', () {
    final f = _Fixture(
      const CircularProgressIndicator(
        constraints: BoxConstraints.tightFor(width: 30, height: 24),
        padding: EdgeInsets.fromLTRB(2, 3, 4, 5),
      ),
    );
    expect(f.indicator.frame.size, const Size(30, 24));
    expect(f.indicator.frame.left, 2);
    expect(f.indicator.frame.top, 3);
    expect(f.measurement.progress.last.minWidth, 30);
  });

  test('shared numeric styling normalizes to truthful UIKit activity', () {
    for (final platform in [1, 2]) {
      final f = _Fixture(
        const CircularProgressIndicator(),
        platform: platform,
        progress: 2,
      );
      final id = f.indicator.id;
      for (final value in <double?>[.4, null, 2, -.5, null]) {
        f.update(
          CircularProgressIndicator(
            value: value,
            backgroundColor: const Color(0xffdddddd),
            color: const Color(0xff006699),
            strokeWidth: 3,
            trackGap: 2,
            androidVariant: AndroidCircularProgressVariant.wavy,
            iosStyle: IOSActivityIndicatorStyle.large,
            semanticsLabel: 'Uploading',
            semanticsValue: '4 of 10 files',
          ),
        );
        expect(f.indicator.id, id);
        expect(
          f.indicator.properties['progressColor'],
          const NativeValue.color(0xff006699),
        );
        expect(
          f.indicator.properties['semanticsValue'],
          const NativeValue.string('4 of 10 files'),
        );
        expect(
          f.indicator.properties['progressValue'],
          platform == 2 && value != null
              ? NativeValue.double(value.clamp(0.0, 1.0))
              : null,
        );
        expect(
          f.indicator.properties.containsKey('progressTrackColor'),
          platform == 2,
        );
        expect(
          f.measurement.progress.last.determinate,
          platform == 2 && value != null,
        );
        expect(
          f.measurement.progress.last.strokeWidth,
          platform == 2 ? 3 : null,
        );
        expect(f.measurement.progress.last.trackGap, platform == 2 ? 2 : null);
      }
      f.update(const CircularProgressIndicator());
      expect(f.indicator.id, id);
      expect(f.indicator.properties.containsKey('progressColor'), false);
      expect(f.indicator.properties.containsKey('progressStrokeWidth'), false);
    }
  });

  test(
    'invalid arguments and incompatible capabilities reject before effects',
    () {
      for (final platform in [1, 2]) {
        for (final widget in [
          const CircularProgressIndicator(value: double.nan),
          const CircularProgressIndicator(value: double.infinity),
          const CircularProgressIndicator(strokeWidth: 0),
          const CircularProgressIndicator(strokeWidth: double.nan),
          const CircularProgressIndicator(trackGap: -1),
          const CircularProgressIndicator(trackGap: double.infinity),
        ]) {
          final consumer = _Consumer();
          final measurement = _Measurement();
          expect(
            () => _Fixture(
              widget,
              platform: platform,
              consumer: consumer,
              measurement: measurement,
            ),
            throwsArgumentError,
          );
          expect(consumer.batches, 0);
          expect(measurement.progress, isEmpty);
        }
      }
      for (final capability in [0, 3, 99]) {
        expect(
          () =>
              _Fixture(const CircularProgressIndicator(), progress: capability),
          throwsUnsupportedError,
        );
      }
    },
  );

  test('shared AppBar numeric status never fabricates a UIKit percentage', () {
    for (final platform in [1, 2]) {
      final f = _Fixture(
        const Scaffold(
          appBar: AppBar(
            actions: [
              CircularProgressIndicator(
                value: .4,
                strokeWidth: 3,
                trackGap: 2,
                backgroundColor: Color(0xffdddddd),
                semanticsLabel: 'Uploading',
              ),
            ],
          ),
          body: Text('Body'),
        ),
        platform: platform,
      );
      final item = f.nodes.singleWhere(
        (n) => n.viewType.value == 'AppBarIconButton',
      );
      expect(
        item.properties['hostedStatusText'],
        NativeValue.string(platform == 2 ? 'Uploading, 40%' : 'Uploading'),
      );
      expect(item.eventTypes, isEmpty);
      f.update(
        const Scaffold(
          appBar: AppBar(
            actions: [
              CircularProgressIndicator(
                value: .4,
                semanticsLabel: 'Uploading',
                semanticsValue: '4 of 10 files',
              ),
            ],
          ),
          body: Text('Body'),
        ),
      );
      final next = f.nodes.singleWhere(
        (n) => n.viewType.value == 'AppBarIconButton',
      );
      expect(next.id, item.id);
      expect(
        next.properties['hostedStatusText'],
        const NativeValue.string('Uploading, 4 of 10 files'),
      );
    }
  });

  test(
    'passive action has status and no callback, button properties or events',
    () {
      final f = _Fixture(
        const Scaffold(
          appBar: AppBar(
            actions: [
              CircularProgressIndicator(
                semanticsLabel: 'Uploading',
                value: .254,
              ),
            ],
          ),
          body: Text('Body'),
        ),
      );
      final item = f.nodes.singleWhere(
        (n) => n.viewType.value == 'AppBarIconButton',
      );
      expect(
        item.properties['hostedStatusText'],
        const NativeValue.string('Uploading, 25%'),
      );
      expect(item.properties.keys.toSet(), {
        'hostedSubtreeRoot',
        'hostedSubtreeMode',
        'hostedStatusText',
      });
      expect(item.eventTypes, isEmpty);
      f.update(
        const Scaffold(
          appBar: AppBar(
            actions: [
              CircularProgressIndicator(
                semanticsLabel: 'Done',
                semanticsValue: 'Complete',
              ),
            ],
          ),
          body: Text('Body'),
        ),
      );
      final next = f.nodes.singleWhere(
        (n) => n.viewType.value == 'AppBarIconButton',
      );
      expect(next.id, item.id);
      expect(
        next.properties['hostedStatusText'],
        const NativeValue.string('Done, Complete'),
      );
    },
  );

  test('unlabelled passive action fails with guidance', () {
    expect(
      () => _Fixture(
        const Scaffold(
          appBar: AppBar(actions: [CircularProgressIndicator()]),
          body: Text('Body'),
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => _Fixture(
        const Scaffold(
          appBar: AppBar(actions: [Text('Status')]),
          body: Text('Body'),
        ),
        passive: 0,
      ),
      throwsUnsupportedError,
    );
  });
}
