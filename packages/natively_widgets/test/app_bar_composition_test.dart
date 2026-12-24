import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:test/test.dart';

import 'support/app_bar_composition_fixture.dart';

class _Measurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      measure(request.text);

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      MeasurementResult(size: Size(request.content.length * 8, 20));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) =>
      requests.map((_) => const MeasurementResult(size: Size(48, 48))).toList();

  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) {
    request.validate();
    return MeasurementResult(size: Size(request.width, 64));
  }
}

class _Consumer implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}

class _Fixture {
  _Fixture({
    int platform = 2,
    bool insetHost = true,
    MediaQueryData media = const MediaQueryData(size: Size(400, 800)),
    Widget child = const AppBarCompositionFixture(),
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: _Consumer());
    root =
        NativeControlRoot(
            supportsIOSContentInsetAdjustmentBehavior: insetHost,
            measurementService: _Measurement(),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: MediaQuery(data: media, child: child),
            ),
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..updateMeasurementContext(
            ConfiguredButtonMeasurementContext(
              platform: platform,
              mappingVersion: platform == 1 ? 9 : 3,
              osMajorVersion: platform == 1 ? 26 : 36,
              osMinorVersion: 0,
              osPatchVersion: 0,
              metricContextSerial: 7,
              density: 2,
              locale: 'en',
              resourceIdentity: 'composition-test',
              appBarButtonHostingVersion: 1,
              appBarSubtreeVersion: 1,
              staticAppBarMeasurementVersion: 4,
              nativeButtonTypographyVersion: 1,
              nativeButtonIconMetricsVersion: 1,
              appBarSearchVersion: 1,
              appBarSearchEntryVersion: 1,
              appBarSearchResultsLifecycleVersion: 1,
              searchResultsReleasePublication: 1,
            ),
          )
          ..mount(null, null);
    engine.rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      materialiseIncrementalCallback: (_, previous) =>
          NativeMaterializationResult(
            snapshot: root.materialiseIncremental(previous),
            changeSet: root.changeSet,
          ),
    );
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(BoxConstraints.tight(const Size(400, 800)));
    engine.flush();
  }

  final owner = LayoutOwner();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  Iterable<NativeNode> get nodes => engine.committedSnapshot.nodes.values;
  Iterable<NativeNode> get hosts =>
      nodes.where((n) => n.eventTypes.contains('hostedBounds'));
  NativeNode get action => nodes.singleWhere(
    (n) =>
        n.properties['semanticsLabel'] is NativeStringValue &&
        (n.properties['semanticsLabel'] as NativeStringValue).value.startsWith(
          'Open inbox',
        ),
  );
  NativeNode get actionRoot =>
      engine.committedSnapshot[NativeNodeId(
        (action.properties['hostedSubtreeRoot'] as NativeIntValue).value,
      )]!;

  void bounds(
    NativeNodeId id,
    double width,
    double height, {
    bool visible = true,
  }) {
    final bytes = ByteData(48)
      ..setUint32(0, 1, Endian.little)
      ..setUint32(4, visible ? 1 : 0, Endian.little)
      ..setUint64(8, 7, Endian.little)
      ..setFloat64(16, 400, Endian.little)
      ..setFloat64(24, 48, Endian.little)
      ..setFloat64(32, width, Endian.little)
      ..setFloat64(40, height, Endian.little);
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: id, eventType: 'hostedBounds'),
      bytes.buffer.asUint8List(),
    );
    engine.flush();
  }

  void allocate() {
    for (final id in hosts.map((n) => n.id).toList()) {
      bounds(id, 0, 0, visible: false);
      final host = engine.committedSnapshot[id]!;
      bounds(
        id,
        (host.properties['hostedPreferredWidth'] as NativeDoubleValue).value,
        (host.properties['hostedPreferredHeight'] as NativeDoubleValue).value,
      );
    }
  }

  void press(String name) {
    final node = nodes.singleWhere(
      (n) => n.properties['title'] == NativeValue.string(name),
    );
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: node.id, eventType: 'onPressed'),
    );
    engine.flush();
  }

  Object state(String type) {
    final matches = <Object>[];
    void visit(Element element) {
      if (element is StatefulElement &&
          element.widget.runtimeType.toString() == type) {
        matches.add(element.state);
      }
      element.visitChildren(visit);
    }

    visit(root);
    return matches.single;
  }

  void activate(NativeNodeId id) {
    root.dispatchEvent(
      NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
    );
    engine.flush();
  }

  bool text(String value) =>
      nodes.any((n) => n.properties['text'] == NativeValue.string(value));

  void contained(NativeNode host) {
    void visit(NativeNode parent) {
      for (final id in parent.children) {
        final child = engine.committedSnapshot[id]!;
        expect(child.frame.left, greaterThanOrEqualTo(-0.0001));
        expect(child.frame.top, greaterThanOrEqualTo(-0.0001));
        expect(
          child.frame.right,
          lessThanOrEqualTo(parent.frame.width + 0.0001),
        );
        expect(
          child.frame.bottom,
          lessThanOrEqualTo(parent.frame.height + 0.0001),
        );
        visit(child);
      }
    }

    visit(host);
  }
}

