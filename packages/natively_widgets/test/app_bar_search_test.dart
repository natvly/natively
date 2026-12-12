import 'dart:io';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/editor_payload.dart';
import 'package:natively_widgets/src/presentation_root.dart';
import 'package:test/test.dart';

class _Measurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      measure(request.text);

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(80, 24));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) => requests
      .map((_) => const MeasurementResult(size: Size(120, 48)))
      .toList();

  final appBarRequests = <StaticAppBarMeasurementRequest>[];

  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) {
    request.validate();
    appBarRequests.add(request);
    return MeasurementResult(size: Size(request.width, 100));
  }
}

class _Transport implements MutationConsumer {
  final batches = <MutationBatch>[];

  @override
  void consume(MutationBatch batch) => batches.add(batch);
}

class _Fixture {
  _Fixture(
    AppBarSearch? search, {
    int capability = 1,
    int lifecycleCapability = 1,
    int releaseCapability = 1,
    int platform = 2,
    int placementCapability = 1,
    int entryCapability = 1,
    this.supportsSearchScrollPolicy = false,
    int appBarMeasurementCapability = 3,
    this.headings = true,
    this.branchIndex,
    this.titleSize = AppBarTitleSize.standard,
    this.wrapTitle = false,
    this.onWrappedState,
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: transport);
    root = _widget(search).createElement()
      ..assignScheduler(engine.dirtyQueue)
      ..updateMeasurementContext(
        ConfiguredButtonMeasurementContext(
          platform: platform,
          mappingVersion: 3,
          staticAppBarMeasurementVersion: appBarMeasurementCapability,
          nativeButtonTypographyVersion: 1,
          nativeButtonIconMetricsVersion: 1,
          appBarSearchVersion: capability,
          appBarSearchPlacementVersion: placementCapability,
          appBarSearchEntryVersion: entryCapability,
          appBarSearchResultsLifecycleVersion: lifecycleCapability,
          searchResultsReleasePublication: releaseCapability,
          nativeThemeVersion: 1,
          metricContextSerial: 1,
          density: 2,
          locale: 'en',
          resourceIdentity: 'independent-test',
        ),
      )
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

  final bool supportsSearchScrollPolicy;
  late bool headings;
  int? branchIndex;
  AppBarTitleSize titleSize;
  final bool wrapTitle;
  final void Function(_RetainedAppBarState)? onWrappedState;
  Key? barKey;
  TextDirection direction = TextDirection.ltr;
  Text? title;
  final owner = LayoutOwner();
  final transport = _Transport();
  final measurement = _Measurement();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  NativeControlRoot _widget(AppBarSearch? search) {
    final bar = AppBar(
      key: barKey,
      title: headings ? title ?? const Text('Documents') : null,
      titleSize: titleSize,
      search: search,
    );
    final page = Scaffold(
      appBar: wrapTitle ? _RetainedAppBar(bar, onWrappedState) : bar,

      body: const Text('Application body'),
    );

    return NativeControlRoot(
      supportsSearchScrollPolicy: supportsSearchScrollPolicy,
      measurementService: measurement,

      child: Directionality(
        textDirection: direction,

        child: Theme(
          data: const ThemeData(brightness: Brightness.light),

          child: MediaQuery(
            data: const MediaQueryData(size: Size(400, 800)),

            child: switch (branchIndex) {
              final int index => IndexedStack(
                index: index,

                children: [page, const Text('Other branch')],
              ),
              null => page,
            },
          ),
        ),
      ),
    );
  }

  NativeNode get search => engine.committedSnapshot.nodes.values.singleWhere(
    (node) => node.viewType.value == 'AppBarSearch',
  );

  void update(AppBarSearch search) {
    root.update(_widget(search));
    engine.flush();
  }

  void updateTheme(ThemeData data) {
    root.visitChildren((directionality) {
      directionality.visitChildren((theme) {
        theme.update(Theme(data: data, child: (theme.widget as Theme).child));
      });
    });
    engine.flush();
  }

  void event(String name, Object payload) => root.dispatchEvent(
    NativeEventDescriptor(nodeId: search.id, eventType: name),
    payload,
  );

  void dispose() {
    // Exercise ordinary reconciliation removal before disposing the root.
    root.update(
      NativeControlRoot(
        measurementService: measurement,
        child: const Text('Removed'),
      ),
    );
    engine.flush();
    root.deactivate();
    root.unmount();
  }
}

class _RetainedAppBar extends StatefulWidget {
  const _RetainedAppBar(this.bar, [this.onState]);

  final AppBar bar;
  final void Function(_RetainedAppBarState)? onState;

  @override
  State<_RetainedAppBar> createState() => _RetainedAppBarState();
}

class _RetainedAppBarState extends State<_RetainedAppBar> {
  Widget? _override;
  int buildCount = 0;

  @override
  void initState() {
    super.initState();
    widget.onState?.call(this);
  }

  void replaceTerminal(Widget? terminal) {
    setState(() => _override = terminal);
  }

  @override
  Widget build(BuildContext context) {
    buildCount++;
    return _override ?? widget.bar;
  }
}

const _environment = NativeEnvironmentSnapshot(
  logicalWidth: 320,
  logicalHeight: 400,
  devicePixelRatio: 2,
  paddingLeft: 0,
  paddingTop: 0,
  paddingRight: 0,
  paddingBottom: 0,
  viewPaddingLeft: 0,
  viewPaddingTop: 0,
  viewPaddingRight: 0,
  viewPaddingBottom: 0,
  viewInsetsLeft: 0,
  viewInsetsTop: 0,
  viewInsetsRight: 0,
  viewInsetsBottom: 0,
  orientation: 0,
  textDirection: 1,
);

class _Results extends StatefulWidget {
  const _Results({this.listenTo});

  final AppBarSearchController? listenTo;

  static int mounts = 0;
  static int disposals = 0;
  static int listenerCalls = 0;

  @override
  State<_Results> createState() => _ResultsState();
}

class _ResultsState extends State<_Results> {
  @override
  void initState() {
    super.initState();
    _Results.mounts++;
    widget.listenTo?.addListener(_heard);
  }

  void _heard() => _Results.listenerCalls++;

  @override
  void dispose() {
    widget.listenTo?.removeListener(_heard);
    _Results.disposals++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Text('Results ${MediaQuery.of(context).size.width}');
}

class _QueryResults extends StatefulWidget {
  const _QueryResults({required this.query});

  final String query;
  static final queries = <String>[];
  static int mounts = 0;
  static int disposals = 0;

  @override
  State<_QueryResults> createState() => _QueryResultsState();
}

class _QueryResultsState extends State<_QueryResults> {
  @override
  void initState() {
    super.initState();
    _QueryResults.mounts++;
  }

