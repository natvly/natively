import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/icon.dart'
    show ComposedIconHost, IconResource;
import 'package:natively_widgets/src/native_control.dart'
    show NativeHostElement;
import 'package:test/test.dart';

class _Measurement extends IntrinsicMeasurementService {
  bool scaleAware = false;
  final glyphRequests = <ConfiguredButtonMeasurementRequest>[];

  @override
  MeasurementResult measure(MeasurementRequest request) {
    final scale = scaleAware
        ? request.fontSize * request.textScaleFactor / 14
        : 1.0;
    final lineHeight = scaleAware ? 10.0 : 20.0;

    return MeasurementResult(
      size: Size(request.content.length * 8 * scale, lineHeight * scale),
    );
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) => [for (final request in requests) measure(request.text)];

  @override
  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) {
    for (final request in requests) {
      request.validate();
      if (request.glyphFit != null) glyphRequests.add(request);
    }
    return [
      for (final request in requests)
        if (request.glyphFit == null)
          const MeasurementResult(size: Size(48, 48))
        else
          const MeasurementResult(size: Size(20, 20)),
    ];
  }

  @override
  List<MeasurementResult> measureSymbolBatch(
    List<SystemSymbolMeasurementRequest> requests,
  ) => requests
      .map((request) => MeasurementResult(size: Size.square(request.pointSize)))
      .toList();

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

class _IconLookupElement extends Element {
  _IconLookupElement() : super(const SizedBox());
}

class _IconLookupOwner extends Element implements ComposedIconHost {
  _IconLookupOwner(Icon super.widget);

  @override
  ({double? size, Color? color, FontWeight? weight}) get iconDefaults =>
      (size: 16, color: (widget as Icon).color, weight: null);

  @override
  Object? get fitRevision => null;

  @override
  Size fitGlyph(IconResource resource, FontWeight weight, double scale) =>
      throw UnsupportedError('The lookup fixture does not fit glyphs.');
}

class _IconLookupPresentation extends NativeHostElement {
  _IconLookupPresentation() : super(const SizedBox());

  @override
  bool get isPresentationRoot => true;

  @override
  NativeNodeId get nativeId => throw UnimplementedError();

  @override
  NativeViewType get viewType => throw UnimplementedError();

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  LayoutNode get layoutNode => throw UnimplementedError();
}

class _Avatar extends StatefulWidget {
  const _Avatar({required this.name});

  final String name;
  static int mounts = 0, disposals = 0;

  @override
  State<_Avatar> createState() => _AvatarState();
}

class _AvatarState extends State<_Avatar> {
  @override
  void initState() {
    super.initState();
    _Avatar.mounts++;
  }

  @override
  void dispose() {
    _Avatar.disposals++;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 32,
    height: 32,
    child: Text(widget.name, semanticsLabel: ''),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const _Avatar(name: 'AB'),
      Flexible(child: Text(name)),
    ],
  );
}

class _StatusHeading extends StatelessWidget {
  const _StatusHeading({required this.status});

  final bool status;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [const Text('Alex'), if (status) const Text('Available')],
  );
}

class _CallIconContent extends StatelessWidget {
  const _CallIconContent({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 34,
      height: 26,

      child: Stack(
        children: [
          Icon.adaptive(
            material: Icons.call_outlined,
            sfSymbol: SFSymbols.phone,
            size: 24,
            color: color,
            semanticLabel: '',
          ),

          PositionedDirectional(
            end: 0,
            top: 7,

            child: Icon.adaptive(
              material: Icons.expand_more,
              sfSymbol: SFSymbols.chevronDown,
              size: 10,
              color: color,
              semanticLabel: '',
            ),
          ),
        ],
      ),
    );
  }
}

class _EditedCallIcon extends StatelessWidget {
  const _EditedCallIcon({required this.positioned, required this.platform});

  final ValueNotifier<bool> positioned;
  final int platform;

  @override
  Widget build(BuildContext context) {
    final handset = Icon.adaptive(
      material: Icons.call_outlined,
      sfSymbol: SFSymbols.phone,
      semanticLabel: '',
      color: Colors.black,
      size: positioned.value ? 24 : null,
    );

    return SizedBox(
      width: 34,
      height: 26,

      child: Stack(
        children: [
          if (positioned.value) Positioned(top: 1, child: handset) else handset,

          Positioned(
            bottom: 8,
            right: -1,

            child: Icon.adaptive(
              material: Icons.expand_more,
              sfSymbol: SFSymbols.chevronDown,
              fontWeight: platform == 1 ? FontWeight.bold : FontWeight.normal,
              size: 10,
              color: Colors.black,
              semanticLabel: '',
            ),
          ),
        ],
      ),
    );
  }
}