class _InsetProbe extends StatelessWidget {
  const _InsetProbe(this.report);

  final void Function(double) report;

  @override
  Widget build(BuildContext context) {
    report(MediaQuery.paddingOf(context).top);

    return const SizedBox(height: 1200);
  }
}

void main() {
  test('UIKit adjustment is independent of AppBar nomination', () {
    for (final primary in [true, false]) {
      for (final mode in IOSContentInsetAdjustmentBehavior.values) {
        double? inheritedTop;
        final fixture = _Fixture(
          platform: 1,
          media: const MediaQueryData(
            size: Size(400, 800),
            padding: EdgeInsets.only(top: 116),
            viewPadding: EdgeInsets.only(top: 116),
          ),

          child: NavigationActivity(
            active: true,

            child: Scaffold(
              extendBodyBehindAppBar: true,

              appBar: const AppBar(title: Text('Suppliers')),

              body: ListView(
                primary: primary,
                padding: EdgeInsets.zero,
                contentInsetAdjustmentBehavior: mode,

                children: [_InsetProbe((value) => inheritedTop = value)],
              ),
            ),
          ),
        );
        final scroll = fixture.nodes.singleWhere(
          (node) => node.viewType.value == 'UIScrollView',
        );
        if (primary && mode == IOSContentInsetAdjustmentBehavior.never) {
          expect(inheritedTop, 116);
        }
        expect(scroll.frame.top, 0);
        expect(scroll.properties.containsKey('contentScrollView'), primary);
        expect(
          scroll.properties['contentInsetAdjustmentBehavior'],
          NativeValue.int(mode.index),
        );
      }
    }
  });

  test('Android and earlier UIKit hosts omit the inset override', () {
    for (final platform in [1, 2]) {
      final fixture = _Fixture(
        platform: platform,
        insetHost: platform == 2,

        child: const SingleChildScrollView(
          contentInsetAdjustmentBehavior: .never,

          child: SizedBox(height: 1200),
        ),
      );
      expect(
        fixture.nodes.any(
          (node) =>
              node.properties.containsKey('contentInsetAdjustmentBehavior'),
        ),
        isFalse,
      );
    }
  });

  test('end-visible messages extend behind the AppBar above a composer', () {
    final fixture = _Fixture(
      platform: 1,
      media: const MediaQueryData(
        size: Size(400, 800),
        padding: EdgeInsets.only(top: 116),
        viewPadding: EdgeInsets.only(top: 116),
      ),

      child: NavigationActivity(
        active: true,

        child: Scaffold(
          extendBodyBehindAppBar: true,

          appBar: const AppBar(title: Text('Conversation')),

          body: Column(
            children: [
              Expanded(
                child: Scrollbar(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(20),
                    keepsEndVisible: true,
                    itemCount: 500,
                    itemBuilder: (_, index) => const SizedBox(height: 60),
                    separatorBuilder: (_, index) => const SizedBox(height: 20),
                  ),
                ),
              ),

              const SizedBox(height: 48),
            ],
          ),
        ),
      ),
    );
    final scroll = fixture.nodes.singleWhere(
      (node) => node.viewType.value == 'UIScrollView',
    );
    expect(scroll.frame.top, 0);
    expect(scroll.frame.height, 752);
    final content =
        (scroll.properties["contentHeight"] as NativeDoubleValue).value;
    final requested = fixture.root
        .takePendingMutations()
        .whereType<ScrollToMutation>()
        .single
        .offset;
    // UIKit subtracts the adjusted top inset when mapping logical to physical.
    final physical = requested.clamp(0.0, content - 752 + 116) - 116;
    expect(physical + 752, content);
    expect(
      scroll.properties['contentScrollView'],
      const NativeValue.bool(true),
    );
  });

  test('extended Chats list keeps the full managed AppBar viewport', () {
    final fixture = _Fixture(
      platform: 1,
      media: const MediaQueryData(
        size: Size(400, 800),
        padding: EdgeInsets.only(top: 156),
        viewPadding: EdgeInsets.only(top: 156),
      ),

      child: NavigationActivity(
        active: true,
        belowBarPrimaryScroll: true,

        child: Scaffold(
          body: IndexedStack(
            index: 0,

            children: [
              Scaffold(
                extendBodyBehindAppBar: true,

                appBar: const AppBar(
                  titleSize: AppBarTitleSize.large,

                  title: Text('Chats'),
                ),

                body: Scrollbar(
                  child: ListView.builder(
                    padding: const EdgeInsets.only(bottom: 20),
                    itemCount: 30,
                    itemBuilder: (_, index) => const SizedBox(height: 80),
                  ),
                ),
              ),

              const SizedBox(),
            ],
          ),
        ),
      ),
    );
    final scroll = fixture.nodes.singleWhere(
      (node) =>
          node.properties['contentScrollView'] == const NativeValue.bool(true),
    );
    expect(scroll.frame.top, 0);
    expect(scroll.frame.height, 800);
  });

  test('managed iOS primary viewport extends under native chrome', () {
    final f = _Fixture(
      platform: 1,
      media: const MediaQueryData(
        size: Size(400, 800),
        padding: EdgeInsets.only(top: 116, bottom: 86),
        viewPadding: EdgeInsets.only(top: 116, bottom: 86),
      ),
    )..allocate();
    final scroll = f.nodes.singleWhere(
      (n) => n.properties['contentScrollView'] == const NativeValue.bool(true),
    );
    // UIKit owns the selected scroll's insets. Outer SafeArea padding would
    // instead move/shrink the viewport and defeat its native title transition.
    expect(scroll.frame.top, 0);
    expect(scroll.frame.height, 800);
  });

  test(
    'below-bar metrics move the primary viewport and preserve explicit underlap',
    () {
      for (final (reported, extended, expectedTop) in [
        (false, false, 0.0),
        (true, false, 116.0),
        (true, true, 0.0),
      ]) {
        final fixture = _Fixture(
          platform: 1,
          media: const MediaQueryData(
            size: Size(400, 800),
            padding: EdgeInsets.only(top: 116),
            viewPadding: EdgeInsets.only(top: 116),
          ),

          child: NavigationActivity(
            active: true,
            belowBarPrimaryScroll: reported,

            child: Scaffold(
              extendBodyBehindAppBar: extended,

              appBar: const AppBar(
                title: Text('Notifications'),
                titleSize: AppBarTitleSize.large,
              ),

              body: const SingleChildScrollView(child: SizedBox(height: 1200)),
            ),
          ),
        );
        final scroll = fixture.nodes.singleWhere(
          (node) => node.viewType.value == 'UIScrollView',
        );
        expect(scroll.frame.top, expectedTop);
        expect(scroll.frame.height, 800 - expectedTop);
        expect(
          scroll.properties['contentScrollView'],
          const NativeValue.bool(true),
        );
      }
    },
  );

  test(
    'composed title replacement restores the ordinary native title on iOS',
    () {
      final f = _Fixture(platform: 1)..allocate();
      f.press('Next title');
      f.allocate();
      f.press('Next title');
      f.allocate();
      final bar = f.nodes.singleWhere((n) => n.viewType.value == 'AppBar');
      expect(bar.properties.containsKey('appBarTitleRoot'), isFalse);
      expect(
        bar.properties['appBarTitle.text'],
        const NativeValue.string('Workspace'),
      );
      f.press('Toggle large ordinary bar');
      expect(
        f.nodes
            .singleWhere((n) => n.id == bar.id)
            .properties['appBarTitleSize'],
        const NativeValue.int(2),
      );
    },
  );

  test(
    'composed action count 9/10/100/removal/return retains State, image, root and action',
    () {
      final f = _Fixture();
      expect(f.hosts, hasLength(3));
      expect(f.hosts.every((n) => n.children.isEmpty), isTrue);
      f.allocate();
      final actionId = f.action.id;
      final rootId = f.actionRoot.id;
      final state = f.state('_UnreadContent');
      final imageId = f.nodes
          .singleWhere(
            (n) => n.properties.values.any(
              (v) =>
                  v is NativeStringValue &&
                  v.value.contains('composition_inbox.png'),
            ),
          )
          .id;
      final widths = <double>[];
      for (final count in [9, 10, 100, null, 9]) {
        f.allocate();
        expect(f.action.id, actionId);
        expect(f.actionRoot.id, rootId);
        expect(f.state('_UnreadContent'), same(state));
        expect(f.engine.committedSnapshot[imageId], isNotNull);
        expect(
          f.action.properties['semanticsLabel'],
          NativeValue.string(
            'Open inbox${count == null ? "" : ", $count unread"}',
          ),
        );
        widths.add(
          (f.actionRoot.properties['hostedPreferredWidth'] as NativeDoubleValue)
              .value,
        );
        f.contained(f.actionRoot);
        for (var pass = 0; pass < 3; pass++) {
          expect(
            f.engine.flush().isEmpty,
            isTrue,
            reason: 'settled layout must stay idle',
          );
        }
        if (count != 9 || widths.length == 1) {
          f.press('Next count');
        }
      }
      // Fixed fake native glyph metrics: 24 icon + 4 gap + 10 padding + 8 per digit.
      expect(widths, [46, 54, 62, 24, 46]);
    },
  );

  test(
    'status removal/return, current callback, disabled/selected, styling and hidden retention',
    () {
      final f = _Fixture()..allocate();
      f.press('Next leading');
      f.allocate();
      final avatar = f.state('_StatusAvatar');
      final roots = f.hosts.map((n) => n.id).toList();
      f.press('Toggle status');
      f.allocate();
      expect(f.state('_StatusAvatar'), same(avatar));
      f.press('Toggle status');
      f.allocate();
      expect(f.state('_StatusAvatar'), same(avatar));
      for (final h in f.hosts) {
        f.contained(h);
      }
      final id = f.action.id;
      f.activate(id);
      expect(f.text('Composition activations 1 · generation 0'), isTrue);
      f.press('Replace callback');
      f.activate(id);
      expect(f.text('Composition activations 11 · generation 1'), isTrue);
      f.press('Toggle enabled');
      f.activate(id);
      expect(f.text('Composition activations 11 · generation 1'), isTrue);
      f.press('Toggle enabled');
      f.press('Toggle selected');
      f.press('Toggle styling');
      expect(f.action.properties['buttonBackground'], isNotNull);
      f.press('Toggle styling');
      expect(f.action.properties.containsKey('buttonBackground'), isFalse);
      for (final h in f.hosts.toList()) {
        f.bounds(h.id, 0, 0, visible: false);
      }
      f.press('Next count');
      expect(f.hosts.map((n) => n.id), roots);
      expect(f.state('_StatusAvatar'), same(avatar));
      f.allocate();
      f.press('Next leading');
      f.allocate();
      f.press('Toggle larger text');
      f.allocate();
      f.press('Toggle larger text');
      f.allocate();
      f.press('Toggle RTL');
      f.allocate();
      f.press('Toggle RTL');
      f.allocate();
      f.press('Next title');
      f.allocate();
      f.press('Next count');
      f.allocate();
      f.press('Next count');
      f.allocate();
      f.press('Toggle status');
      f.allocate();
      final retainedRoot = f.actionRoot.id;
      for (final control in [
        'Next title',
        'Next title',
        'Toggle overflow',
        'Toggle overflow',
      ]) {
        f.press(control);
        f.allocate();
        if (control == 'Next title' &&
            !f.nodes.any((n) => n.properties.containsKey('appBarTitleRoot'))) {
          expect(
            f.nodes
                .singleWhere((n) => n.viewType.value == 'AppBar')
                .properties['appBarTitle.text'],
            const NativeValue.string('Workspace'),
          );
        }
        expect(f.action.id, id, reason: control);
        expect(f.actionRoot.id, retainedRoot);
      }
      for (final h in f.hosts) {
        f.contained(h);
      }
    },
  );
}
