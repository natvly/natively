import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart' hide VoidCallback;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/presentation_root.dart';
import 'package:test/test.dart';

const _context = ConfiguredButtonMeasurementContext(
  platform: 1,
  mappingVersion: 3,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'fixture',
);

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
    ConfiguredButtonMeasurementContext context = _context,
    this.navigationSessionEpoch,
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: transport);
    root =
        NativeControlRoot(
            navigationSessionEpoch: navigationSessionEpoch,
            measurementService: service,
            child: child,
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..updateMeasurementContext(context)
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
  final int? navigationSessionEpoch;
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
        navigationSessionEpoch: navigationSessionEpoch,
        measurementService: service,
        child: child,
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
    owner.rootNode = null;
    root.deactivate();
    root.unmount();
  }
}

class _Action extends StatefulWidget {
  const _Action({super.key, required this.callback, this.selected = false});

  final VoidCallback? callback;
  final bool selected;

  @override
  State<_Action> createState() => _ActionState();
}

class _ActionState extends State<_Action> {
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: widget.callback,
    isSelected: widget.selected,
    tooltip: 'Save document',
    icon: const Icon(Icons.save),
    selectedIcon: const Icon(Icons.check),
  );
}

class _ActionScope extends InheritedWidget {
  const _ActionScope({required this.color, required super.child});

  final Color color;

  @override
  bool updateShouldNotify(_ActionScope oldWidget) => color != oldWidget.color;
}

class _ScopedAction extends StatelessWidget {
  const _ScopedAction({super.key, required this.onBuild});

  final VoidCallback onBuild;

  @override
  Widget build(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<_ActionScope>()!;
    onBuild();
    return IconButton(
      onPressed: () {},
      color: scope.color,
      icon: const Icon(Icons.save),
    );
  }
}

class _ManagedScreen extends StatelessWidget {
  const _ManagedScreen({required this.body, required this.behind});

  final Widget body;
  final bool behind;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(
      size: Size(400, 800),
      padding: EdgeInsets.only(top: 106, bottom: 34),
      viewPadding: EdgeInsets.only(top: 106, bottom: 34),
    ),
    child: Scaffold(
      appBar: const AppBar(title: Text('Managed')),
      extendBodyBehindAppBar: behind,
      body: body,
    ),
  );
}

class _BodyMedia extends StatelessWidget {
  const _BodyMedia({required this.capture});

  final void Function(MediaQueryData) capture;

  @override
  Widget build(BuildContext context) {
    capture(MediaQuery.of(context));
    return const SafeArea(child: Text('Body geometry'));
  }
}