class _Fixture {
  _Fixture(
    Widget content, {
    int capability = 1,
    int contentVersion = 1,
    int menuVersion = 0,
    int platform = 2,
    this.epoch,
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: _Consumer());
    root = configuration(content).createElement()
      ..assignScheduler(engine.dirtyQueue)
      ..updateMeasurementContext(
        ConfiguredButtonMeasurementContext(
          platform: platform,
          mappingVersion: platform == 1 ? (capability == 3 ? 9 : 4) : 3,
          osMajorVersion: menuVersion > 0 ? (platform == 1 ? 26 : 37) : null,
          osMinorVersion: menuVersion > 0 ? (platform == 1 ? 4 : 0) : null,
          osPatchVersion: menuVersion > 0 ? 0 : null,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'subtree-test',
          appBarButtonHostingVersion: 1,
          appBarSubtreeVersion: capability,
          appBarContentVersion: contentVersion,
          appBarMenuVersion: menuVersion,
          staticAppBarMeasurementVersion: 4,
          nativeButtonTypographyVersion: 1,
          nativeButtonIconMetricsVersion: 1,
          appBarSearchVersion: 1,
        ),
      )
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
    owner.stageRootConstraints(BoxConstraints.tight(const Size(400, 800)));
    engine.flush();
  }

  final owner = LayoutOwner();
  final int? epoch;
  final measurement = _Measurement();
  TextDirection direction = TextDirection.ltr;
  double textScale = 1;
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  NativeControlRoot configuration(Widget content) => NativeControlRoot(
    navigationSessionEpoch: epoch,
    measurementService: measurement,
    child: Directionality(
      textDirection: direction,
      child: MediaQuery(
        data: MediaQueryData(
          size: const Size(400, 800),
          textScaleFactor: textScale,
        ),
        child: content is AppBar
            ? Scaffold(appBar: content, body: const Text('Body'))
            : content,
      ),
    ),
  );

  NativeNode get hosted => engine.committedSnapshot.nodes.values.singleWhere(
    (node) => node.eventTypes.contains('hostedBounds'),
  );

  void bounds({
    NativeNode? node,
    double width = 32,
    double height = 32,
    bool visible = true,
    int serial = 7,
  }) {
    final bytes = ByteData(48)
      ..setUint32(0, 1, Endian.little)
      ..setUint32(4, visible ? 1 : 0, Endian.little)
      ..setUint64(8, serial, Endian.little)
      ..setFloat64(16, 200, Endian.little)
      ..setFloat64(24, 48, Endian.little)
      ..setFloat64(32, width, Endian.little)
      ..setFloat64(40, height, Endian.little);
    root.dispatchEvent(
      NativeEventDescriptor(
        nodeId: (node ?? hosted).id,
        eventType: 'hostedBounds',
      ),
      bytes.buffer.asUint8List(),
    );
    engine.flush();
  }

  void update(Widget content) {
    root.update(configuration(content));
    engine.flush();
  }
}

