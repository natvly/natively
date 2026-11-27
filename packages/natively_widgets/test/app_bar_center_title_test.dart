import 'dart:typed_data';
import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart' hide VoidCallback;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Measurement extends IntrinsicMeasurementService {
  final requests = <ConfiguredButtonMeasurementRequest>[];
  bool fail = false;

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(50, 20));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) => [for (final request in requests) measure(request.text)];

  final appBarRequests = <StaticAppBarMeasurementRequest>[];

  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) {
    request.validate();
    appBarRequests.add(request);
    return MeasurementResult(size: Size(request.width, 61));
  }

  @override
  List<MeasurementResult> measureAppBarBatch(
    List<StaticAppBarMeasurementRequest> requests,
  ) => requests.map(measureAppBar).toList();

  @override
  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) {
    requests.add(request);
    if (fail) throw StateError('independent query failure');
    // Fixed external fixture, including a larger-font observation.
    return MeasurementResult(
      size: request.fontSize * request.textScaleFactor == 28
          ? const Size(134, 48)
          : const Size(82, 31),
    );
  }
}

class _Transport implements MutationConsumer {
  final batches = <MutationBatch>[];

  @override
  void consume(MutationBatch batch) => batches.add(batch);
}

class _Fixture {
  _Fixture(
    Widget child, {
    BoxConstraints? constraints,
    ConfiguredButtonMeasurementContext? context,
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: transport);
    root =
        NativeControlRoot(
            measurementService: service,
            child: Theme(
              data: const ThemeData(brightness: Brightness.light),
              child: child,
            ),
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..updateMeasurementContext(context ?? _contextFor(2))
          ..mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      materialiseIncrementalCallback: (_, previous) {
        final next = root.materialiseIncremental(previous);
        return NativeMaterializationResult(
          snapshot: next,
          changeSet: root.changeSet,
        );
      },
    );
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(
      constraints ?? const BoxConstraints(maxWidth: 240, maxHeight: 120),
    );
    engine.flush();
  }

  final owner = LayoutOwner();
  final service = _Measurement();
  final transport = _Transport();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  List<Element> get elements {
    final result = <Element>[];
    void visit(Element element) {
      result.add(element);
      element.visitChildren(visit);
    }

    visit(root);
    return result;
  }

  NativeNode get button => engine.committedSnapshot.nodes.values.singleWhere(
    (node) => ['IconButton'].contains(node.viewType.value),
  );

  MutationBatch update(Widget child) {
    final previous = engine.committedSnapshot;
    root.update(
      NativeControlRoot(
        measurementService: service,
        child: Theme(
          data: const ThemeData(brightness: Brightness.light),
          child: child,
        ),
      ),
    );
    final batch = engine.flush();
    expect(
      batch.mutations,
      const NativeDiffer()
          .diff(previous: previous, next: engine.committedSnapshot)
          .mutations,
    );
    return batch;
  }

  void dispose() {
    root.update(
      NativeControlRoot(measurementService: service, child: const SizedBox()),
    );
    engine.flush();
    owner.rootNode = null;
    root.deactivate();
    root.unmount();
  }
}

class _Title extends StatefulWidget {
  const _Title();

  static int mounts = 0;
  static int disposals = 0;

  @override
  State<_Title> createState() => _TitleState();
}

class _TitleState extends State<_Title> {
  @override
  void initState() {
    super.initState();
    _Title.mounts++;
  }

  @override
  void dispose() {
    _Title.disposals++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      const SizedBox(width: 100, height: 20, child: Text('Composed'));
}

ConfiguredButtonMeasurementContext _contextFor(
  int platform, {
  int staticVersion = 4,
  int? contentVersion,
}) => ConfiguredButtonMeasurementContext(
  platform: platform,
  mappingVersion: platform == 2 ? 3 : 9,
  osMajorVersion: platform == 2 ? 36 : 27,
  osMinorVersion: 0,
  osPatchVersion: 0,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'center',
  appBarContentVersion: contentVersion ?? (platform == 1 ? 3 : 1),
  staticAppBarMeasurementVersion: staticVersion,
  appBarSubtreeVersion: 1,
  appBarButtonHostingVersion: 1,
  nativeButtonTypographyVersion: 1,
  nativeButtonIconMetricsVersion: 1,
  appBarSearchVersion: 1,
  appBarSearchResultsLifecycleVersion: 1,
  searchResultsReleasePublication: 1,
  appBarSearchPlacementVersion: 1,
  appBarSearchEntryVersion: 1,
);

class _Screen extends StatelessWidget {
  const _Screen({
    required this.bar,
    required this.direction,
    required this.width,
  });