void main() {
  test(
    'iOS title defaults preserve UIKit typography and explicit font clears',
    () {
      final fixture = _Fixture(const AppBar(title: Text('Native title')));
      addTearDown(fixture.dispose);
      NativeNode bar() => fixture.engine.committedSnapshot.nodes.values
          .singleWhere((node) => node.viewType.value == 'AppBar');
      final id = bar().id;
      expect(bar().properties.containsKey('appBarTitle.fontSize'), isFalse);
      fixture.update(
        const AppBar(
          title: Text('Native title', style: TextStyle(color: Colors.red)),
        ),
      );
      expect(
        bar().properties['appBarTitle.textColor'],
        const NativeColorValue(0xffff0000),
      );
      expect(bar().properties.containsKey('appBarTitle.fontSize'), isFalse);
      fixture.update(
        const AppBar(
          title: Text(
            'Native title',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
          ),
        ),
      );
      expect(
        bar().properties['appBarTitle.fontSize'],
        const NativeDoubleValue(22),
      );
      expect(
        bar().properties['appBarTitle.fontWeight'],
        const NativeIntValue(700),
      );
      final cleared = fixture.update(const AppBar(title: Text('Native title')));
      expect(bar().id, id);
      expect(bar().properties.containsKey('appBarTitle.fontSize'), isFalse);
      expect(cleared.mutations.whereType<CreateNodeMutation>(), isEmpty);
    },
  );

  test('iOS managed chrome leaves non-scroll media for explicit SafeArea', () {
    MediaQueryData? bodyMedia;
    final body = _BodyMedia(capture: (media) => bodyMedia = media);
    final fixture = _Fixture(
      _ManagedScreen(body: body, behind: false),
      constraints: const BoxConstraints.tightFor(width: 400, height: 800),
    );
    addTearDown(fixture.dispose);
    final initial = fixture.engine.committedSnapshot;
    final bar = initial.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );
    final content = initial.nodes.values.singleWhere(
      (node) =>
          node.properties['text'] == const NativeValue.string('Body geometry'),
    );
    expect(bar.hasNativeOwnedGeometry, isTrue);
    expect(content.frame.top, 106);
    expect(bodyMedia!.padding.top, 106);
    expect(bodyMedia!.viewPadding.top, 106);
    expect(bodyMedia!.padding.bottom, 34);

    fixture.update(_ManagedScreen(body: body, behind: true));
    expect(
      fixture.engine.committedSnapshot[bar.id]!.hasNativeOwnedGeometry,
      isTrue,
    );
    expect(fixture.engine.committedSnapshot[content.id]!.frame.top, 106);
    expect(bodyMedia!.padding.top, 106);
    expect(bodyMedia!.viewPadding.top, 106);
  });

  test(
    'primary selection is first eligible non-nested scroll and updates retained views',
    () {
      final fixture = _Fixture(
        const _PrimaryCandidates(),
        constraints: const BoxConstraints.tightFor(width: 400, height: 800),
      );
      addTearDown(fixture.dispose);
      List<NativeNode> scrolls() => fixture
          .engine
          .committedSnapshot
          .nodes
          .values
          .where((node) => node.viewType.value == 'UIScrollView')
          .toList();
      final before = scrolls();
      expect(before.length, 3);
      expect(before.map((node) => node.properties['contentScrollView']), [
        const NativeValue.bool(true),
        null,
        null,
      ]);
      expect(before.first.frame.top, 0);
      expect(before.first.frame.height, 300);
      fixture.update(const _PrimaryCandidates(firstPrimary: false));
      final after = scrolls();
      expect(after.map((node) => node.id), before.map((node) => node.id));
      expect(after.map((node) => node.properties['contentScrollView']), [
        null,
        null,
        const NativeValue.bool(true),
      ]);
    },
  );

  test('primary true with controller fails before native materialisation', () {
    final controller = ScrollController();
    expect(
      () => ListView(primary: true, controller: controller),
      throwsArgumentError,
    );
    expect(
      () => GridView.count(
        crossAxisCount: 2,
        primary: true,
        controller: controller,
      ),
      throwsArgumentError,
    );
    expect(
      () => _Fixture(
        SingleChildScrollView(primary: true, controller: controller),
      ),
      throwsArgumentError,
    );
    controller.dispose();
  });

  test('each presentation retains its own primary selection', () {
    final fixture = _Fixture(
      Stack(
        alignment: Alignment.topLeft,
        children: [
          for (final route in ['a', 'b'])
            NavigationPresentationRoot(
              key: ValueKey(route),
              environment: const MediaQueryData(size: Size(400, 800)),
              textDirection: TextDirection.ltr,
              content: const _ManagedScreen(
                behind: false,
                body: SingleChildScrollView(child: SizedBox(height: 1200)),
              ),
            ),
        ],
      ),
      constraints: const BoxConstraints.tightFor(width: 400, height: 800),
    );
    addTearDown(fixture.dispose);
    final selected = fixture.engine.committedSnapshot.nodes.values.where(
      (node) =>
          node.properties['contentScrollView'] == const NativeValue.bool(true),
    );
    expect(selected.length, 2);
    for (final node in selected) {
      expect(node.frame.top, 0);
      expect(node.frame.height, 800);
    }
  });

  test('iOS rejects toolbarHeight while Android retains its local Toolbar', () {
    expect(
      () => _Fixture(const AppBar(toolbarHeight: 72)),
      throwsUnsupportedError,
    );
    final fixture = _Fixture(
      const AppBar(toolbarHeight: 72),
      context: const ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'fixture',
      ),
    );
    addTearDown(fixture.dispose);
    final bar = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );
    expect(bar.hasNativeOwnedGeometry, isFalse);
    expect(bar.frame.height, 72);
  });

  test('hosted item removal stays in the ordinary ordered batch', () {
    final save = _Action(key: const ValueKey('save'), callback: () {});
    final back = _Action(key: const ValueKey('back'), callback: () {});
    final fixture = _Fixture(
      AppBar(actions: [save, back]),
      navigationSessionEpoch: 33,
    );
    addTearDown(fixture.dispose);
    final before = fixture.engine.committedSnapshot;
    fixture.root.acknowledgePendingMutations(snapshot: before);
    final bar = before.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );
    final removedId = bar.children.last;
    final batch = fixture.update(AppBar(actions: [save]));
    final after = fixture.engine.committedSnapshot;

    expect(fixture.root.resolvePublicationBoundaries(before, after), isNull);
    expect(after[bar.id]!.children, [bar.children.first]);
    expect(
      after[bar.children.first]!.properties,
      before[bar.children.first]!.properties,
    );
    expect(after[bar.children.first]!.hasNativeOwnedGeometry, isTrue);
    expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
    expect(
      batch.mutations.whereType<DeleteNodeMutation>().map((entry) => entry.id),
      [removedId],
    );
  });

  test('rebuilt AppBar title publishes ambient direction changes', () {
    final fixture = _Fixture(
      // Deliberately fresh configurations exercise the compatible-update path.
      // ignore: prefer_const_constructors
      Directionality(
        textDirection: TextDirection.ltr,
        // ignore: prefer_const_constructors
        child: AppBar(
          // ignore: prefer_const_constructors
          title: Text('Native actions'),
        ),
      ),
    );
    addTearDown(fixture.dispose);
    final original = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );

    final batch = fixture.update(
      // ignore: prefer_const_constructors
      Directionality(
        textDirection: TextDirection.rtl,
        // ignore: prefer_const_constructors
        child: AppBar(
          // ignore: prefer_const_constructors
          title: Text('Native actions'),
        ),
      ),
    );
    final current = fixture.engine.committedSnapshot.nodes[original.id]!;
    expect(
      current.properties['appBarTitle.textDirection'],
      const NativeValue.int(0),
    );
    expect(batch.mutations, isNotEmpty);
  });

  test('retained AppBar title tracks ambient direction changes', () {
    const bar = AppBar(
      title: Text('Native actions'),
      actions: [IconButton(onPressed: null, icon: Icon(Icons.save))],
    );
    final fixture = _Fixture(
      const Directionality(textDirection: TextDirection.ltr, child: bar),
    );
    addTearDown(fixture.dispose);
    final original = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );
    expect(
      original.properties['appBarTitle.textDirection'],
      const NativeValue.int(1),
    );

    fixture.update(
      const Directionality(textDirection: TextDirection.rtl, child: bar),
    );
    final current = fixture.engine.committedSnapshot.nodes[original.id]!;
    expect(
      current.properties['appBarTitle.textDirection'],
      const NativeValue.int(0),
    );
  });

  test(
    'keyed hosted actions keep inherited subscriptions after reordering',
    () {
      var builds = 0;
      final first = _ScopedAction(
        key: const ValueKey('first'),
        onBuild: () => builds++,
      );
      final second = _ScopedAction(
        key: const ValueKey('second'),
        onBuild: () => builds++,
      );
      final fixture = _Fixture(
        _ActionScope(
          color: Colors.red,
          child: AppBar(actions: [first, second]),
        ),
      );
      addTearDown(fixture.dispose);
      final ids = fixture.engine.committedSnapshot.nodes.values
          .where((node) => node.viewType.value == 'AppBarIconButton')
          .map((node) => node.id)
          .toSet();
      fixture.update(
        _ActionScope(
          color: Colors.red,
          child: AppBar(actions: [second, first]),
        ),
      );
      final beforeChange = builds;
      fixture.update(
        _ActionScope(
          color: Colors.blue,
          child: AppBar(actions: [second, first]),
        ),
      );
      expect(builds, beforeChange + 2);
      for (final id in ids) {
        expect(
          fixture.engine.committedSnapshot.nodes[id]!.properties['textColor'],
          NativeValue.color(Colors.blue.value),
        );
      }
      expect(
        fixture.engine.committedSnapshot.nodes.values
            .where((node) => node.viewType.value == 'AppBarIconButton')
            .map((node) => node.id),
        unorderedEquals(ids),
      );
    },
  );

  test('explicit icon state overlays preserve native-platform precedence', () {
    final states = WidgetStatesController({WidgetState.pressed});
    addTearDown(states.dispose);
    final fixture = _Fixture(
      IconButton(
        onPressed: () {},
        statesController: states,
        style: IconButton.styleFrom(
          foregroundColor: Colors.red,
          highlightColor: Colors.blue,
        ),
        icon: const Icon(Icons.save),
      ),
    );
    addTearDown(fixture.dispose);
    expect(
      fixture.button.properties['buttonOverlay'],
      NativeValue.color(Colors.blue.value),
    );
    states.update(WidgetState.pressed, false);
    fixture.engine.flush();
    expect(fixture.button.properties, isNot(contains('buttonOverlay')));
  });

  test('four standalone profiles use native fitting and retain their node', () {
    final controls = [
      IconButton(onPressed: () {}, icon: const Icon(Icons.save)),
      IconButton.filled(onPressed: () {}, icon: const Icon(Icons.save)),
      IconButton.filledTonal(onPressed: () {}, icon: const Icon(Icons.save)),
      IconButton.outlined(onPressed: () {}, icon: const Icon(Icons.save)),
    ];
    final fixture = _Fixture(controls.first);
    addTearDown(fixture.dispose);
    final id = fixture.button.id;
    for (var i = 0; i < controls.length; i++) {
      fixture.update(controls[i]);
      expect(fixture.button.id, id);
      expect(fixture.service.requests.last.family, 2);
      expect(fixture.service.requests.last.style, i + 1);
      expect(fixture.service.requests.last.title, '');
    }
  });

  test('explicit style takes precedence over legacy icon properties', () {
    final fixture = _Fixture(
      IconButton(
        onPressed: () {},
        iconSize: 16,
        style: IconButton.styleFrom(iconSize: 30),
        icon: const Icon(Icons.save),
      ),
    );
    addTearDown(fixture.dispose);
    expect(fixture.service.requests.single.iconSize, 30);
  });

  test(
    'keyed actions retain State, node IDs and callbacks through reorder',
    () {
      var save = 0;
      var check = 0;
      final first = _Action(
        key: const ValueKey('save'),
        callback: () => save++,
      );
      final second = _Action(
        key: const ValueKey('check'),
        callback: () => check++,
      );
      final fixture = _Fixture(
        AppBar(title: const Text('Documents'), actions: [first, second]),
      );
      addTearDown(fixture.dispose);
      final states = fixture.elements
          .whereType<StatefulElement>()
          .map((e) => e.state)
          .toList();
      final initial = fixture.engine.committedSnapshot;
      final bar = initial.nodes.values.singleWhere(
        (n) => n.viewType.value == 'AppBar',
      );
      final ids = bar.children.toList();
      expect(ids, hasLength(2));
      expect(initial.nodes[ids.first]!.dartFrame, isNull);
      expect(fixture.service.requests, isEmpty);
      final batch = fixture.update(
        AppBar(title: const Text('Documents'), actions: [second, first]),
      );
      expect(
        fixture.engine.committedSnapshot.nodes[bar.id]!.children,
        ids.reversed.toList(),
      );
      expect(
        fixture.elements.whereType<StatefulElement>().map((e) => e.state),
        unorderedEquals(states),
      );
      expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
      expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      expect(batch.mutations.whereType<SetFrameMutation>(), isEmpty);
      for (final id in ids) {
        fixture.root.dispatchEvent(
          NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
        );
      }
      expect(save, 1);
      expect(check, 1);
    },
  );

  test('callback-only and unchanged rebuilds emit no native configuration', () {
    var old = 0;
    var current = 0;
    final fixture = _Fixture(
      AppBar(
        actions: [_Action(key: const ValueKey('save'), callback: () => old++)],
      ),
    );
    addTearDown(fixture.dispose);
    final item = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (n) => n.viewType.value == 'AppBarIconButton',
    );
    final batch = fixture.update(
      AppBar(
        actions: [
          _Action(key: const ValueKey('save'), callback: () => current++),
        ],
      ),
    );
    expect(batch.mutations, isEmpty);
    fixture.root.dispatchEvent(
      NativeEventDescriptor(nodeId: item.id, eventType: 'onPressed'),
    );
    expect(old, 0);
    expect(current, 1);
    expect(fixture.engine.flush().mutations, isEmpty);
  });

  test(
    'selected disabled and title updates remain property-only; removal cleans events',
    () {
      final fixture = _Fixture(
        AppBar(
          title: const Text('Before'),
          actions: [_Action(key: const ValueKey('save'), callback: () {})],
        ),
      );
      addTearDown(fixture.dispose);
      final item = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (n) => n.viewType.value == 'AppBarIconButton',
      );
      final changed = fixture.update(
        const AppBar(
          title: Text('After'),
          actions: [
            _Action(key: ValueKey('save'), callback: null, selected: true),
          ],
        ),
      );
      expect(changed.mutations.whereType<CreateNodeMutation>(), isEmpty);
      expect(changed.mutations.whereType<SetFrameMutation>(), isEmpty);
      final retained = fixture.engine.committedSnapshot.nodes[item.id]!;
      expect(retained.properties['enabled'], const NativeValue.bool(false));
      expect(
        retained.properties['buttonSelected'],
        const NativeValue.bool(true),
      );
      expect(
        retained.properties['semanticsLabel'],
        const NativeValue.string('Save document'),
      );
      final removed = fixture.update(const AppBar(title: Text('After')));
      expect(
        removed.mutations.whereType<DeleteNodeMutation>().single.id,
        item.id,
      );
      expect(
        fixture.engine.committedSnapshot.nodes.containsKey(item.id),
        false,
      );
    },
  );

  test(
    'title and action keys are independent; unsupported hosted styles fail before commit',
    () {
      final fixture = _Fixture(
        AppBar(
          title: const Text('Title', key: ValueKey('same')),
          actions: [
            IconButton(
              key: const ValueKey('same'),
              onPressed: () {},
              icon: const Icon(Icons.save),
            ),
          ],
        ),
      );
      addTearDown(fixture.dispose);
      final committed = fixture.engine.committedSnapshot;
      expect(
        () => fixture.update(
          AppBar(
            actions: [
              IconButton.filled(onPressed: () {}, icon: const Icon(Icons.save)),
            ],
          ),
        ),
        throwsUnsupportedError,
      );
      expect(fixture.engine.committedSnapshot, same(committed));
    },
  );
}

class _PrimaryCandidates extends StatelessWidget {
  const _PrimaryCandidates({this.firstPrimary});

  final bool? firstPrimary;

  @override
  Widget build(BuildContext context) => _ManagedScreen(
    behind: false,
    body: Column(
      children: [
        SizedBox(
          height: 300,
          child: SingleChildScrollView(
            key: const ValueKey('first'),
            primary: firstPrimary,
            child: const SizedBox(
              height: 600,
              child: SingleChildScrollView(
                primary: true,
                child: SizedBox(height: 1000),
              ),
            ),
          ),
        ),
        const SizedBox(
          height: 300,
          child: SingleChildScrollView(
            key: ValueKey('second'),
            child: SizedBox(height: 1000),
          ),
        ),
      ],
    ),
  );
}
