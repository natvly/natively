import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart' show Color;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

void main() {
  test(
    'symbol centers an adaptive icon and opts into glass foreground blur',
    () {
      const symbol = GlassContainer.symbol(
        key: ValueKey('scribble'),
        dimension: 80,
        icon: Icon.adaptive(
          sfSymbol: SFSymbols.scribbleVariable,
          material: Icons.draw_outlined,
          size: 36,
        ),
      );
      final fixture = _Fixture(
        symbol,
        morphVersion: 1,
        transition: GlassTransition.morph,
        measurementService: const _SymbolMeasurement(),
      );

      final surface = fixture.nodeOfType('GlassContainer');
      final icon = fixture.nodeOfType('UILabel');
      expect(surface.frame.size, const Size(80, 80));
      expect(icon.frame, const Rect.fromLTWH(20, 25, 40, 30));
      expect(icon.properties['systemSymbol'], isA<NativeStringValue>());
      expect(
        surface.properties['glassAppearance'],
        const NativeStringValue('[0,false,null,[1,null]]'),
      );
      expect(
        surface.properties['glassForegroundBlur'],
        const NativeBoolValue(true),
      );

      final ordinary = _Fixture(
        GlassContainer(child: symbol.child),
        morphVersion: 1,
        transition: GlassTransition.morph,
        measurementService: const _SymbolMeasurement(),
      ).nodeOfType('GlassContainer');
      expect(ordinary.frame.size, const Size(40, 30));
      expect(ordinary.properties, isEmpty);
    },
  );

  test('symbol centers the icon in the available space without glass', () {
    final fixture = _Fixture(
      const GlassContainer.symbol(
        dimension: 140,
        padding: EdgeInsets.only(left: 12),
        icon: Icon(Icons.draw_outlined, size: 36),
      ),
      platform: 2,
    );

    expect(fixture.nodesOfType('GlassContainer'), isEmpty);
    expect(
      fixture.nodeOfType('UILabel').frame,
      const Rect.fromLTWH(58, 42, 36, 36),
    );
  });

  test('glass morph negotiation keeps older hosts on the ordinary wire', () {
    const foreground = GlassContainer(
      foregroundTransition: GlassForegroundTransition.blurAndFocus,

      child: SizedBox.square(dimension: 60),
    );

    for (final (version, reduceMotion, enabled) in [
      (0, false, false),
      (1, false, true),
      (1, true, false),
    ]) {
      final fixture = _Fixture(
        foreground,
        morphVersion: version,
        transition: GlassTransition.morph,
        reduceMotion: reduceMotion,
      );
      final group = fixture.nodeOfType('GlassGroup');
      final surface = fixture.nodeOfType('GlassContainer');
      expect(
        group.properties['glassMorph'],
        enabled ? const NativeBoolValue(true) : null,
      );
      expect(
        surface.properties['glassForegroundBlur'],
        version == 1 ? const NativeBoolValue(true) : null,
      );
      expect(group.frame.size, const Size(60, 60));
      expect(surface.frame.size, const Size(60, 60));
    }
  });

  test('glass adds native composition without changing child geometry', () {
    var activations = 0;
    final child = _Pair(() => activations++);
    final fixture = _Fixture(child);

    final group = fixture.nodeOfType('GlassGroup');
    final surfaces = fixture.nodesOfType('GlassContainer').toList();
    final buttons = fixture.nodesOfType('UIButton').toList();
    expect(group.properties, isEmpty);
    expect(group.eventTypes, isEmpty);
    expect(group.frame.size, const Size(160, 46));
    expect(group.children, surfaces.map((view) => view.id));
    expect(surfaces.map((view) => view.frame.left), [0, 92]);
    expect(surfaces.map((view) => view.frame.size), const [
      Size(68, 46),
      Size(68, 46),
    ]);
    expect(
      surfaces.map((view) => view.children.single),
      buttons.map((b) => b.id),
    );
    expect(buttons.map((view) => view.frame.size), const [
      Size(68, 46),
      Size(68, 46),
    ]);

    fixture.root.dispatchEvent(
      NativeEventDescriptor(nodeId: buttons.first.id, eventType: 'onPressed'),
    );
    expect(activations, 1);
  });

  test('spacing changes and clears without replacing child nodes', () {
    final child = _Pair(() {});
    final fixture = _Fixture(child);
    final group = fixture.nodeOfType('GlassGroup');
    final baseline = fixture.snapshot;

    for (final spacing in [44.0, 0.0, null]) {
      fixture.update(child, spacing);
      final updated = fixture.nodeOfType('GlassGroup');
      expect(updated.id, group.id);
      expect(updated.frame, group.frame);
      expect(updated.children, group.children);
      expect(fixture.snapshot.nodes.keys, baseline.nodes.keys);
      expect(
        updated.properties['glassSpacing'],
        spacing == null ? null : NativeDoubleValue(spacing),
      );
      for (final node in baseline.nodes.values.where(
        (node) => node.id != group.id,
      )) {
        expect(fixture.snapshot[node.id], node);
      }
    }
  });

  for (final (platform, os, version, fallback) in [
    (1, 27, 2, 0),
    (1, 18, 0, 1),
    (2, 24, 0, 1),
  ]) {
    test(
      'glass appearance and clearing retain child geometry on $platform/$os',
      () {
        const content = SizedBox(
          width: 68,
          height: 46,

          child: FixedActionLeaf(label: 'Badge', onPressed: null),
        );
        final fixture = _Fixture(
          const GlassContainer(
            style: GlassStyle.clear,
            shape: GlassShape.capsule(maximumRadius: 19),
            tintColor: Color(0xa6072e27),
            isInteractive: true,
            padding: EdgeInsets.symmetric(horizontal: 9, vertical: 8),

            child: content,
          ),
          platform: platform,
          os: os,
          version: version,
          fallback: fallback,
        );
        final glass = fixture.nodeOfType('GlassContainer');
        final button = fixture.nodeOfType('UIButton');
        expect(glass.frame.size, const Size(86, 62));
        expect(button.frame, const Rect.fromLTWH(9, 8, 68, 46));
        expect(
          glass.properties['glassAppearance'],
          const NativeStringValue('[1,true,2785488423,[1,19.0]]'),
        );

        fixture.update(
          const GlassContainer(
            shape: GlassShape.rounded(
              BorderRadius.only(bottomRight: Radius.circular(12)),
            ),
            padding: EdgeInsets.symmetric(horizontal: 9, vertical: 8),

            child: content,
          ),
          null,
        );
        expect(
          fixture.nodeOfType('GlassContainer').properties['glassAppearance'],
          const NativeStringValue('[0,false,null,[2,0.0,0.0,12.0,0.0]]'),
        );
        fixture.update(
          const GlassContainer(
            padding: EdgeInsets.symmetric(horizontal: 9, vertical: 8),

            child: content,
          ),
          null,
        );
        final reset = fixture.nodeOfType('GlassContainer');
        expect(reset.id, glass.id);
        expect(reset.frame, glass.frame);
        expect(reset.properties, isEmpty);
        expect(fixture.nodeOfType('UIButton'), button);
      },
    );
  }

  for (final (platform, os) in [(1, 16), (2, 37)]) {
    test('fallback surfaces have no group mutation on $platform/$os', () {
      var activations = 0;
      final pair = _Pair(() => activations++);
      final fixture = _Fixture(
        pair,
        platform: platform,
        os: os,
        version: 0,
        fallback: 1,
        spacing: 52,
      );

      expect(fixture.nodesOfType('GlassGroup'), isEmpty);
      final surfaces = fixture.nodesOfType('GlassContainer').toList();
      final buttons = fixture.nodesOfType('UIButton').toList();
      expect(surfaces.map((node) => node.frame.left), [0, 92]);
      expect(
        surfaces.map((node) => node.children.single),
        buttons.map((node) => node.id),
      );
      expect(surfaces.every((node) => node.eventTypes.isEmpty), isTrue);

      final baseline = fixture.snapshot;
      for (final spacing in [0.0, null]) {
        fixture.update(pair, spacing);
        expect(fixture.snapshot.nodes, baseline.nodes);
      }

      fixture.root.dispatchEvent(
        NativeEventDescriptor(nodeId: buttons.first.id, eventType: 'onPressed'),
      );
      expect(activations, 1);
    });
  }

  for (final (platform, os, version, fallback) in [
    (2, 37, 2, 0),
    (2, 37, 0, 2),
    (1, 18, 2, 0),
    (1, 18, 0, 2),
    (1, 27, 0, 0),
    (1, 27, 1, 0),
    (1, 27, 3, 0),
  ]) {
    test('ordinary fallback for host $platform/$os/$version/$fallback', () {
      var activations = 0;
      final fixture = _Fixture(
        _Pair(() => activations++),
        platform: platform,
        os: os,
        version: version,
        fallback: fallback,
        spacing: 52,
      );
      expect(fixture.nodesOfType('GlassGroup'), isEmpty);
      expect(fixture.nodesOfType('GlassContainer'), isEmpty);
      final buttons = fixture.nodesOfType('UIButton').toList();
      expect(buttons.map((view) => view.frame.left), [0, 92]);
      expect(buttons.map((view) => view.frame.size), const [
        Size(68, 46),
        Size(68, 46),
      ]);
      fixture.root.dispatchEvent(
        NativeEventDescriptor(nodeId: buttons.first.id, eventType: 'onPressed'),
      );
      expect(activations, 1);
    });
  }

  test('invalid spacing is rejected even on a fallback host', () {
    for (final value in [-1.0, double.nan, double.infinity]) {
      expect(
        () => _Fixture(_Pair(() {}), platform: 2, spacing: value),
        throwsArgumentError,
      );
    }
  });

  test(
    'fallback retains authored padding and diagnoses invalid native shape',
    () {
      const child = SizedBox(
        width: 36,
        height: 24,
        child: FixedActionLeaf(label: 'Badge', onPressed: null),
      );
      final fixture = _Fixture(
        const GlassContainer(
          style: GlassStyle.clear,
          shape: GlassShape.capsule(),
          tintColor: Color(0xa6072e27),
          isInteractive: true,
          padding: EdgeInsets.fromLTRB(3, 7, 11, 13),

          child: child,
        ),
        platform: 2,
      );
      expect(fixture.nodesOfType('GlassContainer'), isEmpty);
      expect(
        fixture.nodeOfType('UIButton').frame,
        const Rect.fromLTWH(3, 7, 36, 24),
      );
      expect(
        () => _Fixture(
          const GlassContainer(
            shape: GlassShape.rounded(
              BorderRadius.all(Radius.elliptical(10, 5)),
            ),

            child: child,
          ),
          platform: 2,
        ),
        throwsArgumentError,
      );
    },
  );
}