  final AppBar bar;
  final TextDirection direction;
  final double width;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: MediaQueryData(size: Size(width, 800)),
      child: Scaffold(
        appBar: bar,
        body: SingleChildScrollView(
          child: Column(children: List.generate(30, (i) => Text('Row $i'))),
        ),
      ),
    ),
  );
}

void main() {
  NativeNode bar(_Fixture f) => f.engine.committedSnapshot.nodes.values
      .singleWhere((n) => n.viewType.value == 'AppBar');

  test(
    'logical padding projects independent values and clears on retained bars',
    () {
      for (final (platform, version) in [(2, 6), (2, 5), (1, 6)]) {
        final fixture = _Fixture(
          const AppBar(title: Text('Chats')),
          context: _contextFor(platform, staticVersion: version),
        );
        addTearDown(fixture.dispose);
        final id = bar(fixture).id;
        final canApply = platform == 2 && version == 6;
        for (final (start, end) in <(double?, double?)>[
          (12, null),
          (null, 18),
          (12, 18),
          (0, 0),
          (null, null),
        ]) {
          fixture.update(
            AppBar(
              android: AndroidAppBarStyle(startPadding: start, endPadding: end),

              title: const Text('Chats'),
            ),
          );
          expect(bar(fixture).id, id);
          expect(
            bar(fixture).properties['appBarStartPadding'],
            canApply && start != null ? NativeValue.double(start) : null,
          );
          expect(
            bar(fixture).properties['appBarEndPadding'],
            canApply && end != null ? NativeValue.double(end) : null,
          );
          if (platform == 2) {
            final request = fixture.service.appBarRequests.last;
            expect(request.startPadding, canApply ? start : null);
            expect(request.endPadding, canApply ? end : null);
          }
        }
      }
    },
  );

  test('plain native titles do not publish ordinary paragraph properties', () {
    for (final platform in [1, 2]) {
      final f = _Fixture(
        const AppBar(title: Text('Local chat lab')),
        context: _contextFor(platform),
      );
      final properties = bar(f).properties;

      expect(
        properties['appBarTitle.text'],
        const NativeStringValue('Local chat lab'),
      );
      for (final name in [
        'interactiveSelectionEnabled',
        'textSoftWrap',
        'textOverflow',
      ]) {
        expect(
          properties.containsKey('appBarTitle.$name'),
          false,
          reason: name,
        );
      }
      f.dispose();
    }
  });

  test(
    'compact precedence matrix, expanded independence and measured intent',
    () {
      for (final shared in <bool?>[null, true, false]) {
        for (final override in <AndroidAppBarTitleAlignment?>[
          null,
          ...AndroidAppBarTitleAlignment.values,
        ]) {
          for (final expanded in <AndroidAppBarTitleAlignment?>[
            null,
            ...AndroidAppBarTitleAlignment.values,
          ]) {
            final f = _Fixture(
              AppBar(
                title: const Text('Title'),
                subtitle: const Text('Subtitle'),
                centerTitle: shared,
                android: AndroidAppBarStyle(
                  titleAlignment: override,
                  expandedTitleAlignment: expanded,
                ),
              ),
            );
            // Independent contract table: Android enum start=1, center=2; omitted=0.
            final expected = override == AndroidAppBarTitleAlignment.start
                ? 1
                : override == AndroidAppBarTitleAlignment.center
                ? 2
                : shared == true
                ? 2
                : shared == false
                ? 1
                : 0;
            expect(
              bar(f).properties['appBarTitleAlignment'],
              expected == 0 ? null : NativeValue.int(expected),
            );
            expect(f.service.appBarRequests.last.compactAlignment, expected);
            expect(
              f.service.appBarRequests.last.expandedAlignment,
              expanded == null
                  ? 0
                  : expanded == AndroidAppBarTitleAlignment.start
                  ? 1
                  : 2,
            );
            f.dispose();
          }
        }
      }
    },
  );

  test(
    'false is an explicit request; old host accepts only omitted intent',
    () {
      const old = ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'old',
        staticAppBarMeasurementVersion: 2,
      );
      final f = _Fixture(const AppBar(title: Text('Title')), context: old);
      addTearDown(f.dispose);
      for (final value in [true, false]) {
        expect(
          () => _Fixture(
            AppBar(title: const Text('Title'), centerTitle: value),
            context: old,
          ),
          throwsUnsupportedError,
        );
      }
    },
  );

  test(
    'retained transitions, overrides, equivalent values and clearing keep identity',
    () {
      _Title.mounts = _Title.disposals = 0;
      var calls = 0;
      final leadingKey = const ValueKey('leading');
      final actionKey = const ValueKey('action');
      final f = _Fixture(
        AppBar(
          title: const _Title(),
          leading: IconButton(
            key: leadingKey,
            icon: const Icon.adaptive(
              material: Icons.arrow_back,
              sfSymbol: SFSymbols.squareAndArrowDown,
            ),
            onPressed: () => calls++,
          ),
          actions: [
            IconButton(
              key: actionKey,
              icon: const Icon(Icons.add),
              onPressed: () => calls++,
            ),
          ],
        ),
      );
      addTearDown(f.dispose);
      final initial = f.engine.committedSnapshot.nodes;
      final id = bar(f).id;
      final titleRoot = bar(f).properties['appBarTitleRoot'];
      final buttons = initial.values
          .where((n) => n.eventTypes.contains('onPressed'))
          .map((n) => n.id)
          .toList();
      for (final step in [
        (null, null, 0),
        (true, null, 2),
        (false, null, 1),
        (null, null, 0),
        (true, AndroidAppBarTitleAlignment.start, 1),
        (false, AndroidAppBarTitleAlignment.start, 1),
        (true, null, 2),
        (null, null, 0),
      ]) {
        f.update(
          AppBar(
            title: const _Title(),
            centerTitle: step.$1,
            android: AndroidAppBarStyle(titleAlignment: step.$2),
            leading: IconButton(
              key: leadingKey,
              icon: const Icon.adaptive(
                material: Icons.arrow_back,
                sfSymbol: SFSymbols.squareAndArrowDown,
              ),
              onPressed: () => calls += 10,
            ),
            actions: [
              IconButton(
                key: actionKey,
                icon: const Icon(Icons.add),
                onPressed: () => calls += 10,
              ),
            ],
          ),
        );
        expect(bar(f).id, id);
        expect(bar(f).properties['appBarTitleRoot'], titleRoot);
        expect(
          bar(f).properties['appBarTitleAlignment'],
          step.$3 == 0 ? null : NativeValue.int(step.$3),
        );
        expect(f.service.appBarRequests.last.compactAlignment, step.$3);
        expect(
          f.engine.committedSnapshot.nodes.keys.toSet(),
          initial.keys.toSet(),
        );
        expect(_Title.mounts, 1);
        expect(_Title.disposals, 0);
      }
      expect(buttons, hasLength(2));
      for (final id in buttons) {
        f.root.dispatchEvent(
          NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
          Uint8List(0),
        );
      }
      expect(calls, 20);
      f.update(
        const AppBar(
          key: ValueKey('replacement'),
          title: _Title(),
          centerTitle: true,
        ),
      );
      expect(bar(f).id, isNot(id));
      expect(_Title.mounts, 2);
      expect(_Title.disposals, 1);
    },
  );

  test(
    'equivalent compact values produce no mutation and clearing removes only compact intent',
    () {
      final f = _Fixture(
        const AppBar(
          title: Text('Title'),
          centerTitle: false,
          android: AndroidAppBarStyle(
            expandedTitleAlignment: AndroidAppBarTitleAlignment.center,
          ),
        ),
      );
      addTearDown(f.dispose);
      final id = bar(f).id;
      for (final shared in <bool?>[null, true, false]) {
        final batch = f.update(
          AppBar(
            title: const Text('Title'),
            centerTitle: shared,
            android: const AndroidAppBarStyle(
              titleAlignment: AndroidAppBarTitleAlignment.start,
              expandedTitleAlignment: AndroidAppBarTitleAlignment.center,
            ),
          ),
        );
        expect(batch.mutations, isEmpty);
      }
      final clear = f.update(
        const AppBar(
          title: Text('Title'),
          android: AndroidAppBarStyle(
            expandedTitleAlignment: AndroidAppBarTitleAlignment.center,
          ),
        ),
      );
      expect(bar(f).id, id);
      expect(bar(f).properties['appBarTitleAlignment'], isNull);
      expect(
        bar(f).properties['appBarExpandedTitleAlignment'],
        const NativeValue.int(2),
      );
      final compact = clear.mutations.whereType<SetPropertyMutation>().where(
        (mutation) => mutation.name == 'appBarTitleAlignment',
      );
      expect(compact, hasLength(1));
      expect(compact.single.value, const NativeValue.nullValue());
    },
  );

  test('iOS content capability 5 retains additive AppBar features', () {
    for (final contentVersion in [4, 5]) {
      final fixture = _Fixture(
        const AppBar(
          title: Text('Documents'),
          subtitle: Text('Recent'),
          centerTitle: false,
          ios: IOSAppBarStyle(
            leadingSupplementsBackButton: true,
            backButtonTitle: 'Documents',
            backIndicatorText: '2',
          ),
        ),
        context: _contextFor(1, contentVersion: contentVersion),
      );
      addTearDown(fixture.dispose);

      final properties = bar(fixture).properties;
      expect(
        properties['appBarSubtitle.text'],
        const NativeValue.string('Recent'),
      );
      expect(properties['appBarTitleAlignment'], const NativeValue.int(1));
      expect(
        properties['iosLeadingSupplementsBackButton'],
        const NativeValue.bool(true),
      );
      expect(
        properties['iosBackButtonTitle'],
        const NativeValue.string('Documents'),
      );
      expect(properties['iosBackIndicatorText'], const NativeValue.string('2'));
    }
  });

  test(
    'older iOS hosts preserve true/null and reject unimplemented leading intent',
    () {
      for (final major in [16, 26, 27]) {
        final context = ConfiguredButtonMeasurementContext(
          platform: 1,
          mappingVersion: 9,
          osMajorVersion: major,
          osMinorVersion: 0,
          osPatchVersion: 0,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'UIKit',
        );
        final f = _Fixture(
          const AppBar(title: Text('Title')),
          context: context,
        );
        final initial = bar(f);
        for (final value in <bool?>[true, null]) {
          final batch = f.update(
            AppBar(
              title: const Text('Title'),
              centerTitle: value,
              android: const AndroidAppBarStyle(
                titleAlignment: AndroidAppBarTitleAlignment.center,
                expandedTitleAlignment: AndroidAppBarTitleAlignment.start,
              ),
            ),
          );
          expect(bar(f).id, initial.id);
          expect(bar(f).properties, initial.properties);
          expect(bar(f).dartFrame, isNull);
          expect(batch.mutations, isEmpty);
        }
        expect(f.service.appBarRequests, isEmpty);
        f.dispose();

        expect(
          () => _Fixture(
            const AppBar(title: Text('Title'), centerTitle: false),
            context: context,
          ),
          throwsUnsupportedError,
        );
      }
    },
  );

  test(
    'iOS shared placement retains composed title and clears independently',
    () {
      _Title.mounts = _Title.disposals = 0;
      final f = _Fixture(
        const AppBar(title: _Title()),
        context: _contextFor(1),
      );
      addTearDown(f.dispose);
      final initial = bar(f);
      final ids = f.engine.committedSnapshot.nodes.keys.toSet();

      for (final value in <bool?>[false, true, null, false, null]) {
        f.update(
          AppBar(
            centerTitle: value,
            android: const AndroidAppBarStyle(
              titleAlignment: AndroidAppBarTitleAlignment.center,
            ),

            title: const _Title(),
          ),
        );

        expect(bar(f).id, initial.id);
        expect(
          bar(f).properties['appBarTitleRoot'],
          initial.properties['appBarTitleRoot'],
        );
        expect(
          bar(f).properties['appBarTitleAlignment'],
          value == null ? null : NativeValue.int(value ? 2 : 1),
        );
        expect(f.engine.committedSnapshot.nodes.keys.toSet(), ids);
        expect(_Title.mounts, 1);
        expect(_Title.disposals, 0);
      }

      f.update(const AppBar(centerTitle: false));
      expect(bar(f).properties['appBarTitleRoot'], isNull);
      expect(
        bar(f).properties['appBarTitleAlignment'],
        const NativeValue.int(1),
      );
      expect(_Title.disposals, 1);
    },
  );
  test(
    'standard/collapsing, LTR/RTL, leading and search preserve resolved intent',
    () {
      for (final platform in [1, 2]) {
        for (final size in AppBarTitleSize.values) {
          for (final direction in TextDirection.values) {
            for (final width in [260.0, 840.0]) {
              for (final leading in [0, 1]) {
                for (final placement in <AppBarSearchPlacement?>[
                  null,
                  ...AppBarSearchPlacement.values,
                ]) {
                  final controller = AppBarSearchController();
                  final f = _Fixture(
                    _Screen(
                      width: width,
                      direction: direction,
                      bar: AppBar(
                        title: const Text('Title'),
                        subtitle: const Text('Subtitle'),
                        titleSize: size,
                        leading: leading == 0
                            ? IconButton(
                                icon: const Icon.adaptive(
                                  material: Icons.arrow_back,
                                  sfSymbol: SFSymbols.squareAndArrowDown,
                                ),
                                onPressed: () {},
                              )
                            : TextButton(
                                onPressed: () {},
                                child: const Text('Rich leading'),
                              ),
                        actions: [
                          TextButton(
                            onPressed: () {},
                            child: const Text('Asymmetric action'),
                          ),
                        ],
                        search: placement == null
                            ? null
                            : AppBarSearch(
                                controller: controller,
                                placement: placement,
                                results: const Text('Results'),
                              ),
                      ),
                    ),
                    context: _contextFor(platform),
                    constraints: BoxConstraints.tight(Size(width, 800)),
                  );
                  final ids = f.engine.committedSnapshot.nodes.keys.toSet();
                  for (final value in <bool?>[true, false, null]) {
                    f.update(
                      _Screen(
                        width: width,
                        direction: direction,
                        bar: AppBar(
                          title: const Text('Title'),
                          subtitle: const Text('Subtitle'),
                          titleSize: size,
                          centerTitle: value,
                          leading: leading == 0
                              ? IconButton(
                                  icon: const Icon.adaptive(
                                    material: Icons.arrow_back,
                                    sfSymbol: SFSymbols.squareAndArrowDown,
                                  ),
                                  onPressed: () {},
                                )
                              : TextButton(
                                  onPressed: () {},
                                  child: const Text('Rich leading'),
                                ),
                          actions: [
                            TextButton(
                              onPressed: () {},
                              child: const Text('Asymmetric action'),
                            ),
                          ],
                          search: placement == null
                              ? null
                              : AppBarSearch(
                                  controller: controller,
                                  placement: placement,
                                  results: const Text('Results'),
                                ),
                        ),
                      ),
                    );
                    expect(f.engine.committedSnapshot.nodes.keys.toSet(), ids);
                    expect(
                      bar(f).properties['appBarTitleAlignment'],
                      value == null ? null : NativeValue.int(value ? 2 : 1),
                    );
                    expect(
                      bar(
                        f,
                      ).properties.containsKey('appBarExpandedTitleAlignment'),
                      isFalse,
                    );
                    if (platform == 1) {
                      expect(f.service.appBarRequests, isEmpty);
                    }
                    if (platform == 2 && size == AppBarTitleSize.standard) {
                      expect(
                        f.service.appBarRequests.last.compactAlignment,
                        value == null
                            ? 0
                            : value
                            ? 2
                            : 1,
                      );
                    }
                  }
                  f.dispose();
                  controller.dispose();
                }
              }
            }
          }
        }
      }
    },
  );

  test(
    'cache deduplicates equivalent resolved intent and distinguishes native/start/center',
    () {
      final native = _Measurement();
      final cache = CachedIntrinsicMeasurementService(delegate: native);
      final context = _contextFor(2);
      for (final alignment in [0, 2, 1, 0, 1, 2]) {
        cache.measureAppBar(
          StaticAppBarMeasurementRequest(
            context: context,
            width: 260,
            presentation: 0,
            title: 'Title',
            compactAlignment: alignment,
          ),
        );
      }
      expect(native.appBarRequests.map((r) => r.compactAlignment), [0, 2, 1]);
    },
  );
}