void main() {
  for (final (platform, name) in [(1, 'iOS'), (2, 'Android')]) {
    test('branch AppBar retains hosted title and leading on $name', () {
      var presses = 0;
      final workspace = Scaffold(
        appBar: AppBar(
          title: const _StatusHeading(status: true),
          leading: const _Avatar(name: 'AB'),

          actions: [
            IconButton(
              tooltip: 'Call',
              onPressed: () => presses++,

              icon: const Icon.adaptive(
                material: Icons.call_outlined,
                sfSymbol: SFSymbols.phone,
              ),
            ),
          ],
        ),

        body: const Text('Workspace'),
      );
      const settings = Scaffold(
        appBar: AppBar(title: Text('Settings')),

        body: Text('Settings body'),
      );
      final fixture = _Fixture(
        IndexedStack(index: 1, children: [workspace, settings]),
        capability: 3,
        platform: platform,
      );

      Iterable<NativeNode> nodes() =>
          fixture.engine.committedSnapshot.nodes.values;
      List<NativeNodeId> slotRoots() => nodes()
          .where((node) => node.eventTypes.contains('hostedBounds'))
          .map((node) {
            expect(node.parentId, isNull);
            return node.id;
          })
          .toList();
      void press(NativeNodeId id) {
        fixture.root.dispatchEvent(
          NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
          null,
        );
      }

      final roots = slotRoots();
      expect(roots, hasLength(2));
      final action = nodes()
          .singleWhere((node) => node.eventTypes.contains('onPressed'))
          .id;
      press(action);
      expect(presses, 0);

      fixture.update(IndexedStack(children: [workspace, settings]));
      expect(slotRoots(), roots);
      for (final id in roots) {
        fixture.bounds(node: fixture.engine.committedSnapshot[id], height: 48);
      }
      expect(
        nodes().any(
          (node) =>
              node.properties['text'] == const NativeValue.string('Available'),
        ),
        isTrue,
      );
      press(action);
      expect(presses, 1);

      fixture.update(IndexedStack(index: 1, children: [workspace, settings]));
      press(action);
      expect(presses, 1);
      fixture.update(IndexedStack(children: [workspace, settings]));
      expect(slotRoots(), roots);
      expect(_Avatar.mounts, 1);
      expect(_Avatar.disposals, 0);
      press(action);
      expect(presses, 2);
    });
  }

  test(
    'icon lookup stops at presentation roots and follows a changed parent',
    () {
      const red = Color(0xffff0000);
      const blue = Color(0xff0000ff);
      const green = Color(0xff00aa00);
      final outer = _IconLookupOwner(const Icon(null, color: red))
        ..mount(null, null);
      final firstRoot = _IconLookupPresentation()..mount(outer, null);
      final secondRoot = _IconLookupPresentation()..mount(firstRoot, null);
      final inner = _IconLookupOwner(const Icon(null, color: blue))
        ..mount(secondRoot, null);
      final context = _IconLookupElement()..mount(inner, null);
      const icon = Icon(null);

      NativeValue? tint() => icon.computeProperties(context)['textColor'];

      expect(tint(), NativeValue.color(blue.value));
      inner.update(const Icon(null, color: green));
      expect(tint(), NativeValue.color(green.value));

      context.detachForNativeLease(inner);
      context.attachToNativeLease(secondRoot);
      expect(tint(), isNull);

      context.detachForNativeLease(secondRoot);
      context.attachToNativeLease(outer);
      expect(tint(), NativeValue.color(red.value));
    },
  );

  test('composed default query admits only the negotiated subtree version', () {
    for (final platform in [1, 2]) {
      for (final capability in [0, 1, 2, 3, 4, 99]) {
        final fixture = _Fixture(
          const AppBar(),
          platform: platform,
          capability: capability,
        );
        expect(
          IconButton.supportsComposedIconDefaults(fixture.root),
          capability == 3,
          reason: '$platform / $capability',
        );
      }
    }
  });

  test('composed default query reads the active host for each context', () {
    ConfiguredButtonMeasurementContext snapshot(int version, int serial) {
      return ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        metricContextSerial: serial,
        density: 2,
        locale: 'en',
        resourceIdentity: 'icon-query',
        appBarSubtreeVersion: version,
      );
    }

    Element leafOf(NativeControlRootElement root) {
      late Element leaf;
      root.visitChildren((element) => leaf = element);
      return leaf;
    }

    const configuration = NativeControlRoot(child: SizedBox());
    final root = configuration.createElement();
    root.updateMeasurementContext(snapshot(3, 7));
    expect(IconButton.supportsComposedIconDefaults(root), isFalse);

    root.mount(null, null);
    final leaf = leafOf(root);
    expect(IconButton.supportsComposedIconDefaults(root), isTrue);
    expect(IconButton.supportsComposedIconDefaults(leaf), isTrue);

    root.updateMeasurementContext(snapshot(3, 8));
    expect(leafOf(root), same(leaf));
    expect(IconButton.supportsComposedIconDefaults(leaf), isTrue);

    final replacement = configuration.createElement()..mount(null, null);
    expect(
      IconButton.supportsComposedIconDefaults(leafOf(replacement)),
      isFalse,
    );
    replacement.updateMeasurementContext(snapshot(2, 9));
    expect(
      IconButton.supportsComposedIconDefaults(leafOf(replacement)),
      isFalse,
    );
    expect(IconButton.supportsComposedIconDefaults(leaf), isTrue);

    root.deactivate();
    expect(root.mounted, isTrue);
    expect(IconButton.supportsComposedIconDefaults(root), isFalse);
    expect(IconButton.supportsComposedIconDefaults(leaf), isFalse);
    root.unmount();
    expect(IconButton.supportsComposedIconDefaults(root), isFalse);
    replacement.deactivate();
    replacement.unmount();
  });

  for (final platform in [2]) {
    test(
      'reassembly replaces a hosted handset inside its retained menu ($platform)',
      () {
        final positioned = ValueNotifier(false);
        addTearDown(positioned.dispose);
        var selected = 0;
        final bar = AppBar(
          actions: [
            MenuAnchor(
              menuChildren: [
                MenuItemButton(
                  onPressed: () => selected++,

                  child: const Text('Voice call'),
                ),
              ],

              builder: (context, controller, child) {
                return IconButton(
                  tooltip: 'Call options',
                  onPressed: controller.open,

                  icon: _EditedCallIcon(
                    positioned: positioned,
                    platform: platform,
                  ),
                );
              },
            ),
          ],
        );

        final cold = _Fixture(
          bar,
          capability: 3,
          menuVersion: 5,
          platform: platform,
          epoch: 71,
        )..bounds(width: 34, height: 26);
        expect(cold.hosted.children, hasLength(2));
        final coldHandset =
            cold.engine.committedSnapshot[cold.hosted.children.first]!;
        expect(coldHandset.properties['hostedButtonGlyph'], isNotNull);

        positioned.value = true;
        final live = _Fixture(
          bar,
          capability: 3,
          menuVersion: 5,
          platform: platform,
          epoch: 71,
        )..bounds(width: 34, height: 26);
        final before = live.engine.committedSnapshot;
        final host = live.hosted;
        final [handset, chevron] = host.children;
        final trigger = before.nodes.values.singleWhere(
          (node) => node.properties.containsKey('menuAnchor'),
        );
        final triggerElement = live.root.nativeControl(trigger.id);
        final chevronElement = live.root.nativeControl(chevron);
        live.root.acknowledgePendingMutations(snapshot: before);

        void reassemble(Element element) {
          element.markNeedsBuild();
          element.visitChildren(reassemble);
        }

        positioned.value = false;
        reassemble(live.root);
        live.engine.flush();
        final after = live.engine.committedSnapshot;

        expect(live.root.resolvePublicationBoundaries(before, after), isNull);
        expect(live.hosted.id, host.id);
        expect(live.hosted.children.last, chevron);
        expect(live.root.nativeControl(chevron), same(chevronElement));
        expect(live.root.nativeControl(trigger.id), same(triggerElement));
        expect(
          after[trigger.id]!.properties['menuAnchor'],
          trigger.properties['menuAnchor'],
        );
        expect(after.contains(handset), isFalse);

        final updatedHandset = after[live.hosted.children.first]!;
        expect(updatedHandset.frame, coldHandset.frame);
        expect(updatedHandset.properties, coldHandset.properties);

        final menu =
            jsonDecode(
                  (trigger.properties['menuAnchor']! as NativeStringValue)
                      .value,
                )
                as Map<String, Object?>;
        final [row] = menu['items']! as List<Object?>;
        final token = (row! as Map<String, Object?>)['token']! as String;
        final payload = ByteData(8)
          ..setUint64(0, int.parse(token, radix: 16), Endian.little);
        live.root.dispatchEvent(
          NativeEventDescriptor(
            nodeId: trigger.id,
            eventType: 'nativeMenuSelect',
          ),
          payload.buffer.asUint8List(),
        );
        expect(selected, 1);
      },
    );

    test('composed glyph inherits size and tint independently ($platform)', () {
      const red = Color(0xffff0000);
      const blue = Color(0xff0000ff);
      AppBar appBar({double? size, Color? color, ButtonStyle? style}) {
        return AppBar(
          actions: [
            IconButton(
              onPressed: () {},
              tooltip: 'Call',
              style: style,

              icon: Padding(
                padding: EdgeInsets.zero,

                child: Icon.adaptive(
                  sfSymbol: SFSymbols.phone,
                  material: Icons.call_outlined,
                  size: size,
                  color: color,
                ),
              ),
            ),
          ],
        );
      }

      final fixture = _Fixture(appBar(), capability: 3, platform: platform);
      fixture.bounds(width: 20, height: 20);
      NativeNode glyph() =>
          fixture.engine.committedSnapshot.nodes.values.singleWhere(
            (node) => node.properties.keys.any(
              (name) =>
                  name == 'hostedButtonGlyph' ||
                  name == 'systemSymbol' ||
                  name == 'fontGlyph',
            ),
          );
      final id = glyph().id;
      final directProperty = platform == 1 ? 'systemSymbol' : 'fontGlyph';
      final resource =
          glyph().properties['hostedButtonGlyph']! as NativeStringValue;
      expect(resource.value, endsWith(',400,null,1.0,true]'));
      expect(
        fixture.hosted.properties['hostedPreferredWidth'],
        const NativeValue.double(20),
      );
      expect(fixture.measurement.glyphRequests, isNotEmpty);
      final fit = fixture.measurement.glyphRequests.first;
      expect(fit.glyphFit!.owner == 0, platform == 2);
      expect(fit.iconSize, platform == 2 ? isNull : 0);

      fixture.update(appBar(color: red));
      expect(glyph().properties['textColor'], NativeValue.color(red.value));
      expect(
        (glyph().properties['hostedButtonGlyph']! as NativeStringValue).value,
        endsWith(',400,null,1.0,false]'),
      );
      expect(glyph().id, id);

      fixture.update(appBar(size: 12));
      expect(glyph().properties['textColor'], isNull);
      expect(
        (glyph().properties['hostedButtonGlyph']! as NativeStringValue).value,
        endsWith(',400,12.0,1,true]'),
      );
      expect(
        fixture.hosted.properties['hostedPreferredWidth'],
        const NativeValue.double(12),
      );

      fixture.update(
        appBar(
          color: red,
          style: const ButtonStyle(
            iconSize: WidgetStatePropertyAll(16),
            foregroundColor: WidgetStatePropertyAll(blue),
          ),
        ),
      );
      expect(glyph().properties['hostedButtonGlyph'], isNull);
      expect(glyph().properties[directProperty], isNotNull);
      final button = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (node) =>
            node.properties['hostedSubtreeMode'] == const NativeValue.int(1),
      );
      expect(button.properties['textColor'], isNull);
      expect(glyph().properties['textColor'], NativeValue.color(red.value));
      expect(
        fixture.hosted.properties['hostedPreferredWidth'],
        const NativeValue.double(16),
      );
      expect(glyph().id, id);

      fixture.update(appBar());
      expect(glyph().properties['textColor'], isNull);
      expect(glyph().properties['hostedButtonGlyph'], resource);
      expect(
        fixture.hosted.properties['hostedPreferredWidth'],
        const NativeValue.double(20),
      );
      expect(glyph().id, id);
    });
  }

  setUp(() {
    _Avatar.mounts = 0;
    _Avatar.disposals = 0;
  });

  test('new AppBar projection preserves subtitle capability by runtime', () {
    for (final version in [1, 2, 3, 4]) {
      for (final os in [25, 26, 27]) {
        final context = ConfiguredButtonMeasurementContext(
          platform: 1,
          mappingVersion: 1,
          metricContextSerial: 1,
          density: 3,
          locale: 'en',
          resourceIdentity: 'test',
          appBarContentVersion: version,
          osMajorVersion: os,
        );

        expect(context.supportsAppBarSubtitle, os >= 26);
      }
    }
  });

  test('decorative Back text updates and clears without replacing title', () {
    final fixture = _Fixture(
      const AppBar(
        centerTitle: false,
        ios: IOSAppBarStyle(backIndicatorText: '3'),

        title: _Avatar(name: 'AB'),
      ),
      platform: 1,
      contentVersion: 4,
    );
    fixture.bounds();

    NativeNode bar() =>
        fixture.engine.committedSnapshot.nodes.values.singleWhere(
          (node) =>
              node.properties.containsKey('appBarAutomaticallyImplyLeading'),
        );

    final barId = bar().id;
    final titleId = fixture.hosted.id;

    for (final value in <String?>['3', '4', '12', '', null, '3']) {
      fixture.update(
        AppBar(
          centerTitle: false,
          ios: IOSAppBarStyle(backIndicatorText: value),

          title: const _Avatar(name: 'AB'),
        ),
      );

      expect(bar().id, barId);
      expect(fixture.hosted.id, titleId);
      expect(_Avatar.mounts, 1);
      expect(
        bar().properties['iosBackIndicatorText'],
        value == null ? null : NativeValue.string(value),
      );
      expect(bar().properties.containsKey('iosBackButtonTitle'), isFalse);
    }
  });

  test('decorative Back text is gated on iOS and ignored on Android', () {
    const bar = AppBar(ios: IOSAppBarStyle(backIndicatorText: '3'));
    expect(
      () => _Fixture(bar, platform: 1, contentVersion: 3),
      throwsUnsupportedError,
    );

    final fixture = _Fixture(bar);
    expect(
      fixture.engine.committedSnapshot.nodes.values.any(
        (node) => node.properties.containsKey('iosBackIndicatorText'),
      ),
      isFalse,
    );
    expect(
      const IOSAppBarStyle(backIndicatorText: '3'),
      const IOSAppBarStyle(backIndicatorText: '3'),
    );
    expect(
      const IOSAppBarStyle(backIndicatorText: '3'),
      isNot(const IOSAppBarStyle(backIndicatorText: '4')),
    );
    expect(
      const IOSAppBarStyle(backIndicatorText: '3').hashCode,
      const IOSAppBarStyle(backIndicatorText: '3').hashCode,
    );
  });

  test('supplementary leading and back title retain and clear on iOS', () {
    final fixture = _Fixture(
      const AppBar(
        leading: _Avatar(name: 'AB'),
        ios: IOSAppBarStyle(
          leadingSupplementsBackButton: true,
          backButtonTitle: '7',
        ),
      ),
      platform: 1,
      contentVersion: 2,
    );
    fixture.bounds();

    NativeNode bar() =>
        fixture.engine.committedSnapshot.nodes.values.singleWhere(
          (node) =>
              node.properties.containsKey('appBarAutomaticallyImplyLeading'),
        );
    final barId = bar().id;
    final leadingId = fixture.hosted.id;
    expect(
      bar().properties['iosLeadingSupplementsBackButton'],
      const NativeValue.bool(true),
    );
    expect(
      bar().properties['iosBackButtonTitle'],
      const NativeValue.string('7'),
    );

    fixture.update(
      const AppBar(
        leading: _Avatar(name: 'CD'),
        ios: IOSAppBarStyle(
          leadingSupplementsBackButton: false,
          backButtonTitle: '',
        ),
      ),
    );
    expect(bar().id, barId);
    expect(fixture.hosted.id, leadingId);
    expect(_Avatar.mounts, 1);
    expect(
      bar().properties['iosLeadingSupplementsBackButton'],
      const NativeValue.bool(false),
    );
    expect(
      bar().properties['iosBackButtonTitle'],
      const NativeValue.string(''),
    );

    fixture.update(const AppBar(leading: _Avatar(name: 'CD')));
    expect(
      bar().properties.containsKey('iosLeadingSupplementsBackButton'),
      isFalse,
    );
    expect(bar().properties.containsKey('iosBackButtonTitle'), isFalse);
    expect(fixture.hosted.id, leadingId);
  });

  test(
    'supplementary properties reject an old iOS host but are ignored on Android',
    () {
      const bar = AppBar(
        ios: IOSAppBarStyle(
          leadingSupplementsBackButton: true,
          backButtonTitle: '7',
        ),
      );
      expect(() => _Fixture(bar, platform: 1), throwsUnsupportedError);

      final android = _Fixture(bar);
      expect(
        android.engine.committedSnapshot.nodes.values.any(
          (node) =>
              node.properties.containsKey('iosLeadingSupplementsBackButton') ||
              node.properties.containsKey('iosBackButtonTitle'),
        ),
        isFalse,
      );
      expect(
        const IOSAppBarStyle(),
        isNot(const IOSAppBarStyle(backButtonTitle: '7')),
      );
      expect(
        const IOSAppBarStyle(leadingSupplementsBackButton: true),
        const IOSAppBarStyle(leadingSupplementsBackButton: true),
      );
    },
  );

  test(
    'empty reservation, preferred-only measurement, allocation and compatible State',
    () {
      final fixture = _Fixture(const AppBar(leading: _Avatar(name: 'AB')));
      final rootId = fixture.hosted.id;
      expect(
        _Avatar.mounts,
        1,
      ); // Outer component mounts normally; no layout before offer.
      expect(fixture.hosted.children, isEmpty);
      expect(fixture.hosted.frame.size, Size.zero);
      fixture.bounds(width: 0, height: 0, visible: false);
      expect(fixture.hosted.children, isEmpty);
      expect(
        fixture.hosted.properties['hostedPreferredWidth'],
        const NativeValue.double(32),
      );
      fixture.bounds();
      expect(fixture.hosted.children, hasLength(1));
      expect(fixture.hosted.frame.size, const Size(32, 32));
      final textId = fixture.hosted.children.single;
      fixture.update(const AppBar(leading: _Avatar(name: 'CD')));
      expect(fixture.hosted.id, rootId);
      expect(fixture.hosted.children.single, textId);
      expect(_Avatar.mounts, 1);
      fixture.bounds(width: 20, height: 32);
      expect(
        fixture.hosted.properties['hostedPreferredWidth'],
        const NativeValue.double(32),
      );
      expect(fixture.hosted.frame.size, const Size(20, 32));
      fixture.bounds(width: 0, height: 0, visible: false);
      expect(fixture.hosted.frame.size, const Size(20, 32));
      fixture.update(const AppBar());
      expect(_Avatar.disposals, 1);
      expect(fixture.engine.committedSnapshot[rootId], isNull);
    },
  );

  test('native button callbacks use the current registration once', () {
    var first = 0, current = 0;
    final fixture = _Fixture(
      AppBar(
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: () => first++,
            icon: const _Avatar(name: 'AB'),
          ),
        ],
      ),
    );
    fixture.bounds();
    final id = fixture.engine.committedSnapshot.nodes.values
        .singleWhere((node) => node.viewType.value == 'AppBarIconButton')
        .id;
    fixture.update(
      AppBar(
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: () => current++,
            icon: const _Avatar(name: 'CD'),
          ),
        ],
      ),
    );
    fixture.root.dispatchEvent(
      NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
    );
    expect(first, 0);
    expect(current, 1);
    fixture.update(
      const AppBar(
        actions: [
          IconButton(
            tooltip: 'Profile',
            onPressed: null,
            icon: _Avatar(name: 'CD'),
          ),
        ],
      ),
    );
    fixture.root.dispatchEvent(
      NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
    );
    expect(current, 1);
  });

  test(
    'rejects unavailable host and unsupported interaction before publication',
    () {
      expect(
        () =>
            _Fixture(const AppBar(leading: _Avatar(name: 'AB')), capability: 0),
        throwsUnsupportedError,
      );
      expect(
        () => _Fixture(
          AppBar(
            actions: [
              IconButton(
                icon: const _Avatar(name: 'AB'),
                onPressed: () {},
              ),
            ],
          ),
        ),
        throwsUnsupportedError,
      );
      expect(
        () => _Fixture(
          const AppBar(
            title: SizedBox(width: 32, height: 32),
            subtitle: Text('External'),
          ),
        ),
        throwsUnsupportedError,
      );
    },
  );

  test('malformed event rejects and stale metric event cannot allocate', () {
    final fixture = _Fixture(const AppBar(leading: _Avatar(name: 'AB')));
    expect(
      () => fixture.root.dispatchEvent(
        NativeEventDescriptor(
          nodeId: fixture.hosted.id,
          eventType: 'hostedBounds',
        ),
        Uint8List(47),
      ),
      throwsArgumentError,
    );
    fixture.bounds(serial: 6);
    expect(fixture.hosted.frame.size, Size.zero);
  });

  test('flex title updates before native allocation and after compression', () {
    final fixture = _Fixture(const AppBar(title: _Heading('Alice')));
    final id = fixture.hosted.id;
    fixture.update(const AppBar(title: _Heading('Alice Brown')));
    fixture.bounds(width: 0, height: 0, visible: false);
    fixture.update(
      const AppBar(title: _Heading('Alice Brown with a long name')),
    );
    fixture.bounds(width: 80, height: 32);
    fixture.update(const AppBar(title: _Heading('Alice')));
    expect(fixture.hosted.id, id);
    expect(fixture.hosted.frame.size, const Size(80, 32));
    expect(_Avatar.mounts, 1);
  });

  test('removing title status publishes its measured preferred geometry', () {
    final fixture = _Fixture(
      const AppBar(title: _StatusHeading(status: true)),
      epoch: 33,
    );
    fixture.bounds(width: 72, height: 40);
    final before = fixture.engine.committedSnapshot;
    fixture.root.acknowledgePendingMutations(snapshot: before);
    fixture.update(const AppBar(title: _StatusHeading(status: false)));
    fixture.root.layoutNode.markNeedsLayout();
    fixture.engine.flush();
    final desired = fixture.engine.committedSnapshot;
    expect(
      desired[fixture.hosted.id]!.properties['hostedPreferredHeight'],
      const NativeValue.double(20),
    );
    expect(
      () => fixture.root.resolvePublicationBoundaries(before, desired),
      returnsNormally,
    );
  });

  for (final platform in [1, 2]) {
    test('descendant text scale remeasures retained title on $platform', () {
      const bar = AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,

          children: [Text('Robin Oak'), Text('Online')],
        ),
      );
      final fixture = _Fixture(bar, platform: platform);
      fixture.measurement.scaleAware = true;
      fixture.bounds(width: 72, height: 40);
      final before = fixture.hosted;
      expect(
        before.properties['hostedPreferredWidth'],
        const NativeValue.double(72),
      );

      fixture.textScale = 1.6;
      fixture.update(bar);

      final after = fixture.hosted;
      expect(after.id, before.id);
      expect(after.children, before.children);
      expect(
        after.properties['hostedPreferredWidth'],
        const NativeValue.double(115.2),
      );
      expect(
        after.properties['hostedPreferredHeight'],
        const NativeValue.double(32),
      );

      fixture.textScale = 1;
      fixture.update(bar);

      expect(fixture.hosted.id, before.id);
      expect(fixture.hosted.children, before.children);
      expect(
        fixture.hosted.properties['hostedPreferredWidth'],
        const NativeValue.double(72),
      );
      expect(
        fixture.hosted.properties['hostedPreferredHeight'],
        const NativeValue.double(20),
      );
    });
  }

  for (final platform in [2]) {
    test(
      'explicit nested icons retain native identity on platform $platform',
      () {
        final fixture = _Fixture(
          AppBar(
            actions: [
              IconButton(
                tooltip: 'Call options',
                onPressed: () {},

                icon: const _CallIconContent(color: Colors.black),
              ),
            ],
          ),
          platform: platform,
        );
        fixture.bounds(width: 34, height: 26);
        final before = fixture.engine.committedSnapshot;
        final button = before.nodes.values.singleWhere(
          (node) => node.viewType.value == 'AppBarIconButton',
        );
        final icons = before.nodes.values
            .where(
              (node) => node.properties.containsKey(
                platform == 1 ? 'systemSymbol' : 'fontGlyph',
              ),
            )
            .map((node) => node.id)
            .toSet();
        expect(icons, hasLength(2));

        fixture.direction = TextDirection.rtl;
        fixture.textScale = 1.6;
        fixture.update(
          const AppBar(
            actions: [
              IconButton(
                tooltip: 'Call options',
                onPressed: null,
                isSelected: true,

                icon: _CallIconContent(color: Colors.white),
                selectedIcon: _CallIconContent(color: Colors.white),
              ),
            ],
          ),
        );
        final after = fixture.engine.committedSnapshot;
        expect(after.nodes.keys, containsAll(icons));
        expect(after[button.id], isNotNull);
        for (final id in icons) {
          expect(after[id]!.eventTypes, isEmpty);
          expect(
            after[id]!.properties['semanticsLabel'],
            const NativeValue.string(''),
          );
          expect(
            after[id]!.properties['textColor'],
            NativeValue.color(Colors.white.value),
          );
        }

        fixture.update(
          const AppBar(
            actions: [
              IconButton(
                tooltip: 'Call options',
                onPressed: null,

                icon: Icon.adaptive(
                  material: Icons.call_outlined,
                  sfSymbol: SFSymbols.phone,
                  size: 24,
                ),
              ),
            ],
          ),
        );
        expect(fixture.engine.committedSnapshot[button.id], isNotNull);
        expect(
          fixture.engine.committedSnapshot.nodes.keys.toSet().intersection(
            icons,
          ),
          isEmpty,
        );
      },
    );
  }

  test('nested icons still require explicit size and color', () {
    for (final icon in [
      const Icon(Icons.call_outlined, size: 24),
      const Icon(Icons.call_outlined, color: Colors.black),
    ]) {
      expect(
        () => _Fixture(
          AppBar(
            actions: [
              IconButton(
                tooltip: 'Call options',
                onPressed: () {},
                icon: SizedBox(width: 34, height: 26, child: icon),
              ),
            ],
          ),
        ),
        throwsUnsupportedError,
      );
    }
  });

  test('nested controls reject before obtaining a native offer', () {
    expect(
      () => _Fixture(
        AppBar(
          leading: SizedBox(
            child: TextButton(onPressed: () {}, child: const Text('Nested')),
          ),
        ),
      ),
      throwsUnsupportedError,
    );
  });
  test(
    'keyed actions reorder and reassemble without replacing State or roots',
    () {
      final fixture = _Fixture(
        const AppBar(
          actions: [
            IconButton(
              key: ValueKey('a'),
              tooltip: 'A',
              onPressed: null,
              icon: _Avatar(name: 'A'),
            ),
            IconButton(
              key: ValueKey('b'),
              tooltip: 'B',
              onPressed: null,
              icon: _Avatar(name: 'B'),
            ),
          ],
        ),
      );
      Map<String, NativeNodeId> identities() => {
        for (final node in fixture.engine.committedSnapshot.nodes.values)
          if (node.viewType.value == 'AppBarIconButton')
            node.properties['semanticsLabel']!.toString(): node.id,
      };
      final before = identities();
      fixture.update(
        const AppBar(
          actions: [
            IconButton(
              key: ValueKey('b'),
              tooltip: 'B',
              onPressed: null,
              icon: _Avatar(name: 'B2'),
            ),
            IconButton(
              key: ValueKey('a'),
              tooltip: 'A',
              onPressed: null,
              icon: _Avatar(name: 'A2'),
            ),
          ],
        ),
      );
      void reassemble(Element element) {
        element.markNeedsBuild();
        element.visitChildren(reassemble);
      }

      reassemble(fixture.root);
      fixture.engine.flush();
      expect(identities(), before);
      expect(_Avatar.mounts, 2);
      expect(_Avatar.disposals, 0);
    },
  );

  test('event byte fixture and malformed scalars validate before allocation', () {
    final fixture = _Fixture(const AppBar(leading: _Avatar(name: 'AB')));
    // LE: format 1, visible 1, serial 7, offer 200x48, allocation 32x32.
    const hex =
        '010000000100000007000000000000000000000000006940000000000000484000000000000040400000000000004040';
    final valid = Uint8List.fromList([
      for (var i = 0; i < hex.length; i += 2)
        int.parse(hex.substring(i, i + 2), radix: 16),
    ]);
    void dispatch(Uint8List bytes) => fixture.root.dispatchEvent(
      NativeEventDescriptor(
        nodeId: fixture.hosted.id,
        eventType: 'hostedBounds',
      ),
      bytes,
    );
    for (final offset in [0, 4, 8, 16, 24, 32, 40]) {
      final bytes = Uint8List.fromList(valid);
      final data = ByteData.sublistView(bytes);
      if (offset == 0) {
        data.setUint32(offset, 2, Endian.little);
      } else if (offset == 4) {
        data.setUint32(offset, 3, Endian.little);
      } else if (offset == 8) {
        data.setUint64(offset, 0, Endian.little);
      } else {
        data.setFloat64(offset, double.nan, Endian.little);
      }
      expect(() => dispatch(bytes), throwsArgumentError);
      expect(fixture.hosted.frame.size, Size.zero);
    }
    dispatch(valid);
    fixture.engine.flush();
    expect(fixture.hosted.frame.size, const Size(32, 32));
  });

  test(
    'rejects inactive foreground requests before any native publication',
    () {
      for (final style in [
        IconButton.styleFrom(disabledForegroundColor: const Color(0xFFFF0000)),
        ButtonStyle(
          iconColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? const Color(0xFFFF0000)
                : null,
          ),
        ),
        const ButtonStyle(
          textStyle: WidgetStatePropertyAll(
            TextStyle(color: Color(0xFFFF0000)),
          ),
        ),
      ]) {
        expect(
          () => _Fixture(
            AppBar(
              actions: [
                IconButton(
                  tooltip: 'Profile',
                  onPressed: () {},
                  style: style,
                  icon: const _Avatar(name: 'AB'),
                ),
              ],
            ),
          ),
          throwsUnsupportedError,
        );
      }
    },
  );
}
