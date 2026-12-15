import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:test/test.dart';

// ADR-0042 stage 2 (amendment C, M2): Android medium/large AppBars collapse
// natively inside an MDC envelope. Expected geometry is derived from the test
// inputs and independent native-query fixtures, not from Natively constants.

ConfiguredButtonMeasurementContext _context(int platform) =>
    ConfiguredButtonMeasurementContext(
      nativeButtonTypographyVersion: 1,
      nativeButtonIconMetricsVersion: 1,
      platform: platform,
      mappingVersion: platform == 2 ? 3 : 8,
      staticAppBarMeasurementVersion: platform == 2 ? 2 : 0,
      osMajorVersion: platform == 1 ? 27 : 36,
      osMinorVersion: 0,
      osPatchVersion: 0,
      metricContextSerial: 1,
      density: 2,
      locale: 'en',
      resourceIdentity: 'fixture',
    );

class _Measurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      measure(request.text);

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(50, 20));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) =>
      const MeasurementResult(size: Size(48, 48));

  // Deliberately different from published MDC tokens: Dart must use the query.
  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) {
    request.validate();
    return MeasurementResult(
      size: Size(request.width, request.presentation == 3 ? 73 : 61),
    );
  }
}

class _Transport implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}

class _Fixture {
  _Fixture(
    Widget child, {
    int platform = 2,
    _Measurement? service,
    ConfiguredButtonMeasurementContext? context,
  }) : _service = service ?? _Measurement() {
    engine = NativelyEngine(layoutOwner: owner, consumer: _Transport());
    root =
        NativeControlRoot(
            measurementService: _service,
            child: Theme(
              data: const ThemeData(brightness: Brightness.light),
              child: child,
            ),
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..updateMeasurementContext(context ?? _context(platform))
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
    owner.stageRootConstraints(BoxConstraints.tight(const Size(400, 800)));
    engine.flush();
  }

  final owner = LayoutOwner();
  final _Measurement _service;
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  Iterable<NativeNode> get nodes => engine.committedSnapshot.nodes.values;

  NativeNode single(String type) =>
      nodes.singleWhere((node) => node.viewType.value == type);

  NativeNode get edgeSurfaceBody => nodes.singleWhere(
    (node) =>
        node.properties['text'] ==
        const NativeValue.string('Edge surface body'),
  );

  void update(Widget child) {
    root.update(
      NativeControlRoot(
        measurementService: _service,
        child: Theme(
          data: const ThemeData(brightness: Brightness.light),
          child: child,
        ),
      ),
    );
    engine.flush();
  }
}

const _media = MediaQueryData(
  size: Size(400, 800),
  padding: EdgeInsets.only(top: 40, bottom: 20),
  viewPadding: EdgeInsets.only(top: 40, bottom: 20),
);

class _Screen extends StatelessWidget {
  const _Screen({
    this.size = AppBarTitleSize.large,
    this.body,
    this.media = _media,
    this.bottomNavigationBar,
    this.floatingActionButton,
    this.extendBodyBehindAppBar = false,
  });

  final AppBarTitleSize size;
  final Widget? body;
  final MediaQueryData media;
  final Widget? bottomNavigationBar;
  final Widget? floatingActionButton;
  final bool extendBodyBehindAppBar;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: media,
    child: Scaffold(
      appBar: AppBar(title: const Text('Documents'), titleSize: size),
      body:
          body ??
          ListView.builder(
            itemCount: 200,
            itemExtent: 50,
            itemBuilder: (_, index) => Text('Row $index'),
          ),
      bottomNavigationBar: bottomNavigationBar,
      floatingActionButton: floatingActionButton,
      extendBodyBehindAppBar: extendBodyBehindAppBar,
    ),
  );
}

class _RetainedBody extends StatefulWidget {
  const _RetainedBody();

  @override
  State<_RetainedBody> createState() => _RetainedBodyState();
}

class _RetainedBodyState extends State<_RetainedBody> {
  static final instances = <_RetainedBodyState>[];
  int value = 0;
  bool disposed = false;

  @override
  void initState() {
    super.initState();
    instances.add(this);
  }

  void increment() => setState(() => value++);