  @override
  void dispose() {
    _QueryResults.disposals++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _QueryResults.queries.add(widget.query);
    return Text('Query: ${widget.query}');
  }
}

// Invoked by the assertions-disabled executable below. The constructor's debug
// assertion cannot stand in for admission validation in a release runtime.
void verifyContentValidationWithoutAssertions() {
  var assertionsEnabled = false;
  assert(assertionsEnabled = true);
  if (assertionsEnabled) throw StateError('Expected assertions disabled');
  for (final both in [false, true]) {
    final controller = AppBarSearchController();
    final search = AppBarSearch(
      controller: controller,
      results: both ? const Text('Direct') : null,
      resultsBuilder: both ? (context, query) => const Text('Built') : null,
    );
    try {
      _Fixture(search);
      throw StateError('Invalid content reached feature effects');
    } on ArgumentError catch (error) {
      if (!error.toString().contains('exactly one')) rethrow;
      if (controller.isAttached) {
        throw StateError('Invalid search was attached');
      }
    }
    controller.dispose();
  }
  stdout.writeln('both and neither rejected before search attachment');
}

void main() {
  test('dirty search results do not defer their AppBar palette update', () {
    final controller = AppBarSearchController(text: 'query');
    final search = AppBarSearch(
      controller: controller,
      resultsBuilder: (context, query) {
        final scheme = Theme.colorSchemeOf(context);
        return Text('$query ${scheme?.surface.value}');
      },
    );
    final fixture = _Fixture(search);
    addTearDown(controller.dispose);
    addTearDown(fixture.dispose);

    fixture.event('searchEnvironment', _environment);
    fixture.event('searchResultsRequired', Uint8List.fromList([1]));
    fixture.event('searchActivity', Uint8List.fromList([1]));
    fixture.engine.flush();
    final originalSearch = fixture.search;
    NativeNode appBar() => fixture.engine.committedSnapshot.nodes.values
        .singleWhere((node) => node.viewType.value == 'AppBar');
    final originalBar = appBar();
    expect(originalBar.properties['nativeTheme'], isNull);

    fixture.updateTheme(
      ThemeData(
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green,
          brightness: Brightness.dark,
          surface: const Color(0xff101010),
          surfaceContainerHigh: const Color(0xff262b26),
        ),
      ),
    );

    expect(appBar().id, originalBar.id);
    expect(
      (appBar().properties['nativeTheme'] as NativeStringValue?)?.value,
      contains('${0xff262b26}'),
    );
    expect(fixture.search.id, originalSearch.id);
    expect(fixture.search.properties, originalSearch.properties);
    expect(controller.isActive, isTrue);
    expect(
      fixture.engine.committedSnapshot.nodes.values.any(
        (node) =>
            node.properties['text'] ==
            const NativeValue.string('query ${0xff101010}'),
      ),
      isTrue,
    );
  });

  test('older Android measurement hosts keep the wrapped AppBar static', () {
    final fixture = _Fixture(
      null,
      branchIndex: 0,
      titleSize: .large,
      wrapTitle: true,
      appBarMeasurementCapability: 1,
    );
    addTearDown(fixture.dispose);

    final nodes = fixture.engine.committedSnapshot.nodes.values;
    expect(
      nodes.where((node) => node.viewType.value == 'AppBarEnvelope'),
      isEmpty,
    );
    expect(
      nodes
          .singleWhere((node) => node.viewType.value == 'AppBar')
          .hasNativeOwnedGeometry,
      isFalse,
    );
  });

  test('mounted wrapper can clear or reclaim only its own collapsing slot', () {
    final controller = AppBarSearchController();
    final search = AppBarSearch(
      controller: controller,
      entry: .field,
      results: const Text('Results'),
    );
    late _RetainedAppBarState state;
    final fixture = _Fixture(
      search,
      branchIndex: 0,
      titleSize: .large,
      wrapTitle: true,
      onWrappedState: (next) => state = next,
    );
    addTearDown(controller.dispose);
    addTearDown(fixture.dispose);

    Iterable<NativeNode> nodes(String type) => fixture
        .engine
        .committedSnapshot
        .nodes
        .values
        .where((node) => node.viewType.value == type);
    final originalBarId = nodes('AppBar').single.id;
    expect(state.buildCount, 1);

    state.replaceTerminal(
      const AppBar(title: Text('Standard replacement configuration')),
    );
    fixture.engine.flush();
    expect(state.buildCount, 2);
    expect(nodes('AppBarEnvelope'), isEmpty);
    expect(nodes('AppBar').single.id, originalBarId);
    expect(nodes('AppBar').single.hasNativeOwnedGeometry, isFalse);

    state.replaceTerminal(const Text('Generic header'));
    fixture.engine.flush();
    expect(nodes('AppBarEnvelope'), isEmpty);
    expect(nodes('AppBar'), isEmpty);

    state.replaceTerminal(
      const Padding(
        padding: EdgeInsets.zero,

        child: AppBar(title: Text('Padded header'), titleSize: .large),
      ),
    );
    fixture.engine.flush();
    expect(nodes('AppBarEnvelope'), isEmpty);
    expect(nodes('AppBar').single.hasNativeOwnedGeometry, isFalse);

    state.replaceTerminal(null);
    fixture.engine.flush();
    expect(state.buildCount, 5);
    expect(nodes('AppBarEnvelope'), hasLength(1));
    expect(nodes('AppBar').single.hasNativeOwnedGeometry, isTrue);
    expect(nodes('AppBar').single.id, isNot(originalBarId));

    state.replaceTerminal(
      const Padding(
        padding: EdgeInsets.zero,

        child: AppBar(title: Text('Padded replacement'), titleSize: .large),
      ),
    );
    fixture.engine.flush();
    expect(nodes('AppBarEnvelope'), isEmpty);
    expect(nodes('AppBar').single.hasNativeOwnedGeometry, isFalse);
  });

  test(
    'wrapped header changes native geometry role while retaining Search',
    () {
      final controller = AppBarSearchController();
      final search = AppBarSearch(
        controller: controller,
        entry: .field,
        results: const Text('Results'),
      );
      final fixture = _Fixture(
        search,
        branchIndex: 0,
        titleSize: .standard,
        wrapTitle: true,
      );
      addTearDown(controller.dispose);
      addTearDown(fixture.dispose);

      NativeNode appBar() => fixture.engine.committedSnapshot.nodes.values
          .singleWhere((node) => node.viewType.value == 'AppBar');
      final barId = appBar().id;
      final searchId = fixture.search.id;
      final resultsRoot = fixture.search.properties['resultsRoot'];
      expect(appBar().hasNativeOwnedGeometry, isFalse);

      for (final mode in [AppBarTitleSize.large, AppBarTitleSize.standard]) {
        fixture.titleSize = mode;
        fixture.update(search);
        expect(appBar().id, barId);
        expect(appBar().hasNativeOwnedGeometry, mode == AppBarTitleSize.large);
        expect(fixture.search.id, searchId);
        expect(fixture.search.properties['resultsRoot'], resultsRoot);
      }
    },
  );

  test('a wrapped Android large branch AppBar owns a collapsing envelope', () {
    final controller = AppBarSearchController();
    final search = AppBarSearch(
      controller: controller,
      entry: .field,
      results: const Text('Results'),
    );
    final fixture = _Fixture(
      search,
      branchIndex: 1,
      titleSize: .large,
      wrapTitle: true,
    );
    addTearDown(controller.dispose);
    addTearDown(fixture.dispose);

    final initial = fixture.engine.committedSnapshot;
    final envelope = initial.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBarEnvelope',
    );
    final bar = initial.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );
    expect(bar.parentId, envelope.id);
    expect(bar.hasNativeOwnedGeometry, isTrue);
    final searchId = fixture.search.id;
    final resultsRoot = fixture.search.properties['resultsRoot'];