class _Pair extends StatelessWidget {
  const _Pair(this.onPressed);

  final void Function() onPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      textDirection: TextDirection.ltr,

      children: [
        GlassContainer(
          child: SizedBox(
            width: 68,
            height: 46,

            child: FixedActionLeaf(label: 'First', onPressed: onPressed),
          ),
        ),

        const SizedBox(width: 24),

        GlassContainer(
          child: SizedBox(
            width: 68,
            height: 46,

            child: FixedActionLeaf(label: 'Second', onPressed: onPressed),
          ),
        ),
      ],
    );
  }
}

class _Fixture {
  _Fixture(
    Widget child, {
    int platform = 1,
    int os = 27,
    int version = 2,
    int fallback = 0,
    int morphVersion = 0,
    double? spacing,
    GlassTransition transition = GlassTransition.none,
    bool reduceMotion = false,
    IntrinsicMeasurementService? measurementService,
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: _Consumer())
      ..materializer = DelegateNativeTreeMaterializer(
        (element) => root.materialise(element),
      );
    root =
        NativeControlRoot(
            measurementService: measurementService,

            child: MediaQuery(
              data: MediaQueryData(disableAnimations: reduceMotion),

              child: GlassGroup(
                spacing: spacing,
                transition: transition,

                child: child,
              ),
            ),
          ).createElement()
          ..assignScheduler(engine.dirtyQueue)
          ..updateMeasurementContext(
            ConfiguredButtonMeasurementContext(
              platform: platform,
              mappingVersion: platform == 1 ? 4 : 1,
              metricContextSerial: 1,
              density: 2,
              locale: 'en',
              resourceIdentity: 'glass',
              iosGlassVersion: version,
              iosGlassMorphVersion: morphVersion,
              glassFallbackVersion: fallback,
              osMajorVersion: os,
              osMinorVersion: 0,
              osPatchVersion: 0,
            ),
          )
          ..mount(null, null);
    engine.rootElement = root;
    owner.rootNode = root.layoutNode;
    owner.stageRootConstraints(
      const BoxConstraints(maxWidth: 240, maxHeight: 120),
    );
    engine.flush();
  }

  final owner = LayoutOwner();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  NativeTreeSnapshot get snapshot => engine.committedSnapshot;

  void update(Widget child, double? spacing) {
    root.update(
      NativeControlRoot(
        child: MediaQuery(
          data: const MediaQueryData(),

          child: GlassGroup(spacing: spacing, child: child),
        ),
      ),
    );
    engine.flush();
  }

  NativeNode nodeOfType(String type) => nodesOfType(type).single;

  Iterable<NativeNode> nodesOfType(String type) =>
      snapshot.nodes.values.where((node) => node.viewType.value == type);
}

class _SymbolMeasurement extends IntrinsicMeasurementService {
  const _SymbolMeasurement();

  @override
  MeasurementResult measureSymbol(SystemSymbolMeasurementRequest request) =>
      const MeasurementResult(size: Size(40, 30));

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      throw UnimplementedError();

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      throw UnimplementedError();
}

class _Consumer implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}