  @override
  void dispose() {
    disposed = true;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Text('Retained $value');
}

ConfiguredButtonMeasurementContext _staticHost(int edgeVersion) =>
    ConfiguredButtonMeasurementContext(
      nativeButtonTypographyVersion: 1,
      nativeButtonIconMetricsVersion: 1,
      platform: 2,
      mappingVersion: 3,
      metricContextSerial: 1,
      density: 2,
      locale: 'en',
      resourceIdentity: 'fixture',
      staticAppBarMeasurementVersion: 2,
      appBarEdgeSurfaceVersion: edgeVersion,
      appBarSearchVersion: 1,
      appBarSearchPlacementVersion: 1,
      appBarSearchEntryVersion: 1,
      appBarSearchResultsLifecycleVersion: 1,
      searchResultsReleasePublication: 1,
    );

class _EdgeSurfaceScreen extends StatelessWidget {
  const _EdgeSurfaceScreen({
    this.insets = const EdgeInsets.fromLTRB(7, 28, 12, 20),
    this.extend = false,
    this.toolbarHeight,
    this.search,
  });

  final EdgeInsets insets;
  final bool extend;
  final double? toolbarHeight;
  final AppBarSearch? search;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: _media.copyWith(padding: insets, viewPadding: insets),

      child: Scaffold(
        extendBodyBehindAppBar: extend,

        appBar: AppBar(
          toolbarHeight: toolbarHeight,
          search: search,

          title: const Text('Documents'),
        ),

        body: const SizedBox.expand(child: Text('Edge surface body')),
      ),
    );
  }
}

const _staticContext = ConfiguredButtonMeasurementContext(
  nativeButtonTypographyVersion: 1,
  nativeButtonIconMetricsVersion: 1,
  platform: 2,
  mappingVersion: 3,
  metricContextSerial: 1,
  density: 2,
  locale: 'en',
  resourceIdentity: 'fixture',
  staticAppBarMeasurementVersion: 2,
  appBarButtonHostingVersion: 1,
);

class _StaticMeasurement extends _Measurement {
  final requests = <StaticAppBarMeasurementRequest>[];

  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) {
    request.validate();
    requests.add(request);
    // Independent fixture height, deliberately unlike either MDC minimum token.
    return MeasurementResult(
      size: Size(request.width, request.title == 'Changed' ? 200 : 180),
    );
  }
}

class _StaticScreen extends StatelessWidget {
  const _StaticScreen({
    this.title = 'Documents',
    this.styled = true,
    this.dark = false,
    this.barHeight,
    this.titleSize = AppBarTitleSize.large,
    this.toolbarHeight,
  });

  final String title;
  final bool styled;
  final bool dark;
  final double? barHeight;
  final AppBarTitleSize titleSize;
  final double? toolbarHeight;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: _media,
    child: Theme(
      data: ThemeData(brightness: dark ? Brightness.dark : Brightness.light),
      child: Scaffold(
        // A wrapped bar intentionally stays outside the collapsing envelope.
        appBar: Padding(
          padding: EdgeInsets.zero,
          child: SizedBox(
            height: barHeight,
            child: AppBar(
              title: Text(title),
              titleSize: titleSize,
              toolbarHeight: toolbarHeight,
              leading: TextButton(
                onPressed: () {},
                style: styled
                    ? TextButton.styleFrom(
                        minimumSize: const Size(70, 40),
                        maximumSize: const Size(90, 60),
                        fixedSize: const Size(120, 50),
                      )
                    : null,
                child: const Text('Lead'),
              ),
              actions: [
                TextButton.icon(
                  onPressed: () {},
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
              ],
            ),
          ),
        ),
        body: const SizedBox.expand(child: Text('Static body')),
      ),
    ),
  );
}

