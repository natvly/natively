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
    final height = request.fontSize >= 40 ? 91.0 : 61.0;
    return MeasurementResult(size: Size(request.width, height));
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
  int paintVersion = 0,
  int statusIconVersion = 0,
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
  appBarPaintVersion: paintVersion,
  appBarStatusIconVersion: statusIconVersion,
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

class _ThemedBar extends StatelessWidget {
  const _ThemedBar(this.data, {this.local, required this.bar});

  final AppBarThemeData data;
  final AppBarThemeData? local;
  final Widget bar;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(brightness: Brightness.light, appBarTheme: data),

      child: local == null ? bar : AppBarTheme(data: local!, child: bar),
    );
  }
}

void main() {
  NativeNode bar(_Fixture f) => f.engine.committedSnapshot.nodes.values
      .singleWhere((n) => n.viewType.value == 'AppBar');

  test(
    'scoped native item defaults update retained controls independently',
    () {
      void pressed() {}
      final leading = IconButton(
        onPressed: pressed,
        tooltip: 'Leading glyph',

        icon: const Icon.adaptive(
          material: Icons.menu,
          sfSymbol: SFSymbols.line3Horizontal,
        ),
      );
      final trailing = IconButton(
        onPressed: pressed,
        tooltip: 'Trailing glyph',

        icon: const Icon.adaptive(
          material: Icons.check,
          sfSymbol: SFSymbols.checkmark,
        ),
      );
      final save = TextButton(
        onPressed: pressed,

        child: const Text(
          'Save',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      );
      const theme = AppBarThemeData(
        iconTheme: IconThemeData(size: 34, color: Color(0xffcc00cc)),
        actionsIconTheme: IconThemeData(size: 28, color: Color(0xff008800)),
        toolbarTextStyle: TextStyle(fontSize: 22, color: Color(0xffaa0000)),
      );
      _ThemedBar screen(AppBarThemeData defaults, {IconThemeData? action}) {
        return _ThemedBar(
          defaults,

          bar: AppBar(
            actionsIconTheme: action,

            title: const Text('Toolbar'),

            leading: leading,

            actions: [trailing, save],
          ),
        );
      }

      for (final platform in [1, 2]) {
        final fixture = _Fixture(screen(theme), context: _contextFor(platform));
        addTearDown(fixture.dispose);
        NativeNode item(String name, {String key = 'semanticsLabel'}) =>
            fixture.engine.committedSnapshot.nodes.values.singleWhere(
              (node) => node.properties[key] == NativeStringValue(name),
            );
        final beforeLead = item('Leading glyph');
        final beforeTrail = item('Trailing glyph');
        final beforeSave = item('Save', key: 'title');
        expect(
          beforeLead.properties['buttonIconSize'],
          const NativeDoubleValue(34),
        );
        expect(
          beforeTrail.properties['buttonIconSize'],
          const NativeDoubleValue(28),
        );
        expect(
          beforeTrail.properties['buttonIconColor'],
          const NativeColorValue(0xff008800),
        );
        expect(
          beforeSave.properties['buttonFontSize'],
          const NativeDoubleValue(22),
        );
        expect(
          beforeSave.properties['textColor'],
          const NativeColorValue(0xffaa0000),
        );
        expect(
          beforeSave.properties['buttonResolvedForeground'],
          const NativeBoolValue(true),
        );
        expect(
          beforeSave.properties['buttonFontWeight'],
          const NativeIntValue(700),
        );

        fixture.update(
          screen(theme, action: const IconThemeData(color: Color(0xff0055bf))),
        );
        final local = item('Trailing glyph');
        expect(local.id, beforeTrail.id);
        expect(
          local.properties['buttonIconColor'],
          const NativeColorValue(0xff0055bf),
        );
        expect(
          local.properties['buttonIconSize'],
          NativeDoubleValue(platform == 1 ? 0 : -1),
        );
        expect(
          item('Leading glyph').properties['buttonIconSize'],
          const NativeDoubleValue(34),
        );

        fixture.update(screen(const AppBarThemeData()));
        expect(item('Leading glyph').id, beforeLead.id);
        expect(item('Trailing glyph').id, beforeTrail.id);
        expect(item('Trailing glyph').properties['buttonIconColor'], isNull);
        expect(item('Save', key: 'title').id, beforeSave.id);
        expect(
          item('Save', key: 'title').properties['buttonResolvedForeground'],
          const NativeBoolValue(false),
        );
      }
    },
  );

  test('compact spacing and row padding negotiate independently', () {
    const theme = AppBarThemeData(
      titleSpacing: 26,
      actionsPadding: EdgeInsetsDirectional.fromSTEB(8, 3, 15, 7),
      android: AndroidAppBarThemeData(startPadding: 10),
    );
    const themed = _ThemedBar(
      theme,
      local: theme,
      bar: AppBar(title: Text('Items')),
    );
    for (final version in [5, 6, 7]) {
      final fixture = _Fixture(
        themed,
        context: _contextFor(2, staticVersion: version),
      );
      addTearDown(fixture.dispose);
      final id = bar(fixture).id;
      StaticAppBarMeasurementRequest fitted() =>
          fixture.service.appBarRequests.last;

      expect(fitted().startPadding, version >= 6 ? 10 : null);
      expect(fitted().titleSpacing, version == 7 ? 26 : null);
      expect(
        fitted().actionsPadding,
        version == 7 ? (start: 8.0, top: 3.0, end: 15.0, bottom: 7.0) : null,
      );
      expect(
        bar(fixture).properties['appBarActionsPaddingEnd'],
        version == 7 ? const NativeDoubleValue(15) : null,
      );

      fixture.update(
        const _ThemedBar(
          theme,
          local: theme,
          bar: AppBar(
            title: Text('Items'),
            titleSpacing: 0,
            actionsPadding: EdgeInsets.zero,
          ),
        ),
      );
      expect(fitted().titleSpacing, version == 7 ? 0 : null);
      expect(
        fitted().actionsPadding,
        version == 7 ? (start: 0.0, top: 0.0, end: 0.0, bottom: 0.0) : null,
      );

      fixture.update(
        const _ThemedBar(
          theme,
          local: AppBarThemeData(titleSpacing: 5),
          bar: AppBar(title: Text('Items')),
        ),
      );
      expect(fitted().titleSpacing, version == 7 ? 5 : null);
      expect(fitted().actionsPadding, isNull);
      expect(bar(fixture).properties['appBarActionsPaddingEnd'], isNull);
      expect(bar(fixture).id, id);
    }
    expect(theme.copyWith(), theme);
    expect(theme.copyWith(titleSpacing: 0), isNot(theme));
  });

  test(
    'physical insets map to RTL menu geometry and expanded bars omit compact spacing',
    () {
      const appBar = AppBar(
        title: Text('Items'),
        titleSpacing: 10,
        actionsPadding: EdgeInsets.fromLTRB(4, 3, 8, 1),
      );
      final fixture = _Fixture(
        const Directionality(textDirection: TextDirection.rtl, child: appBar),
        context: _contextFor(2, staticVersion: 7),
      );
      addTearDown(fixture.dispose);
      expect(fixture.service.appBarRequests.last.actionsPadding, (
        start: 8.0,
        top: 3.0,
        end: 4.0,
        bottom: 1.0,
      ));
      fixture.update(
        const Directionality(
          textDirection: TextDirection.rtl,
          child: AppBar(
            title: Text('Items'),
            titleSize: AppBarTitleSize.large,
            titleSpacing: 10,
            actionsPadding: EdgeInsets.all(4),
          ),
        ),
      );
      expect(fixture.service.appBarRequests.last.titleSpacing, isNull);
      expect(fixture.service.appBarRequests.last.actionsPadding, isNull);

      final ios = _Fixture(appBar, context: _contextFor(1));
      addTearDown(ios.dispose);
      expect(bar(ios).properties['appBarTitleSpacing'], isNull);
      expect(bar(ios).properties['appBarActionsPaddingStart'], isNull);
    },
  );

  test('application and local AppBar themes resolve each Android field', () {
    const application = AppBarThemeData(
      centerTitle: false,
      android: AndroidAppBarThemeData(
        titleAlignment: AndroidAppBarTitleAlignment.center,
        startPadding: 8,
        endPadding: 11,
      ),
    );
    const inherited = AppBar(title: Text('Inherited'));
    final fixture = _Fixture(
      const _ThemedBar(application, bar: inherited),
      context: _contextFor(2, staticVersion: 6),
    );
    addTearDown(fixture.dispose);

    final id = bar(fixture).id;
    expect(
      bar(fixture).properties['appBarTitleAlignment'],
      const NativeValue.int(2),
    );
    expect(fixture.service.appBarRequests.last.startPadding, 8);
    expect(fixture.service.appBarRequests.last.endPadding, 11);

    fixture.update(
      const _ThemedBar(
        application,
        bar: AppBar(
          title: Text('Inherited'),
          centerTitle: false,
          android: AndroidAppBarStyle(endPadding: 0),
        ),
      ),
    );
    expect(bar(fixture).id, id);
    expect(
      bar(fixture).properties['appBarTitleAlignment'],
      const NativeValue.int(1),
    );
    expect(fixture.service.appBarRequests.last.startPadding, 8);
    expect(fixture.service.appBarRequests.last.endPadding, 0);

    fixture.update(
      const _ThemedBar(application, local: AppBarThemeData(), bar: inherited),
    );
    expect(bar(fixture).properties['appBarTitleAlignment'], isNull);
    expect(fixture.service.appBarRequests.last.startPadding, isNull);
    expect(fixture.service.appBarRequests.last.endPadding, isNull);

    fixture.update(const _ThemedBar(application, bar: inherited));
    expect(
      bar(fixture).properties['appBarTitleAlignment'],
      const NativeValue.int(2),
    );
    expect(fixture.service.appBarRequests.last.startPadding, 8);
    expect(fixture.service.appBarRequests.last.endPadding, 11);
  });

  test(
    'label precedence and independent paint updates keep native identity',
    () {
      const theme = AppBarThemeData(
        backgroundColor: Color(0xffffffff),
        foregroundColor: Color(0xffabcdef),
        shadowColor: Color(0xff123456),
        titleTextStyle: TextStyle(color: Color(0xff010203), fontSize: 26),
        subtitleTextStyle: TextStyle(fontSize: 18),
      );
      const declaration = AppBar(
        title: Text('Documents', style: TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Text('Recent', style: TextStyle(color: Color(0xff121212))),
        backgroundColor: Color(0xff303132),
        foregroundColor: Color(0xff111111),
      );
      for (final (platform, paintVersion) in [(1, 1), (2, 1), (2, 2)]) {
        final fixture = _Fixture(
          const _ThemedBar(theme, bar: declaration),
          context: _contextFor(platform, paintVersion: paintVersion),
        );
        addTearDown(fixture.dispose);

        final barId = bar(fixture).id;
        final properties = bar(fixture).properties;
        expect(
          properties['appBarPaint'],
          const NativeValue.string('[1,4281348402,4279308561,4279383126]'),
        );
        expect(
          properties['appBarTitle.textColor'],
          const NativeValue.color(0xff111111),
        );
        expect(
          properties['appBarSubtitle.textColor'],
          const NativeValue.color(0xff121212),
        );
        expect(
          properties['appBarTitle.fontSize'],
          const NativeValue.double(26),
        );
        expect(
          properties['appBarTitle.fontWeight'],
          const NativeValue.int(700),
        );
        expect(
          properties['appBarSubtitle.fontSize'],
          const NativeValue.double(18),
        );

        fixture.update(
          const _ThemedBar(
            AppBarThemeData(foregroundColor: Color(0xff000099)),
            bar: AppBar(title: Text('Documents'), subtitle: Text('Recent')),
          ),
        );
        expect(bar(fixture).id, barId);
        expect(
          bar(fixture).properties['appBarPaint'],
          const NativeValue.string('[1,null,4278190233,null]'),
        );
        expect(bar(fixture).properties['appBarTitle.fontSize'], isNull);

        fixture.update(
          const _ThemedBar(
            AppBarThemeData(),
            bar: AppBar(title: Text('Documents'), subtitle: Text('Recent')),
          ),
        );
        expect(bar(fixture).id, barId);
        expect(bar(fixture).properties['appBarPaint'], isNull);
        expect(bar(fixture).properties['appBarTitle.textColor'], isNull);
      }

      final older = _Fixture(const _ThemedBar(theme, bar: declaration));
      addTearDown(older.dispose);
      expect(bar(older).properties['appBarPaint'], isNull);
      expect(bar(older).properties['appBarTitle.fontSize'], isNull);
      expect(
        bar(older).properties['appBarTitle.fontWeight'],
        const NativeValue.int(700),
      );
      expect(
        bar(older).properties['appBarSubtitle.textColor'],
        const NativeValue.color(0xff121212),
      );
    },
  );

  test(
    'inherited typography republishes the measured Android AppBar height',
    () {
      const declaration = AppBar(title: Text('Measured'));
      final fixture = _Fixture(
        const _ThemedBar(AppBarThemeData(), bar: declaration),
        context: _contextFor(2, paintVersion: 1),
      );
      addTearDown(fixture.dispose);

      final id = bar(fixture).id;
      expect(bar(fixture).dartFrame?.height, 61);
      fixture.update(
        const _ThemedBar(
          AppBarThemeData(titleTextStyle: TextStyle(fontSize: 44)),
          bar: declaration,
        ),
      );
      expect(bar(fixture).id, id);
      expect(fixture.service.appBarRequests.last.fontSize, 44);
      expect(bar(fixture).dartFrame?.height, 91);

      fixture.update(const _ThemedBar(AppBarThemeData(), bar: declaration));
      expect(bar(fixture).id, id);
      expect(bar(fixture).dartFrame?.height, 61);
    },
  );

  test('elevation resolves for the retained standard Android toolbar', () {
    const theme = AppBarThemeData(elevation: 12.5);
    const inherited = AppBar(title: Text('Documents'));
    const flat = AppBar(title: Text('Documents'), elevation: 0);
    const key = 'appBarElevation';

    final fixture = _Fixture(
      const _ThemedBar(theme, bar: inherited),
      context: _contextFor(2, paintVersion: 2),
    );
    addTearDown(fixture.dispose);
    final barId = bar(fixture).id;
    expect(bar(fixture).properties[key], const NativeValue.double(12.5));

    fixture.update(const _ThemedBar(theme, bar: flat));
    expect(bar(fixture).id, barId);
    expect(bar(fixture).properties[key], const NativeValue.double(0));

    fixture.update(const _ThemedBar(AppBarThemeData(), bar: inherited));
    expect(bar(fixture).id, barId);
    expect(bar(fixture).properties, isNot(contains(key)));

    fixture.update(const _ThemedBar(theme, bar: inherited));
    expect(bar(fixture).id, barId);
    expect(bar(fixture).properties[key], const NativeValue.double(12.5));

    for (final context in [
      _contextFor(1, paintVersion: 1),
      _contextFor(2, paintVersion: 1),
      _contextFor(2),
    ]) {
      final fallback = _Fixture(
        const _ThemedBar(theme, bar: inherited),
        context: context,
      );
      addTearDown(fallback.dispose);
      expect(bar(fallback).properties, isNot(contains(key)));
    }

    final expanded = _Fixture(
      const _ThemedBar(
        theme,
        bar: AppBar(title: Text('Documents'), titleSize: AppBarTitleSize.large),
      ),
      context: _contextFor(2, paintVersion: 2),
    );
    addTearDown(expanded.dispose);
    expect(bar(expanded).properties, isNot(contains(key)));
  });

  test('scroll-linked elevation is independent on additive paint tier 3', () {
    const theme = AppBarThemeData(
      elevation: 9,
      scrolledUnderElevation: 14,
      backgroundColor: Color(0xff135791),
    );
    const expanded = _Screen(
      direction: TextDirection.ltr,
      width: 240,

      bar: AppBar(titleSize: AppBarTitleSize.large, title: Text('Documents')),
    );
    const flat = _Screen(
      direction: TextDirection.ltr,
      width: 240,

      bar: AppBar(
        titleSize: AppBarTitleSize.large,
        scrolledUnderElevation: 0,

        title: Text('Documents'),
      ),
    );
    const compact = AppBar(title: Text('Documents'));
    const liftKey = 'appBarScrolledUnderElevation';
    const staticKey = 'appBarElevation';

    final fixture = _Fixture(
      const _ThemedBar(theme, bar: expanded),
      context: _contextFor(2, paintVersion: 3),
    );
    addTearDown(fixture.dispose);
    final id = bar(fixture).id;
    expect(bar(fixture).properties[liftKey], const NativeValue.double(14));
    expect(bar(fixture).properties, isNot(contains(staticKey)));
    expect(bar(fixture).properties, contains('appBarPaint'));

    fixture.update(const _ThemedBar(theme, bar: flat));
    expect(bar(fixture).id, id);
    expect(bar(fixture).properties[liftKey], const NativeValue.double(0));

    fixture.update(const _ThemedBar(AppBarThemeData(), bar: expanded));
    expect(bar(fixture).id, id);
    expect(bar(fixture).properties, isNot(contains(liftKey)));

    final standard = _Fixture(
      const _ThemedBar(theme, bar: compact),
      context: _contextFor(2, paintVersion: 3),
    );
    addTearDown(standard.dispose);
    expect(bar(standard).properties[staticKey], const NativeValue.double(9));
    expect(bar(standard).properties, isNot(contains(liftKey)));

    for (final context in [
      _contextFor(2, paintVersion: 2),
      _contextFor(1, paintVersion: 1),
    ]) {
      final fallback = _Fixture(
        const _ThemedBar(theme, bar: expanded),
        context: context,
      );
      addTearDown(fallback.dispose);
      expect(bar(fallback).properties, isNot(contains(liftKey)));
      expect(bar(fallback).properties, contains('appBarPaint'));
    }
  });

  test(
    'status icons use the component and explicit preference on opted-in roots',
    () {
      const key = 'appBarStatusBarDarkIcons';
      const theme = AppBarThemeData(statusBarIconBrightness: Brightness.dark);
      const inherited = AppBar(title: Text('Status'));
      const explicit = AppBar(
        statusBarIconBrightness: Brightness.light,

        title: Text('Status'),
      );
      for (final platform in [1, 2]) {
        final fixture = _Fixture(
          const _ThemedBar(theme, bar: inherited),
          context: _contextFor(platform, statusIconVersion: 1),
        );
        addTearDown(fixture.dispose);
        final id = bar(fixture).id;
        expect(bar(fixture).properties[key], const NativeValue.bool(true));
        fixture.update(const _ThemedBar(theme, bar: explicit));
        expect(bar(fixture).id, id);
        expect(bar(fixture).properties[key], const NativeValue.bool(false));
        fixture.update(const _ThemedBar(AppBarThemeData(), bar: inherited));
        expect(bar(fixture).id, id);
        expect(bar(fixture).properties, isNot(contains(key)));

        for (final legacy in [0, 2]) {
          final fallback = _Fixture(
            const _ThemedBar(theme, bar: inherited),
            context: _contextFor(platform, statusIconVersion: legacy),
          );
          addTearDown(fallback.dispose);
          expect(bar(fallback).properties, isNot(contains(key)));
        }
      }
    },
  );

  test('theme toolbar height updates retained standard Android AppBar', () {
    const inherited = AppBar(title: Text('Measured'));
    final fixture = _Fixture(
      const _ThemedBar(AppBarThemeData(), bar: inherited),
    );
    addTearDown(fixture.dispose);
    final id = bar(fixture).id;
    expect(bar(fixture).dartFrame?.height, 61);

    fixture.update(
      const _ThemedBar(AppBarThemeData(toolbarHeight: 72), bar: inherited),
    );
    expect(bar(fixture).id, id);
    expect(bar(fixture).dartFrame?.height, 72);

    fixture.update(
      const _ThemedBar(
        AppBarThemeData(toolbarHeight: 72),
        bar: AppBar(title: Text('Explicit'), toolbarHeight: 53),
      ),
    );
    expect(bar(fixture).dartFrame?.height, 53);

    fixture.update(const _ThemedBar(AppBarThemeData(), bar: inherited));
    expect(bar(fixture).id, id);
    expect(bar(fixture).dartFrame?.height, 61);
  });

  test(
    'expanded Android placement and iOS compact alignment use native scopes',
    () {
      const declaration = _ThemedBar(
        AppBarThemeData(
          centerTitle: false,
          toolbarHeight: 115,
          android: AndroidAppBarThemeData(
            expandedTitleAlignment: AndroidAppBarTitleAlignment.center,
            startPadding: 7,
          ),
        ),
        bar: AppBar(title: Text('Expanded'), titleSize: AppBarTitleSize.large),
      );
      final android = _Fixture(
        declaration,
        context: _contextFor(2, staticVersion: 6),
      );
      addTearDown(android.dispose);
      expect(bar(android).dartFrame?.height, 61);
      expect(
        bar(android).properties['appBarExpandedTitleAlignment'],
        const NativeValue.int(2),
      );
      expect(android.service.appBarRequests.last.startPadding, 7);

      final ios = _Fixture(declaration, context: _contextFor(1));
      addTearDown(ios.dispose);
      expect(bar(ios).dartFrame, isNull);
      expect(
        bar(ios).properties['appBarTitleAlignment'],
        const NativeValue.int(1),
      );
      expect(bar(ios).properties['appBarExpandedTitleAlignment'], isNull);
      expect(bar(ios).properties['appBarStartPadding'], isNull);
    },
  );

  test('older hosts keep native AppBar defaults from a shared theme', () {
    const declaration = _ThemedBar(
      AppBarThemeData(
        centerTitle: false,
        android: AndroidAppBarThemeData(startPadding: 8, endPadding: 11),
      ),
      bar: AppBar(title: Text('Fallback')),
    );
    final ios = _Fixture(
      declaration,
      context: const ConfiguredButtonMeasurementContext(
        platform: 1,
        mappingVersion: 9,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'Legacy',
      ),
    );
    addTearDown(ios.dispose);
    expect(bar(ios).properties['appBarTitleAlignment'], isNull);

    final android = _Fixture(declaration, context: _contextFor(2));
    addTearDown(android.dispose);
    expect(bar(android).properties['appBarStartPadding'], isNull);
    expect(android.service.appBarRequests.last.endPadding, isNull);
  });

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