    fixture.branchIndex = 0;
    fixture.update(search);
    expect(fixture.engine.committedSnapshot[envelope.id], isNotNull);
    expect(fixture.engine.committedSnapshot[bar.id], isNotNull);
    expect(fixture.search.id, searchId);
    expect(fixture.search.properties['resultsRoot'], resultsRoot);
  });

  test('IndexedStack still rejects a general detached presentation root', () {
    final root = NativeControlRoot(
      measurementService: _Measurement(),

      child: IndexedStack(
        children: [
          NativePresentationRoot(
            key: const ValueKey('unowned'),
            environment: null,
            textDirection: TextDirection.ltr,
            content: null,
          ),
        ],
      ),
    ).createElement()..assignScheduler(DeterministicScheduler());

    expect(() => root.mount(null, null), throwsUnsupportedError);
  });

  for (final (platform, titleSize) in [
    (1, AppBarTitleSize.standard),
    (2, AppBarTitleSize.standard),
    (2, AppBarTitleSize.large),
  ]) {
    test(
      'branch Search mounts detached results on $platform with ${titleSize.name}',
      () {
        final controller = AppBarSearchController();
        final activities = <bool>[];
        final queries = <String>[];
        final search = AppBarSearch(
          controller: controller,
          results: const Text('Branch results'),
          onActiveChanged: activities.add,
          onChanged: queries.add,
        );
        final fixture = _Fixture(
          search,
          platform: platform,
          branchIndex: 1,
          titleSize: titleSize,
        );
        addTearDown(controller.dispose);
        addTearDown(fixture.dispose);

        final searchId = fixture.search.id;
        final resultsId = fixture.search.properties['resultsRoot'];
        expect(resultsId, isA<NativeIntValue>());
        expect(
          fixture.engine.committedSnapshot.nodes.values
              .singleWhere(
                (node) => NativeValue.int(node.id.value) == resultsId,
              )
              .parentId,
          isNull,
        );

        controller.open();
        fixture.event('searchActivity', Uint8List.fromList([1]));
        fixture.event('searchResultsRequired', Uint8List.fromList([1]));
        fixture.event('searchEnvironment', _environment);
        expect(fixture.root.takePendingMutations(), isEmpty);
        expect(controller.isActive, isFalse);

        fixture.branchIndex = 0;
        fixture.update(search);
        fixture.event('searchEnvironment', _environment);
        fixture.event('searchResultsRequired', Uint8List.fromList([1]));
        fixture.engine.flush();

        expect(fixture.search.id, searchId);
        expect(fixture.search.properties['resultsRoot'], resultsId);
        expect(
          fixture.engine.committedSnapshot.nodes.values.any(
            (node) =>
                node.properties['text'] ==
                const NativeValue.string('Branch results'),
          ),
          isTrue,
        );

        fixture.event('searchActivity', Uint8List.fromList([1]));
        fixture.branchIndex = 1;
        fixture.update(search);
        fixture.event(
          'edit',
          const NativeTextEditingPayload(
            text: 'stale query',
            selectionBase: -1,
            selectionExtent: -1,
            composingStart: -1,
            composingEnd: -1,
          ).encode(),
        );
        fixture.event('searchResultsRequired', Uint8List.fromList([0]));
        fixture.event('searchActivity', Uint8List.fromList([0]));
        fixture.event('searchResultsRequired', Uint8List.fromList([1]));
        fixture.event('searchActivity', Uint8List.fromList([1]));
        fixture.engine.flush();

        expect(activities, [true, false]);
        expect(queries, isEmpty);
        expect(controller.text, isEmpty);
        expect(controller.isActive, isFalse);
        expect(fixture.search.properties['resultsRoot'], resultsId);
        expect(
          fixture.engine.committedSnapshot.nodes.values.any(
            (node) =>
                node.properties['text'] ==
                const NativeValue.string('Branch results'),
          ),
          isFalse,
        );
      },
    );
  }

  test('explicit field scroll policy is negotiated and clears in place', () {
    for (final supported in [false, true]) {
      final controller = AppBarSearchController();
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          entry: AppBarSearchEntry.field,
          hidesSearchBarWhenScrolling: true,

          results: const Text('Results'),
        ),
        platform: 1,
        supportsSearchScrollPolicy: supported,
      );
      final id = fixture.search.id;
      expect(
        fixture.search.properties['hidesSearchBarWhenScrolling'],
        supported ? const NativeValue.bool(true) : isNull,
      );

      fixture.update(
        AppBarSearch(
          controller: controller,
          entry: AppBarSearchEntry.field,

          results: const Text('Results'),
        ),
      );
      expect(fixture.search.id, id);
      expect(fixture.search.properties['hidesSearchBarWhenScrolling'], isNull);
    }
  });

  test(
    'entry defaults stay omitted and all explicit entries project independently',
    () {
      for (final platform in [1, 2]) {
        for (final placement in AppBarSearchPlacement.values) {
          for (final entry in AppBarSearchEntry.values) {
            final controller = AppBarSearchController();
            final fixture = _Fixture(
              AppBarSearch(
                controller: controller,
                placement: placement,
                entry: entry,
                results: const Text('Results'),
              ),
              platform: platform,
              headings: false,
            );
            expect(
              fixture.search.properties['searchEntry'],
              entry == AppBarSearchEntry.adaptive
                  ? isNull
                  : NativeValue.string(entry.name),
            );
            final id = fixture.search.id;
            fixture.update(
              AppBarSearch(
                controller: controller,
                placement: placement,
                entry: entry,
                hintText: 'Updated',
                results: const Text('Results'),
              ),
            );
            expect(fixture.search.id, id);
            fixture.dispose();
            controller.dispose();
          }
        }
      }
    },
  );

  test(
    'an older host rejects explicit entry before changing the mounted search',
    () {
      final controller = AppBarSearchController();
      final calls = <String>[];
      final original = AppBarSearch(
        controller: controller,
        results: const Text('Results'),
        onSubmitted: (query) => calls.add('original:$query'),
      );
      final fixture = _Fixture(original, entryCapability: 0);
      final before = fixture.search;
      expect(
        () => fixture.update(
          AppBarSearch(
            controller: controller,
            entry: AppBarSearchEntry.none,
            retainResultsOnClose: true,
            onSubmitted: (query) => calls.add('replacement:$query'),
            results: const Text('Replacement'),
          ),
        ),
        throwsUnsupportedError,
      );
      expect(fixture.search.id, before.id);
      expect(fixture.search.properties, before.properties);
      fixture.event('submit', Uint8List.fromList([1, 0, 0, 0, 120]));
      expect(calls, ['original:x']);
      // The rejected build cannot poison a subsequent compatible update.
      fixture.update(original);
      fixture.dispose();
      controller.dispose();
    },
  );

  for (final platform in [1, 2]) {
    for (final retain in [false, true]) {
      for (final phase in ['idle', 'opening', 'open', 'dismissing', 'closed']) {
        test(
          'platform $platform replaces only Search in $phase, retain=$retain',
          () {
            final controller = AppBarSearchController.fromValue(
              const TextEditingValue(
                text: 'report',
                selection: TextSelection(baseOffset: 1, extentOffset: 4),
                composing: TextRange(start: 0, end: 5),
              ),
            );
            final activity = <bool>[];
            AppBarSearch configuration(AppBarSearchEntry entry) => AppBarSearch(
              controller: controller,
              entry: entry,
              retainResultsOnClose: retain,
              onActiveChanged: activity.add,

              results: _Results(listenTo: controller),
            );
            final fixture = _Fixture(
              configuration(.adaptive),
              platform: platform,
              branchIndex: 0,
            );
            addTearDown(controller.dispose);
            addTearDown(fixture.dispose);
            _Results.mounts = 0;
            _Results.disposals = 0;
            final oldSearch = fixture.search;
            final oldResults = oldSearch.properties['resultsRoot'];
            Iterable<NativeNode> nodes(String type) => fixture
                .engine
                .committedSnapshot
                .nodes
                .values
                .where((node) => node.viewType.value == type);
            final appBar = nodes('AppBar').single.id;
            final body = fixture.engine.committedSnapshot.nodes.values
                .where(
                  (node) =>
                      node.properties['text'] ==
                      const NativeValue.string('Application body'),
                )
                .single
                .id;

            if (phase != 'idle') {
              controller.open();
              fixture.event('searchEnvironment', _environment);
              fixture.event('searchResultsRequired', Uint8List.fromList([1]));
              if (phase != 'opening') {
                fixture.event('searchActivity', Uint8List.fromList([1]));
              }
              fixture.engine.flush();
            }
            if (phase == 'dismissing' || phase == 'closed') controller.close();
            if (phase == 'closed') {
              fixture.event('searchResultsRequired', Uint8List.fromList([0]));
              fixture.event('searchActivity', Uint8List.fromList([0]));
            }
            final activitiesBeforeReplacement = List<bool>.of(activity);

            fixture.update(configuration(.field));

            expect(nodes('AppBar').single.id, appBar);
            expect(
              fixture.engine.committedSnapshot.nodes.containsKey(body),
              isTrue,
            );
            expect(fixture.search.id, isNot(oldSearch.id));
            expect(fixture.search.properties['resultsRoot'], isNot(oldResults));
            expect(
              fixture.search.properties['searchEntry'],
              const NativeValue.string('field'),
            );
            expect(controller.isAttached, isTrue);
            expect(controller.isActive, isFalse);
            expect(controller.text, 'report');
            expect(
              controller.selection,
              const TextSelection(baseOffset: 1, extentOffset: 4),
            );
            expect(controller.value.composing, TextRange.empty);
            expect(
              fixture.search.properties['composingStart'],
              const NativeValue.int(-1),
            );
            expect(_Results.disposals, phase == 'idle' ? 0 : 1);
            expect(activity, activitiesBeforeReplacement);
            for (final event in ['searchActivity', 'searchResultsRequired']) {
              fixture.root.dispatchEvent(
                NativeEventDescriptor(nodeId: oldSearch.id, eventType: event),
                Uint8List.fromList([1]),
              );
            }
            expect(controller.isActive, isFalse);
            expect(activity, activitiesBeforeReplacement);

            final newOwner = fixture.search.id;
            controller.open();
            expect(
              fixture.root
                  .takePendingMutations()
                  .whereType<SearchActiveMutation>()
                  .map((mutation) => mutation.id),
              [newOwner],
            );
            fixture.event('searchEnvironment', _environment);
            fixture.event('searchResultsRequired', Uint8List.fromList([1]));
            fixture.event('searchActivity', Uint8List.fromList([1]));
            fixture.engine.flush();
            expect(controller.isActive, isTrue);
            expect(_Results.mounts, phase == 'idle' ? 1 : 2);
            fixture.update(configuration(.field));
            expect(fixture.search.id, newOwner);
            expect(controller.isActive, isTrue);
          },
        );
      }
    }
  }

  test('deliberate AppBar remount permits a fresh entry owner', () {
    final controller = AppBarSearchController();
    final fixture = _Fixture(
      AppBarSearch(controller: controller, results: const Text('Results')),
    );
    final oldId = fixture.search.id;
    fixture.barKey = const ValueKey('new-search-owner');
    fixture.update(
      AppBarSearch(
        controller: controller,
        entry: AppBarSearchEntry.none,
        results: const Text('Fresh results'),
      ),
    );
    expect(fixture.search.id, isNot(oldId));
    expect(fixture.engine.committedSnapshot.nodes.containsKey(oldId), isFalse);
    expect(
      fixture.search.properties['searchEntry'],
      const NativeValue.string('none'),
    );
    expect(controller.isAttached, isTrue);
    fixture.dispose();
    controller.dispose();
  });

  test(
    'entry requires independent capability; iOS field with appBar placement is admitted with headings',
    () {
      expect(
        () => _Fixture(
          AppBarSearch(
            controller: AppBarSearchController(),
            entry: AppBarSearchEntry.icon,
            results: const Text('Results'),
          ),
          entryCapability: 0,
        ),
        throwsUnsupportedError,
      );
      // ADR-0044 amendment 2026-11-01: the retired UIKit inline field no
      // longer constrains headings. Dart keeps the requested values; the iOS
      // host maps an explicit field to its separate row for both placements.
      for (final platform in [1, 2]) {
        final controller = AppBarSearchController();
        final fixture = _Fixture(
          AppBarSearch(
            controller: controller,
            entry: AppBarSearchEntry.field,
            placement: AppBarSearchPlacement.appBar,
            results: const Text('Results'),
          ),
          platform: platform,
        );
        expect(
          fixture.search.properties['searchEntry'],
          const NativeValue.string('field'),
        );
        expect(
          fixture.search.properties['searchPlacement'],
          const NativeValue.string('appBar'),
        );
        fixture.dispose();
        controller.dispose();
      }
    },
  );

  test(
    'placement is explicit, independently negotiated and clears on retained search',
    () {
      final controller = AppBarSearchController();
      final fixture = _Fixture(
        AppBarSearch(controller: controller, results: const Text('Results')),
      );
      final id = fixture.search.id;
      expect(fixture.search.properties.containsKey('searchPlacement'), isFalse);
      fixture.update(
        AppBarSearch(
          controller: controller,
          placement: AppBarSearchPlacement.appBar,
          results: const Text('Results'),
        ),
      );
      expect(fixture.search.id, id);
      expect(
        fixture.search.properties['searchPlacement'],
        const NativeValue.string('appBar'),
      );
      fixture.update(
        AppBarSearch(controller: controller, results: const Text('Results')),
      );
      expect(fixture.search.id, id);
      expect(fixture.search.properties.containsKey('searchPlacement'), isFalse);
      fixture.dispose();
      controller.dispose();
      for (final platform in [1, 2]) {
        expect(
          () => _Fixture(
            AppBarSearch(
              controller: AppBarSearchController(),
              placement: AppBarSearchPlacement.appBar,
              results: const Text('Results'),
            ),
            platform: platform,
            placementCapability: 0,
          ),
          throwsUnsupportedError,
        );
      }
    },
  );

  test(
    'icon placement updates and clearing preserve the owner across native activity phases',
    () {
      for (final platform in [1, 2]) {
        final controller = AppBarSearchController(text: 'report');
        final submitted = <String>[];
        AppBarSearch configuration(AppBarSearchPlacement placement) =>
            AppBarSearch(
              controller: controller,
              entry: AppBarSearchEntry.icon,
              placement: placement,
              retainResultsOnClose: true,
              onSubmitted: submitted.add,
              results: const Text('Results'),
            );
        final fixture = _Fixture(
          configuration(AppBarSearchPlacement.automatic),
          platform: platform,
        );
        final id = fixture.search.id;
        final root = fixture.search.properties['resultsRoot'];
        fixture.event('searchEnvironment', _environment);

        // Initial hidden, opening before completed activity, active, dismissing
        // before completion, and completed hidden all permit placement updates.
        for (final phase in [
          'hidden',
          'opening',
          'active',
          'dismissing',
          'closed',
        ]) {
          if (phase == 'opening') controller.open();
          if (phase == 'active') {
            fixture.event('searchResultsRequired', Uint8List.fromList([1]));
            fixture.event('searchActivity', Uint8List.fromList([1]));
          }
          if (phase == 'dismissing') controller.close();
          if (phase == 'closed') {
            fixture.event('searchResultsRequired', Uint8List.fromList([0]));
            fixture.event('searchActivity', Uint8List.fromList([0]));
          }
          for (final placement in [
            AppBarSearchPlacement.appBar,
            AppBarSearchPlacement.automatic,
          ]) {
            fixture.update(configuration(placement));
            expect(fixture.search.id, id, reason: phase);
            expect(
              fixture.search.properties['resultsRoot'],
              root,
              reason: phase,
            );
            expect(
              fixture.search.properties['searchEntry'],
              const NativeValue.string('icon'),
            );
            expect(
              fixture.search.properties['searchPlacement'],
              placement == AppBarSearchPlacement.appBar
                  ? const NativeValue.string('appBar')
                  : isNull,
            );
          }
          expect(fixture.search.id, id);
          expect(
            fixture.search.properties['searchEntry'],
            const NativeValue.string('icon'),
          );
        }
        fixture.event(
          'submit',
          Uint8List.fromList([6, 0, 0, 0, 114, 101, 112, 111, 114, 116]),
        );
        expect(submitted, ['report']);
        expect(controller.text, 'report');
        fixture.dispose();
        controller.dispose();
      }
    },
  );

  test(
    'content source admission rejects both and neither with assertions disabled',
    () async {
      const script = 'test/support/search_content_validation.dart';
      final path = File(script).existsSync()
          ? script
          : 'packages/natively_widgets/$script';
      final result = await Process.run(Platform.resolvedExecutable, [path]);
      expect(result.exitCode, 0, reason: '${result.stdout}\n${result.stderr}');
      expect(result.stdout, contains('both and neither rejected'));
    },
  );
  test(
    'builder observes text only in local context and preserves identity',
    () {
      final controller = AppBarSearchController(text: 'initial');
      final callbacks = <String>[];
      final submissions = <String>[];
      final contexts = <Size>[];
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          resultsBuilder: (context, query) {
            contexts.add(MediaQuery.of(context).size);
            expect(Directionality.of(context), TextDirection.ltr);
            return _QueryResults(query: query);
          },
          onChanged: callbacks.add,
          onSubmitted: submissions.add,
        ),
      );
      fixture.event('searchEnvironment', _environment);
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_QueryResults.queries.last, 'initial');
      expect(contexts.last, const Size(320, 400));
      final id = fixture.engine.committedSnapshot.nodes.values
          .singleWhere(
            (n) =>
                n.properties['text'] ==
                const NativeStringValue('Query: initial'),
          )
          .id;
      final builds = _QueryResults.queries.length;
      controller.value = const TextEditingValue(
        text: 'initial',
        selection: TextSelection.collapsed(offset: 2),
        composing: TextRange(start: 0, end: 2),
      );
      fixture.engine.flush();
      expect(_QueryResults.queries.length, builds);
      controller.text = 'intermediate';
      controller.text = 'latest';
      fixture.engine.flush();
      expect(_QueryResults.queries.last, 'latest');
      fixture.event(
        'edit',
        const NativeTextEditingPayload(
          text: 'native',
          selectionBase: 6,
          selectionExtent: 6,
          composingStart: -1,
          composingEnd: -1,
        ).encode(),
      );
      fixture.engine.flush();
      expect(_QueryResults.queries.last, 'native');
      expect(callbacks, ['native']);
      fixture.event('submit', const NativeTextSubmitPayload('native').encode());
      fixture.engine.flush();
      expect(submissions, ['native']);
      expect(_QueryResults.mounts, 1);
      expect(
        fixture.engine.committedSnapshot.nodes[id]!.properties['text'],
        const NativeStringValue('Query: native'),
      );
      controller.clear();
      fixture.engine.flush();
      expect(_QueryResults.queries.last, '');
      fixture.dispose();
      expect(_QueryResults.disposals, 1);
      controller.dispose();
    },
  );

  test(
    'retention freezes delivered query, resumes and cannot cancel release',
    () {
      final controller = AppBarSearchController(text: 'first');
      AppBarSearch config(bool retain) => AppBarSearch(
        controller: controller,
        retainResultsOnClose: retain,
        resultsBuilder: (context, query) => _QueryResults(query: query),
      );
      final fixture = _Fixture(config(true));
      fixture.event('searchEnvironment', _environment);
      fixture.engine.flush();
      expect(_QueryResults.mounts, 0);
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      final root = fixture.search.properties['resultsRoot'];
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.engine.flush();
      final builds = _QueryResults.queries.length;
      controller.text = 'hidden';
      fixture.engine.flush();
      expect(_QueryResults.queries.length, builds);
      fixture.update(config(true));
      expect(_QueryResults.queries.last, 'first');
      expect(_QueryResults.disposals, 0);
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_QueryResults.queries.last, 'hidden');
      expect(_QueryResults.mounts, 1);
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.engine.flush();
      fixture.update(config(false));
      expect(_QueryResults.disposals, 1);
      fixture.update(config(true));
      expect(_QueryResults.mounts, 1);
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_QueryResults.mounts, 2);
      expect(fixture.search.properties['resultsRoot'], root);
      fixture.update(config(false));
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      // Enabling retention after release was recorded cannot undo it.
      fixture.update(config(true));
      expect(_QueryResults.disposals, 2);
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_QueryResults.mounts, 3);
      fixture.dispose();
      expect(_QueryResults.disposals, 3);
      controller.dispose();
    },
  );

  test('content sources are exclusive and validated before mounting', () {
    final controller = AppBarSearchController();
    expect(
      () => AppBarSearch(controller: controller),
      throwsA(isA<AssertionError>()),
    );
    expect(
      () => AppBarSearch(
        controller: controller,
        results: const Text('Direct'),
        resultsBuilder: (context, query) => const Text('Builder'),
      ),
      throwsA(isA<AssertionError>()),
    );
    expect(controller.isAttached, isFalse);
    controller.dispose();
  });

  test(
    'retained close coalescing and controller replacement keep current State',
    () {
      final first = AppBarSearchController(text: 'one');
      final second = AppBarSearchController(text: 'two');
      AppBarSearch config(AppBarSearchController controller) => AppBarSearch(
        controller: controller,
        retainResultsOnClose: true,
        resultsBuilder: (context, query) => _QueryResults(query: query),
      );
      final fixture = _Fixture(config(first));
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchEnvironment', _environment);
      fixture.engine.flush();
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.update(config(second));
      expect(_QueryResults.queries.last, 'one');
      first.text = 'retired';
      second.text = 'newest';
      fixture.engine.flush();
      expect(_QueryResults.queries.last, 'one');
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_QueryResults.queries.last, 'newest');
      expect(_QueryResults.mounts, 1);
      expect(_QueryResults.disposals, 0);
      fixture.dispose();
      expect(_QueryResults.disposals, 1);
      first.dispose();
      second.dispose();
    },
  );

  test('direct results receive no query-only invalidation', () {
    final controller = AppBarSearchController();
    final fixture = _Fixture(
      AppBarSearch(
        controller: controller,
        retainResultsOnClose: true,
        results: const _QueryResults(query: 'direct'),
      ),
    );
    fixture.event('searchEnvironment', _environment);
    fixture.event('searchResultsRequired', Uint8List.fromList([1]));
    fixture.engine.flush();
    final builds = _QueryResults.queries.length;
    controller.text = 'unrelated';
    fixture.engine.flush();
    expect(_QueryResults.queries.length, builds);
    fixture.dispose();
    controller.dispose();
  });

  setUp(() {
    _QueryResults.queries.clear();
    _QueryResults.mounts = 0;
    _QueryResults.disposals = 0;
    _Results.mounts = 0;
    _Results.disposals = 0;
    _Results.listenerCalls = 0;
  });

  test(
    'completed release survives close and reopen coalesced before one rebuild',
    () {
      final controller = AppBarSearchController();
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          results: _Results(listenTo: controller),
        ),
      );
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchEnvironment', _environment);
      fixture.engine.flush();
      final rootId = fixture.search.properties['resultsRoot'];
      controller.text = 'first';
      expect(_Results.listenerCalls, 1);
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      expect(
        _Results.disposals,
        0,
        reason: 'Events schedule normal reconciliation',
      );
      fixture.engine.flush();
      expect(_Results.mounts, 2);
      expect(_Results.disposals, 1);
      expect(fixture.search.properties['resultsRoot'], rootId);
      controller.text = 'current';
      expect(
        _Results.listenerCalls,
        2,
        reason: 'Only the fresh listener remains',
      );
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.engine.flush();
      controller.text = 'hidden';
      expect(_Results.listenerCalls, 2);
      expect(_Results.disposals, 2);
      fixture.event('searchEnvironment', _environment);
      fixture.engine.flush();
      expect(
        _Results.mounts,
        2,
        reason: 'Delayed geometry never authorizes remount',
      );
      fixture.dispose();
      expect(_Results.disposals, 2);
      controller.dispose();
    },
  );

  test(
    'cancelled dismissal preserves results and reversed opening releases without public activity',
    () {
      final controller = AppBarSearchController();
      final activity = <bool>[];
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          results: const _Results(),
          onActiveChanged: activity.add,
        ),
      );
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchEnvironment', _environment);
      fixture.engine.flush();
      controller.close();
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_Results.mounts, 1);
      expect(_Results.disposals, 0);
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.engine.flush();
      expect(_Results.disposals, 1);
      expect(activity, isEmpty);
      expect(controller.isActive, isFalse);
      fixture.dispose();
      controller.dispose();
    },
  );

  test(
    'controller replacement and hidden configuration updates do not remount results',
    () {
      final first = AppBarSearchController();
      final next = AppBarSearchController();
      final fixture = _Fixture(
        AppBarSearch(controller: first, results: const _Results()),
      );
      fixture.event('searchEnvironment', _environment);
      fixture.update(
        AppBarSearch(
          controller: next,
          results: const _Results(),
          hintText: 'Changed',
        ),
      );
      expect(_Results.mounts, 0);
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      fixture.update(
        AppBarSearch(controller: first, results: const _Results()),
      );
      expect(_Results.mounts, 1);
      expect(_Results.disposals, 0);
      final retiredId = fixture.search.id;
      fixture.dispose();
      expect(_Results.disposals, 1);
      fixture.root.dispatchEvent(
        NativeEventDescriptor(
          nodeId: retiredId,
          eventType: 'searchResultsRequired',
        ),
        Uint8List.fromList([1]),
      );
      expect(_Results.mounts, 1);
      first.dispose();
      next.dispose();
    },
  );

  test('results lifecycle accepts only the exact binary event contract', () {
    final controller = AppBarSearchController();
    final fixture = _Fixture(
      AppBarSearch(controller: controller, results: const _Results()),
    );
    for (final invalid in <Object>[
      true,
      <int>[1],
      Uint8List(0),
      Uint8List.fromList([2]),
      Uint8List.fromList([1, 0]),
    ]) {
      expect(
        () => fixture.event('searchResultsRequired', invalid),
        throwsFormatException,
      );
    }
    fixture.event('searchEnvironment', _environment);
    fixture.engine.flush();
    expect(_Results.mounts, 0);
    fixture.dispose();
    controller.dispose();
  });

  test(
    'search rejects incompatible hidden release hosts before feature effects',
    () {
      for (final platform in [1, 2]) {
        for (final capability in [0, 2]) {
          final controller = AppBarSearchController();
          expect(
            () => _Fixture(
              AppBarSearch(controller: controller, results: const _Results()),
              releaseCapability: capability,
              platform: platform,
            ),
            throwsUnsupportedError,
          );
          expect(controller.isAttached, isFalse);
          expect(_Results.mounts, 0);
          controller.dispose();
        }
      }
    },
  );

  test('search requires its independent results lifecycle capability', () {
    for (final capability in [0, 2]) {
      final controller = AppBarSearchController();
      expect(
        () => _Fixture(
          AppBarSearch(controller: controller, results: const _Results()),
          lifecycleCapability: capability,
        ),
        throwsUnsupportedError,
      );
      controller.dispose();
    }
  });

  test(
    'controller commands require attachment and activity follows completed native state',
    () {
      final controller = AppBarSearchController(text: 'initial');
      expect(controller.open, throwsStateError);
      final activities = <bool>[];
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          results: const Text('Results'),
          onActiveChanged: activities.add,
        ),
      );
      expect(controller.isAttached, isTrue);
      expect(
        fixture.search.properties['text'],
        const NativeStringValue('initial'),
      );
      controller.open();
      expect(controller.isActive, isFalse);
      expect(
        fixture.root
            .takePendingMutations()
            .whereType<SearchActiveMutation>()
            .single
            .active,
        isTrue,
      );
      fixture.event('searchActivity', Uint8List.fromList([1]));
      fixture.event('searchActivity', Uint8List.fromList([1]));
      expect(controller.isActive, isTrue);
      controller.close();
      expect(controller.isActive, isTrue);
      fixture.event('searchActivity', Uint8List.fromList([0]));
      expect(activities, [true, false]);
      fixture.dispose();
      expect(controller.isAttached, isFalse);
      expect(controller.isActive, isFalse);
      controller.dispose();
    },
  );

  test(
    'user edits update value before current callback, programmatic updates do not echo',
    () {
      final controller = AppBarSearchController();
      final callbacks = <String>[];
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          results: const Text('Results'),
          onChanged: (_) => fail('stale callback'),
        ),
      );
      final id = fixture.search.id;
      fixture.update(
        AppBarSearch(
          controller: controller,
          results: const Text('Results'),
          onChanged: (value) {
            expect(controller.text, value);
            callbacks.add(value);
          },
        ),
      );
      final payload = const NativeTextEditingPayload(
        text: 'café',
        selectionBase: 4,
        selectionExtent: 4,
        composingStart: 0,
        composingEnd: 4,
      ).encode();
      fixture.event('edit', payload);
      fixture.event('edit', payload);
      expect(callbacks, ['café']);
      expect(controller.value.composing, const TextRange(start: 0, end: 4));
      controller.text = 'programmatic';
      fixture.engine.flush();
      expect(callbacks, ['café']);
      expect(fixture.search.id, id);
      expect(
        fixture.search.properties['text'],
        const NativeStringValue('programmatic'),
      );
      fixture.dispose();
      controller.dispose();
    },
  );

  test(
    'results require native presentation and dispose before fresh identical-bounds reopen',
    () {
      _Results.mounts = 0;
      _Results.disposals = 0;
      final controller = AppBarSearchController();
      final fixture = _Fixture(
        AppBarSearch(controller: controller, results: const _Results()),
      );
      final resultId = fixture.search.properties['resultsRoot'];
      expect(_Results.mounts, 0);
      fixture.event('searchEnvironment', _environment);
      fixture.engine.flush();
      expect(
        _Results.mounts,
        0,
        reason: 'Geometry is not presentation authority',
      );
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_Results.mounts, 1);
      final label = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (node) =>
            node.properties['text'] == const NativeStringValue('Results 320.0'),
      );
      fixture.event('searchActivity', Uint8List.fromList([0]));
      fixture.engine.flush();
      expect(
        _Results.disposals,
        0,
        reason: 'Public activity is not a release signal',
      );
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.engine.flush();
      expect(_Results.disposals, 1);
      expect(
        fixture.engine.committedSnapshot.nodes.containsKey(label.id),
        isFalse,
      );
      expect(fixture.search.properties['resultsRoot'], resultId);
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_Results.mounts, 2);
      final fresh = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (node) =>
            node.properties['text'] == const NativeStringValue('Results 320.0'),
      );
      expect(fresh.id, isNot(label.id));
      expect(fixture.search.properties['resultsRoot'], resultId);
      fixture.dispose();
      expect(_Results.disposals, 2);
      controller.dispose();
    },
  );

  test(
    'controller replacement keeps node and transfers completed activity without callback',
    () {
      final first = AppBarSearchController(text: 'one');
      final second = AppBarSearchController(text: 'two');
      final fixture = _Fixture(
        AppBarSearch(controller: first, results: const Text('Results')),
      );
      final id = fixture.search.id;
      fixture.event('searchActivity', Uint8List.fromList([1]));
      fixture.update(
        AppBarSearch(
          controller: second,
          results: const Text('Results'),
          onActiveChanged: (_) =>
              fail('replacement is not a native transition'),
        ),
      );
      expect(first.isAttached, isFalse);
      expect(first.isActive, isFalse);
      expect(second.isAttached, isTrue);
      expect(second.isActive, isTrue);
      expect(fixture.search.id, id);
      expect(fixture.search.properties['text'], const NativeStringValue('two'));
      fixture.dispose();
      first.dispose();
      second.dispose();
    },
  );

  test(
    'results can mount a real scrollable subtree after its environment arrives',
    () {
      final controller = AppBarSearchController();
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          results: Column(
            children: [
              const Text('Recent documents'),
              Expanded(
                child: ListView(
                  children: [
                    TextButton(
                      onPressed: () {},
                      child: const Text('Annual report'),
                    ),
                    const Text('Finance · Updated today'),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchEnvironment', _environment);
      fixture.engine.flush();
      expect(fixture.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
      expect(
        fixture.engine.committedSnapshot.nodes.values.any(
          (node) =>
              node.properties['title'] ==
              const NativeStringValue('Annual report'),
        ),
        isTrue,
      );
      fixture.dispose();
      controller.dispose();
    },
  );

  test(
    'retained results resize without traversing native-owned search geometry',
    () {
      final controller = AppBarSearchController();
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          results: ListView(
            children: [
              TextButton(onPressed: () {}, child: const Text('Annual report')),
            ],
          ),
        ),
      );
      final searchId = fixture.search.id;
      final resultId =
          (fixture.search.properties['resultsRoot'] as NativeIntValue).value;
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      NativeNode? retainedScroll;
      for (final height in [400.0, 220.0, 400.0, 300.0]) {
        fixture.event(
          'searchEnvironment',
          NativeEnvironmentSnapshot(
            logicalWidth: 320,
            logicalHeight: height,
            devicePixelRatio: 2,
            paddingLeft: 0,
            paddingTop: 0,
            paddingRight: 0,
            paddingBottom: 0,
            viewPaddingLeft: 0,
            viewPaddingTop: 0,
            viewPaddingRight: 0,
            viewPaddingBottom: 0,
            viewInsetsLeft: 0,
            viewInsetsTop: 0,
            viewInsetsRight: 0,
            viewInsetsBottom: 0,
            orientation: 0,
            textDirection: 1,
          ),
        );
        fixture.engine.flush();
        final nodes = fixture.engine.committedSnapshot.nodes;
        final result = nodes[NativeNodeId(resultId)]!;
        final scroll = nodes.values.singleWhere(
          (node) => node.viewType.value == 'UIScrollView',
        );
        expect(result.frame.width, 320);
        expect(result.frame.height, height);
        expect(scroll.frame.height, height);
        expect(fixture.search.id, searchId);
        if (retainedScroll != null) expect(scroll.id, retainedScroll.id);
        retainedScroll = scroll;
        expect(fixture.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
      }
      fixture.dispose();
      controller.dispose();
    },
  );

  test('missing search capability fails explicitly before transport', () {
    final controller = AppBarSearchController();
    expect(
      () => _Fixture(
        AppBarSearch(controller: controller, results: const Text('Results')),
        capability: 0,
      ),
      throwsUnsupportedError,
    );
  });

  test(
    'submission uses only the current callback and removal does not echo',
    () {
      final controller = AppBarSearchController(text: 'report');
      final calls = <String>[];
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          results: const Text('Results'),
          onSubmitted: (_) => fail('retired callback'),
        ),
      );
      final id = fixture.search.id;
      fixture.update(
        AppBarSearch(
          controller: controller,
          results: const Text('Results'),
          onSubmitted: calls.add,
        ),
      );
      fixture.event('submit', const NativeTextSubmitPayload('report').encode());
      expect(calls, ['report']);
      fixture.update(
        AppBarSearch(controller: controller, results: const Text('Results')),
      );
      fixture.event(
        'submit',
        const NativeTextSubmitPayload('removed').encode(),
      );
      expect(calls, ['report']);
      expect(fixture.search.id, id);
      fixture.dispose();
      controller.dispose();
    },
  );

  test('queued activity from a replaced controller is retired', () {
    final first = AppBarSearchController();
    final next = AppBarSearchController();
    final fixture = _Fixture(
      AppBarSearch(controller: first, results: const Text('Results')),
    );
    first.open();
    fixture.update(
      AppBarSearch(controller: next, results: const Text('Results')),
    );
    expect(
      fixture.root.takePendingMutations().whereType<SearchActiveMutation>(),
      isEmpty,
    );
    next.open();
    expect(
      fixture.root
          .takePendingMutations()
          .whereType<SearchActiveMutation>()
          .single
          .active,
      isTrue,
    );
    fixture.dispose();
    first.dispose();
    next.dispose();
  });

  test('malformed events cannot change editing or completed activity', () {
    final controller = AppBarSearchController(text: 'retained');
    final fixture = _Fixture(
      AppBarSearch(controller: controller, results: const Text('Results')),
    );
    expect(
      () => fixture.event('searchActivity', Uint8List.fromList([2])),
      throwsFormatException,
    );
    expect(
      () => fixture.event('edit', Uint8List.fromList([1])),
      throwsFormatException,
    );
    expect(controller.text, 'retained');
    expect(controller.isActive, isFalse);
    fixture.dispose();
    controller.dispose();
  });

  // UIKit's completed dismissal reports its cleared query through the ordinary
  // edit event before results-required and activity become false (iOS 26.4,
  // 27.0 and 18.7.9 native evidence). These tests replay that exact native
  // ordering; they do not restore the previous Dart query.
  Uint8List nativeQuery(String text) => NativeTextEditingPayload(
    text: text,
    selectionBase: text.length,
    selectionExtent: text.length,
    composingStart: -1,
    composingEnd: -1,
  ).encode();

  void resetQueryResults() {
    _QueryResults.queries.clear();
    _QueryResults.mounts = 0;
    _QueryResults.disposals = 0;
  }

  test(
    'retained results reopen with UIKit-cleared query and the same State',
    () {
      resetQueryResults();
      final controller = AppBarSearchController(text: 'kept');
      final changes = <String>[];
      final activities = <bool>[];
      var reopenOnClose = false;
      AppBarSearch config(void Function(String) onChanged) => AppBarSearch(
        controller: controller,
        retainResultsOnClose: true,
        resultsBuilder: (context, query) => _QueryResults(query: query),
        onChanged: onChanged,
        onActiveChanged: (active) {
          activities.add(active);
          if (!active && reopenOnClose) controller.open();
        },
      );
      final fixture = _Fixture(config(changes.add));
      fixture.event('searchEnvironment', _environment);
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchActivity', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_QueryResults.mounts, 1);
      expect(_QueryResults.queries.last, 'kept');

      // Close: UIKit clears the query, then completes hidden.
      fixture.event('edit', nativeQuery(''));
      fixture.engine.flush();
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.event('searchActivity', Uint8List.fromList([0]));
      fixture.engine.flush();
      expect(changes, ['']);
      expect(activities, [true, false]);
      expect(controller.text, '');
      expect(fixture.search.properties['text'], const NativeStringValue(''));
      expect(_QueryResults.queries.last, '');
      expect(_QueryResults.disposals, 0);

      // Reopen: the same retained State receives the current query once.
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchActivity', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_QueryResults.mounts, 1);
      expect(_QueryResults.disposals, 0);
      expect(_QueryResults.queries.last, '');
      expect(activities, [true, false, true]);

      // Replaced callbacks: only the current onChanged observes later edits.
      final current = <String>[];
      fixture.update(config(current.add));
      fixture.event('edit', nativeQuery('next'));
      fixture.engine.flush();
      expect(changes, ['']);
      expect(current, ['next']);
      expect(_QueryResults.queries.last, 'next');

      // Reopening from onActiveChanged(false) requests native activation once
      // after the completed close; the retained State stays mounted.
      reopenOnClose = true;
      fixture.root.takePendingMutations();
      fixture.event('edit', nativeQuery(''));
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.event('searchActivity', Uint8List.fromList([0]));
      expect(
        fixture.root
            .takePendingMutations()
            .whereType<SearchActiveMutation>()
            .map((mutation) => mutation.active),
        [true],
      );
      reopenOnClose = false;
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchActivity', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(current, ['next', '']);
      expect(activities, [true, false, true, false, true]);
      expect(_QueryResults.mounts, 1);
      expect(_QueryResults.disposals, 0);

      // Rapid close/reopen coalesced before one build keeps the lifetime.
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.event('searchActivity', Uint8List.fromList([0]));
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchActivity', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(activities, [true, false, true, false, true, false, true]);
      expect(_QueryResults.mounts, 1);
      expect(_QueryResults.disposals, 0);
      expect(_QueryResults.queries.last, '');

      fixture.dispose();
      expect(_QueryResults.disposals, 1);
      controller.dispose();
    },
  );

  test(
    'default disposal releases on UIKit close and remounts with its query',
    () {
      resetQueryResults();
      final controller = AppBarSearchController(text: 'kept');
      final changes = <String>[];
      final activities = <bool>[];
      final fixture = _Fixture(
        AppBarSearch(
          controller: controller,
          resultsBuilder: (context, query) => _QueryResults(query: query),
          onChanged: changes.add,
          onActiveChanged: activities.add,
        ),
      );
      fixture.event('searchEnvironment', _environment);
      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchActivity', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_QueryResults.mounts, 1);

      fixture.event('edit', nativeQuery(''));
      fixture.event('searchResultsRequired', Uint8List.fromList([0]));
      fixture.event('searchActivity', Uint8List.fromList([0]));
      fixture.engine.flush();
      expect(changes, ['']);
      expect(activities, [true, false]);
      expect(_QueryResults.disposals, 1);

      fixture.event('searchResultsRequired', Uint8List.fromList([1]));
      fixture.event('searchActivity', Uint8List.fromList([1]));
      fixture.engine.flush();
      expect(_QueryResults.mounts, 2);
      expect(_QueryResults.queries.last, '');
      expect(activities, [true, false, true]);

      fixture.dispose();
      expect(_QueryResults.disposals, 2);
      controller.dispose();
    },
  );

  // The bar follows ambient direction (`appBarDirection`); an explicit title
  // direction is text-only. Search must keep its retained owner across
  // direction and title transitions.
  void expectSearchBarDirection(
    _Fixture fixture,
    int direction, {
    required NativeNodeId searchId,
    required int platform,
    String? title,
    TextDirection? titleDirection,
  }) {
    final bar = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );
    expect(bar.properties['appBarDirection'], NativeValue.int(direction));
    expect(
      bar.properties['appBarTitle.textDirection'],
      titleDirection == null
          ? isNull
          : NativeValue.int(titleDirection == TextDirection.rtl ? 0 : 1),
    );
    final titleKeys = bar.properties.keys
        .where((key) => key.startsWith('appBarTitle.'))
        .toSet();
    if (title == null) {
      expect(titleKeys, isEmpty);
    } else {
      expect(bar.properties['appBarTitle.text'], NativeValue.string(title));
    }
    expect(fixture.search.id, searchId);
    // Android static bars are measured; UIKit owns iOS bar geometry.
    final requests = fixture.measurement.appBarRequests;
    if (platform == 2) {
      expect(requests, isNotEmpty);
      expect(requests.last.direction, direction);
      expect(requests.last.title, title ?? '');
    }
  }

  test(
    'titleless search bars track ambient direction with one search owner',
    () {
      for (final platform in [1, 2]) {
        final controller = AppBarSearchController();
        final activity = <String>[];
        var generation = 0;
        AppBarSearch config() {
          final current = generation;
          return AppBarSearch(
            controller: controller,
            placement: AppBarSearchPlacement.appBar,
            entry: AppBarSearchEntry.field,
            results: const Text('Results'),
            onActiveChanged: (active) => activity.add('$current $active'),
          );
        }

        final fixture = _Fixture(config(), platform: platform, headings: false);
        final searchId = fixture.search.id;
        expectSearchBarDirection(
          fixture,
          1,
          searchId: searchId,
          platform: platform,
        );
        for (final (ambient, expected) in [
          (TextDirection.rtl, 0),
          (TextDirection.ltr, 1),
        ]) {
          generation++;
          fixture.direction = ambient;
          fixture.update(config());
          expectSearchBarDirection(
            fixture,
            expected,
            searchId: searchId,
            platform: platform,
          );
          activity.clear();
          fixture.event('searchActivity', Uint8List.fromList([1]));
          fixture.event('searchActivity', Uint8List.fromList([0]));
          expect(activity, ['$generation true', '$generation false']);
        }
        fixture.dispose();
        controller.dispose();
      }
    },
  );

  test('search bars follow ambient direction across title transitions', () {
    for (final platform in [1, 2]) {
      final controller = AppBarSearchController();
      final activity = <String>[];
      var generation = 0;
      AppBarSearch config() {
        final current = generation;
        return AppBarSearch(
          controller: controller,
          results: const Text('Results'),
          onActiveChanged: (active) => activity.add('$current $active'),
        );
      }

      final fixture = _Fixture(config(), platform: platform);
      final searchId = fixture.search.id;
      void step(
        TextDirection ambient, {
        String? title,
        TextDirection? titleDirection,
      }) {
        generation++;
        fixture.direction = ambient;
        fixture.headings = title != null;
        fixture.title = title == null
            ? null
            : Text(title, textDirection: titleDirection);
        fixture.update(config());
        expectSearchBarDirection(
          fixture,
          ambient == TextDirection.rtl ? 0 : 1,
          searchId: searchId,
          platform: platform,
          title: title,
          titleDirection: titleDirection,
        );
        activity.clear();
        fixture.event('searchActivity', Uint8List.fromList([1]));
        fixture.event('searchActivity', Uint8List.fromList([0]));
        expect(activity, ['$generation true', '$generation false']);
      }

      step(TextDirection.rtl, title: 'Documents');
      step(
        TextDirection.rtl,
        title: 'Documents',
        titleDirection: TextDirection.ltr,
      );
      step(TextDirection.rtl, title: 'Documents');
      step(TextDirection.rtl);
      step(TextDirection.ltr);
      step(
        TextDirection.ltr,
        title: 'Documents',
        titleDirection: TextDirection.rtl,
      );
      step(
        TextDirection.rtl,
        title: 'Documents',
        titleDirection: TextDirection.rtl,
      );
      step(TextDirection.ltr);
      fixture.dispose();
      controller.dispose();
    }
  });
}