void main() {
  test(
    'compact surface includes the safe inset without changing row fitting',
    () {
      final service = _StaticMeasurement();
      final fixture = _Fixture(
        const _EdgeSurfaceScreen(),
        service: service,
        context: _staticHost(1),
      );
      final bar = fixture.single('AppBar');
      expect(bar.frame, const Rect.fromLTWH(0, 0, 400, 208));
      expect(service.requests.single.width, 381);
      expect(
        bar.properties['appBarScaffoldInsets'],
        const NativeValue.string('[28.0,7.0,12.0]'),
      );
      expect(fixture.edgeSurfaceBody.frame.top, 208);

      fixture.update(
        const _EdgeSurfaceScreen(
          insets: EdgeInsets.fromLTRB(22, 31, 6, 20),
          extend: true,
          toolbarHeight: 64,
        ),
      );
      final updated = fixture.single('AppBar');
      expect(updated.id, bar.id);
      expect(updated.frame, const Rect.fromLTWH(0, 0, 400, 95));
      expect(
        updated.properties['appBarScaffoldInsets'],
        const NativeValue.string('[31.0,22.0,6.0]'),
      );
      expect(service.requests, hasLength(1));
      expect(fixture.edgeSurfaceBody.frame.top, 0);
    },
  );

  test('absent or unknown edge capability keeps the legacy SafeArea', () {
    for (final version in [0, 2]) {
      final service = _StaticMeasurement();
      final fixture = _Fixture(
        const _EdgeSurfaceScreen(),
        service: service,
        context: _staticHost(version),
      );
      final bar = fixture.single('AppBar');
      expect(bar.frame, const Rect.fromLTWH(7, 28, 381, 180));
      expect(bar.properties, isNot(contains('appBarScaffoldInsets')));
      expect(service.requests.single.width, 381);
      expect(fixture.edgeSurfaceBody.frame.top, 208);
    }
  });

  test('integrated Search clears the surface insets on the retained bar', () {
    final controller = AppBarSearchController();
    addTearDown(controller.dispose);
    final fixture = _Fixture(
      const _EdgeSurfaceScreen(toolbarHeight: 64),
      context: _staticHost(1),
    );
    final id = fixture.single('AppBar').id;
    fixture.update(
      _EdgeSurfaceScreen(
        toolbarHeight: 64,

        search: AppBarSearch(
          controller: controller,

          results: const SizedBox.shrink(),
        ),
      ),
    );
    final searching = fixture.single('AppBar');
    expect(searching.id, id);
    expect(searching.properties, contains('searchNode'));
    expect(searching.properties, isNot(contains('appBarScaffoldInsets')));
    expect(searching.frame, const Rect.fromLTWH(7, 28, 381, 64));

    fixture.update(const _EdgeSurfaceScreen(toolbarHeight: 64));
    final restored = fixture.single('AppBar');
    expect(restored.id, id);
    expect(restored.properties, isNot(contains('searchNode')));
    expect(restored.properties, contains('appBarScaffoldInsets'));
    expect(restored.frame, const Rect.fromLTWH(0, 0, 400, 92));
  });

  test(
    'standard defaults query native height; explicit height and clearing retain identity',
    () {
      final service = _StaticMeasurement();
      final fixture = _Fixture(
        const _StaticScreen(titleSize: AppBarTitleSize.standard),
        service: service,
        context: _staticContext,
      );
      final id = fixture.single('AppBar').id;
      expect(service.requests.last.presentation, 0);
      expect(fixture.single('AppBar').frame.height, 180);
      final calls = service.requests.length;
      fixture.update(
        const _StaticScreen(
          titleSize: AppBarTitleSize.standard,
          toolbarHeight: 87,
        ),
      );
      expect(fixture.single('AppBar').id, id);
      expect(fixture.single('AppBar').frame.height, 87);
      expect(
        service.requests.length,
        calls,
        reason: 'explicit sizing is not a native default',
      );
      fixture.update(const _StaticScreen(titleSize: AppBarTitleSize.standard));
      expect(fixture.single('AppBar').id, id);
      expect(fixture.single('AppBar').frame.height, 180);
      expect(service.requests.length, greaterThan(calls));
    },
  );

  test(
    'static fitting uses hosted effective constraints and allocates body with one inset',
    () {
      final service = _StaticMeasurement();
      final fixture = _Fixture(
        const _StaticScreen(),
        service: service,
        context: _staticContext,
      );
      final request = service.requests.last;
      expect(request.width, 400);
      expect(request.presentation, 2);
      expect(request.leading!.minWidth, 90);
      expect(request.leading!.maxWidth, 90);
      expect(request.leading!.minHeight, 50);
      expect(request.leading!.maxHeight, 50);
      expect(request.actions.single!.title, 'Add');
      expect(
        fixture.nodes.where((n) => n.viewType.value == 'AppBarEnvelope'),
        isEmpty,
      );
      final bar = fixture.single('AppBar');
      expect(bar.frame.height, 180);
      // The status inset and bar reserve space. The static body keeps the bottom edge.
      final body = fixture.nodes.singleWhere(
        (n) => n.properties['text'] == const NativeValue.string('Static body'),
      );
      expect(body.frame.height, 800 - 40 - 180);
      final leading = fixture.nodes.singleWhere(
        (n) => n.properties['title'] == const NativeValue.string('Lead'),
      );
      fixture.update(
        const _StaticScreen(title: 'Changed', styled: false, dark: true),
      );
      expect(service.requests.last.title, 'Changed');
      expect(service.requests.last.brightness, 0);
      expect(service.requests.last.leading!.minWidth, isNot(90));
      expect(fixture.single('AppBar').id, bar.id);
      expect(fixture.single('AppBar').frame.height, 200);
      expect(fixture.nodes.any((n) => n.id == leading.id), isTrue);
      fixture.owner.stageRootConstraints(
        BoxConstraints.tight(const Size(300, 800)),
      );
      fixture.engine.flush();
      expect(service.requests.last.width, 300);
    },
  );

  test(
    'static fitting honors extra parent height without adding another inset',
    () {
      final fixture = _Fixture(
        const _StaticScreen(barHeight: 300),
        service: _StaticMeasurement(),
        context: _staticContext,
      );
      expect(fixture.single('AppBar').frame.height, 300);
      final body = fixture.nodes.singleWhere(
        (n) => n.properties['text'] == const NativeValue.string('Static body'),
      );
      // The parent allocates 300 rather than the 180 intrinsic points.
      expect(body.frame.height, 800 - 40 - 300);
    },
  );

  test(
    'static fitting fails explicitly if parent cannot contain native content',
    () {
      final service = _StaticMeasurement();
      final fixture = _Fixture(
        const _StaticScreen(),
        service: service,
        context: _staticContext,
      );
      expect(
        () => fixture.update(const _StaticScreen(barHeight: 100)),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('Static AppBar needs'),
          ),
        ),
      );
    },
  );

  for (final platform in [1, 2]) {
    test(
      'body identity survives standard/expanded transitions on $platform',
      () {
        _RetainedBodyState.instances.clear();
        final fixture = _Fixture(
          const _Screen(size: AppBarTitleSize.standard, body: _RetainedBody()),
          platform: platform,
        );
        final state = _RetainedBodyState.instances.single;
        final element = state.context;
        final bodyId = fixture.nodes
            .singleWhere(
              (node) =>
                  node.properties['text'] ==
                  const NativeValue.string('Retained 0'),
            )
            .id;
        state.increment();
        fixture.engine.flush();
        for (final size in [
          AppBarTitleSize.medium,
          AppBarTitleSize.large,
          AppBarTitleSize.standard,
          AppBarTitleSize.large,
          AppBarTitleSize.standard,
        ]) {
          fixture.update(_Screen(size: size, body: const _RetainedBody()));
          expect(_RetainedBodyState.instances, [state]);
          expect(state.disposed, isFalse);
          expect(identical(state.context, element), isTrue);
          expect(state.value, 1);
          expect(
            fixture.nodes
                .singleWhere(
                  (node) =>
                      node.properties['text'] ==
                      const NativeValue.string('Retained 1'),
                )
                .id,
            bodyId,
          );
        }
        state.increment();
        fixture.engine.flush();
        expect(
          fixture.nodes
              .singleWhere(
                (node) =>
                    node.properties['text'] ==
                    const NativeValue.string('Retained 2'),
              )
              .id,
          bodyId,
        );
      },
    );
  }

  test('Android large title builds an envelope with a native-owned bar', () {
    final fixture = _Fixture(const _Screen());
    final envelope = fixture.single('AppBarEnvelope');
    final bar = fixture.single('AppBar');
    expect(envelope.children, hasLength(2));
    expect(envelope.children.last, bar.id);
    expect(bar.dartFrame, isNull, reason: 'MDC owns the bar geometry');

    // The bar's surface covers the 40 px status bar, so the envelope fills
    // the screen; body = screen minus the inset and queried pinned-row height.
    expect(envelope.frame, const Rect.fromLTWH(0, 0, 400, 800));
    expect(envelope.properties['appBarTopInset'], const NativeValue.double(40));
    final body = fixture.nodes.firstWhere(
      (node) => node.id == envelope.children.first,
    );
    expect(body.frame.size, const Size(400, 800 - 40 - 73));

    final scroll = fixture.single('UIScrollView');
    expect(
      scroll.properties['contentScrollView'],
      const NativeValue.bool(true),
    );
  });

  test('medium and large keep the same envelope and bar identity', () {
    final fixture = _Fixture(const _Screen());
    final envelope = fixture.single('AppBarEnvelope').id;
    final bar = fixture.single('AppBar').id;
    fixture.update(const _Screen(size: AppBarTitleSize.medium));
    expect(fixture.single('AppBarEnvelope').id, envelope);
    expect(fixture.single('AppBar').id, bar);
    expect(
      fixture.single('AppBar').properties['appBarTitleSize'],
      NativeValue.int(AppBarTitleSize.medium.index),
    );
  });

  test('the keyboard shrinks the envelope, never the collapsed-bar offset', () {
    final fixture = _Fixture(
      _Screen(
        media: _media.copyWith(viewInsets: const EdgeInsets.only(bottom: 300)),
      ),
    );
    final envelope = fixture.single('AppBarEnvelope');
    expect(envelope.frame.height, 800 - 300);
    final body = fixture.nodes.firstWhere(
      (node) => node.id == envelope.children.first,
    );
    expect(body.frame.height, 800 - 300 - 40 - 73);
  });

  test('a changed status-bar inset updates the envelope in place', () {
    final fixture = _Fixture(const _Screen());
    final envelope = fixture.single('AppBarEnvelope').id;
    fixture.update(
      _Screen(media: _media.copyWith(padding: const EdgeInsets.only(top: 24))),
    );
    final updated = fixture.single('AppBarEnvelope');
    expect(updated.id, envelope);
    expect(updated.properties['appBarTopInset'], const NativeValue.double(24));
    final body = fixture.nodes.firstWhere(
      (node) => node.id == updated.children.first,
    );
    expect(body.frame.height, 800 - 24 - 73);
  });

  test('standard Android titles and iOS keep their existing layouts', () {
    final standard = _Fixture(const _Screen(size: AppBarTitleSize.standard));
    expect(
      standard.nodes.where((n) => n.viewType.value == 'AppBarEnvelope'),
      isEmpty,
    );
    expect(standard.single('AppBar').dartFrame, isNotNull);
    expect(
      standard.single('UIScrollView').properties['contentScrollView'],
      isNull,
      reason: 'nested scrolling stays off outside the envelope',
    );

    final ios = _Fixture(const _Screen(), platform: 1);
    expect(
      ios.nodes.where((n) => n.viewType.value == 'AppBarEnvelope'),
      isEmpty,
    );
  });

  test('unverified compositions are rejected loudly', () {
    final cases = <String, Widget>{
      'bottomNavigationBar': const _Screen(bottomNavigationBar: Text('Tabs')),
      'floatingActionButton': const _Screen(floatingActionButton: Text('Add')),
      'extendBodyBehindAppBar': const _Screen(extendBodyBehindAppBar: true),
      'presentation in a sheet': const NavigationActivity(
        active: true,
        isSheet: true,
        child: _Screen(),
      ),
    };
    for (final entry in cases.entries) {
      expect(
        () => _Fixture(entry.value),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            contains(entry.key),
          ),
        ),
        reason: entry.key,
      );
    }
  });

  test('a nested horizontal scroll view is rejected, as on iOS', () {
    expect(
      () => _Fixture(
        _Screen(
          body: ListView(
            children: [
              SizedBox(
                height: 80,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: const [Text('Card')],
                ),
              ),
            ],
          ),
        ),
      ),
      throwsA(
        isA<UnsupportedError>().having(
          (e) => e.message,
          'message',
          contains('one vertical primary scroll'),
        ),
      ),
    );
  });
}
