import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:test/test.dart';

// ADR-0042 stage 2 (amendment C, M2): Android medium/large AppBars collapse
// natively inside an MDC envelope. Expected geometry is derived from the test
// inputs and MDC 1.13's published 64 dp collapsed token, not from Natively.

ConfiguredButtonMeasurementContext _context(int platform) =>
    ConfiguredButtonMeasurementContext(
      platform: platform,
      mappingVersion: 8,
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
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(50, 20));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) =>
      const MeasurementResult(size: Size(48, 48));
}

class _Transport implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}

class _Fixture {
  _Fixture(Widget child, {int platform = 2}) {
    engine = NativelyEngine(layoutOwner: owner, consumer: _Transport());
    root =
        NativeControlRoot(
            measurementService: _service,
            child: child,
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..updateMeasurementContext(_context(platform))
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
  final _service = _Measurement();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  Iterable<NativeNode> get nodes => engine.committedSnapshot.nodes.values;

  NativeNode single(String type) =>
      nodes.singleWhere((node) => node.viewType.value == type);

  void update(Widget child) {
    root.update(NativeControlRoot(measurementService: _service, child: child));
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

void main() {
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
    // the screen; body = screen minus the status bar and the 64 dp bar.
    expect(envelope.frame, const Rect.fromLTWH(0, 0, 400, 800));
    expect(envelope.properties['appBarTopInset'], const NativeValue.double(40));
    final body = fixture.nodes.firstWhere(
      (node) => node.id == envelope.children.first,
    );
    expect(body.frame.size, const Size(400, 800 - 40 - 64));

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
    expect(body.frame.height, 800 - 300 - 40 - 64);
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
    expect(body.frame.height, 800 - 24 - 64);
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
