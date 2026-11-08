import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart' hide VoidCallback;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:test/test.dart';

const _context = ConfiguredButtonMeasurementContext(
  // Font-glyph projection; unchanged on Android (ADR-0038).
  nativeButtonTypographyVersion: 1,
  nativeButtonIconMetricsVersion: 1,
  platform: 2,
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
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) => [for (final request in requests) measure(request.text)];

  @override
  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) {
    requests.add(request);
    if (fail) throw StateError('independent query failure');
    // Fixed external fixture, including a larger-font observation.
    return MeasurementResult(
      size:
          (request.fontSize == 0 && request.textScaleFactor == 2) ||
              request.fontSize * request.textScaleFactor == 28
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
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: transport);
    root =
        NativeControlRoot(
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
    (node) => ['TextButton', 'UIButton'].contains(node.viewType.value),
  );

  MutationBatch update(Widget child) {
    final previous = engine.committedSnapshot;
    root.update(NativeControlRoot(measurementService: service, child: child));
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

class _Retained extends StatefulWidget {
  const _Retained({required this.title, this.callback});

  final Widget title;
  final VoidCallback? callback;

  @override
  State<_Retained> createState() => _RetainedState();
}

class _RetainedState extends State<_Retained> {
  @override
  Widget build(BuildContext context) => TextButton(
    key: const ValueKey('button'),
    onPressed: widget.callback,
    child: widget.title,
  );
}

const _styledContext = ConfiguredButtonMeasurementContext(
  platform: 1,
  mappingVersion: 2,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity: 'fixture',
);

class _LabelWrapper extends StatelessWidget {
  const _LabelWrapper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class _StatefulLabel extends StatefulWidget {
  const _StatefulLabel({super.key, required this.child});

  final Widget child;

  @override
  State<_StatefulLabel> createState() => _StatefulLabelState();
}

class _StatefulLabelState extends State<_StatefulLabel> {
  int count = 0;

  void change() => setState(() => count++);

  @override
  Widget build(BuildContext context) =>
      count == 0 ? widget.child : Text('Changed $count');
}

class _StyledFixtureWidget extends StatelessWidget {
  const _StyledFixtureWidget({
    this.style,
    this.childStyle,
    this.component,
    this.statesController,
  });

  final ButtonStyle? style;
  final TextStyle? childStyle;
  final ButtonStyle? component;
  final WidgetStatesController? statesController;

  @override
  Widget build(BuildContext context) => TextButtonTheme(
    data: TextButtonThemeData(style: component),
    child: TextButton(
      onPressed: () {},
      statesController: statesController,
      style: style,
      child: Text('Save', style: childStyle),
    ),
  );
}

enum _NaturalLayout { row, column, center, finite, scroll }

class _NaturalFixture extends StatelessWidget {
  const _NaturalFixture(this.layout);

  final _NaturalLayout layout;

  @override
  Widget build(BuildContext context) {
    const button = TextButton(onPressed: null, child: Text('Save'));
    return switch (layout) {
      _NaturalLayout.row => const Row(
        mainAxisSize: MainAxisSize.min,
        children: [button],
      ),
      _NaturalLayout.column => const Column(
        mainAxisSize: MainAxisSize.min,
        children: [button],
      ),
      _NaturalLayout.center => const Center(child: button),
      _NaturalLayout.finite => const ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 200, maxHeight: 100),
        child: button,
      ),
      _NaturalLayout.scroll => ListView(
        children: [
          const Column(mainAxisSize: MainAxisSize.min, children: [button]),
        ],
      ),
    };
  }
}

class _CallbackUpdatePage extends StatefulWidget {
  const _CallbackUpdatePage({required this.textButton});

  final bool textButton;

  @override
  State<_CallbackUpdatePage> createState() => _CallbackUpdatePageState();
}

class _CallbackUpdatePageState extends State<_CallbackUpdatePage> {
  int saves = 0;
  String label = 'Save';
  bool enabled = true;
  bool red = false;
  bool latestCallback = false;
  bool visible = true;
  int originalCalls = 0;
  int latestCalls = 0;

  void change(void Function() update) => setState(update);

  void save() => setState(() {
    originalCalls++;
    saves++;
  });

  void latestSave() => setState(() {
    latestCalls++;
    saves++;
  });

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text('Saved $saves times'),
      if (visible)
        if (widget.textButton)
          TextButton(
            key: const ValueKey('save'),
            onPressed: enabled ? (latestCallback ? latestSave : save) : null,
            style: red
                ? TextButton.styleFrom(foregroundColor: Colors.red)
                : null,
            child: Text(label),
          )
        else
          SizedBox(
            width: 160,
            height: 40,
            child: Button(
              key: const ValueKey('save'),
              label: label,
              onPressed: enabled ? (latestCallback ? latestSave : save) : null,
            ),
          ),
    ],
  );
}

class _ContentStyleButton extends StatelessWidget {
  const _ContentStyleButton({
    required this.withIcon,
    this.style,
    this.componentStyle,
    this.ios,
    this.childStyle,
    this.iconColor,
    this.onPressed,
  });

  final bool withIcon;
  final ButtonStyle? style;
  final ButtonStyle? componentStyle;
  final IOSButtonStyle? ios;
  final TextStyle? childStyle;
  final Color? iconColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final label = _StatefulLabel(
      key: const ValueKey('retained-label'),
      child: Text('Add', style: childStyle),
    );
    return TextButtonTheme(
      data: TextButtonThemeData(style: componentStyle),
      child: withIcon
          ? TextButton.icon(
              onPressed: onPressed,
              style: style,
              ios: ios,
              label: label,
              icon: Icon.adaptive(
                material: Icons.add,
                sfSymbol: SFSymbols.plus,
                color: iconColor,
              ),
            )
          : TextButton(
              onPressed: onPressed,
              style: style,
              ios: ios,
              child: label,
            ),
    );
  }
}

void main() {
  for (final withIcon in [false, true]) {
    test('iOS content precedence and retained clearing icon=$withIcon', () {
      const ios = IOSButtonStyle(
        appearance: IOSButtonAppearance.glass,
        controlSize: IOSControlSize.large,
      );
      const context = ConfiguredButtonMeasurementContext(
        platform: 1,
        mappingVersion: 9,
        osMajorVersion: 27,
        osMinorVersion: 0,
        osPatchVersion: 0,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'UIKit/27.0',
      );
      var oldCalls = 0;
      var currentCalls = 0;
      final fixture = _Fixture(
        _ContentStyleButton(
          withIcon: withIcon,
          ios: ios,
          onPressed: () => oldCalls++,
        ),
        context: context,
      );
      addTearDown(fixture.dispose);
      final identity = fixture.button.id;
      final state = fixture.elements.whereType<StatefulElement>().single.state;
      expect(
        fixture.button.properties['buttonFontSize'],
        const NativeValue.double(14),
      );

      fixture.update(
        _ContentStyleButton(
          withIcon: withIcon,
          ios: ios,
          onPressed: () => currentCalls++,
          style: TextButton.styleFrom(
            textStyle: const TextStyle(fontSize: 20),
            foregroundColor: Colors.red,
            padding: const EdgeInsets.all(99),
          ),
        ),
      );
      expect(fixture.service.requests.last.fontSize, 20);
      expect(
        fixture.button.properties['buttonFontSize'],
        const NativeValue.double(20),
      );
      expect(
        fixture.button.properties['textColor'],
        NativeValue.color(Colors.red.value),
      );
      if (withIcon) {
        expect(
          fixture.button.properties['buttonIconColor'],
          NativeValue.color(Colors.red.value),
        );
      }
      expect(
        fixture.service.requests.last.padding,
        EdgeInsets.zero,
        reason: 'C1 does not re-enable shared geometry',
      );

      fixture.update(
        _ContentStyleButton(
          withIcon: withIcon,
          ios: ios,
          onPressed: () => currentCalls++,
          style: TextButton.styleFrom(
            textStyle: const TextStyle(fontSize: 20),
            foregroundColor: Colors.red,
            iconColor: Colors.green,
          ),
          childStyle: const TextStyle(fontSize: 26, color: Color(0xff9c27b0)),
          iconColor: const Color(0xffff9800),
        ),
      );
      expect(fixture.service.requests.last.fontSize, 26);
      expect(
        fixture.button.properties['textColor'],
        NativeValue.color(const Color(0xff9c27b0).value),
      );
      if (withIcon) {
        expect(
          fixture.button.properties['buttonIconColor'],
          NativeValue.color(const Color(0xffff9800).value),
        );
      }

      fixture.update(
        _ContentStyleButton(
          withIcon: withIcon,
          ios: const IOSButtonStyle(
            appearance: IOSButtonAppearance.glass,
            foregroundColor: Colors.green,
          ),
          style: TextButton.styleFrom(
            textStyle: const TextStyle(fontSize: 20),
            foregroundColor: Colors.red,
            iconColor: const Color(0xffff9800),
          ),
          childStyle: const TextStyle(color: Color(0xff9c27b0)),
          iconColor: const Color(0xffff9800),
        ),
      );
      expect(fixture.service.requests.last.fontSize, 20);
      expect(
        fixture.button.properties['textColor'],
        NativeValue.color(Colors.green.value),
      );
      if (withIcon) {
        expect(
          fixture.button.properties['buttonIconColor'],
          NativeValue.color(Colors.green.value),
        );
      }
      expect(
        fixture.button.properties['enabled'],
        const NativeValue.bool(false),
      );

      fixture.update(
        _ContentStyleButton(
          withIcon: withIcon,
          ios: ios,
          componentStyle: TextButton.styleFrom(
            textStyle: const TextStyle(fontSize: 18),
            foregroundColor: const Color(0xff9c27b0),
            iconColor: Colors.green,
          ),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
          onPressed: () => currentCalls++,
        ),
      );
      expect(fixture.service.requests.last.fontSize, 18);
      expect(
        fixture.button.properties['textColor'],
        NativeValue.color(Colors.red.value),
      );
      if (withIcon) {
        expect(
          fixture.button.properties['buttonIconColor'],
          NativeValue.color(Colors.green.value),
        );
      }
      fixture.root.dispatchEvent(
        NativeEventDescriptor(nodeId: identity, eventType: 'onPressed'),
      );
      expect(oldCalls, 0);
      expect(currentCalls, 1);

      fixture.update(_ContentStyleButton(withIcon: withIcon, ios: ios));
      expect(fixture.button.properties['textColor'], isNull);
      if (withIcon) {
        expect(fixture.button.properties['buttonIconColor'], isNull);
        expect(fixture.service.requests.last.fontSize, 14);
        expect(fixture.button.id, identity);
        expect(
          fixture.elements.whereType<StatefulElement>().single.state,
          same(state),
        );
      }
      fixture.root.dispatchEvent(
        NativeEventDescriptor(nodeId: identity, eventType: 'onPressed'),
      );
      expect(currentCalls, 1);
    });
  }

  const contentContext = ConfiguredButtonMeasurementContext(
    // Font-glyph projection; unchanged on Android (ADR-0038).
    nativeButtonTypographyVersion: 1,
    nativeButtonIconMetricsVersion: 1,
    platform: 2,
    mappingVersion: 3,
    metricContextSerial: 7,
    density: 2,
    locale: 'en',
    resourceIdentity: 'fixture/fonts/sha256',
  );

  test(
    'Android hosted icon intent survives explicit size, scaling and clear',
    () {
      final fixture = _Fixture(
        TextButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.add),
          label: const Text('Save'),
        ),
      );
      try {
        final id = fixture.button.id;
        for (final size in <double?>[null, 30, 36, null]) {
          fixture.update(
            TextButton.icon(
              onPressed: () {},
              style: TextButton.styleFrom(iconSize: size),
              icon: const Icon(Icons.add),
              label: const Text('Save'),
            ),
          );
          final request = fixture.service.requests.last;
          expect(request.iconSize, size);
          expect(request.iconGap, isNull);
          expect(request.iconMetricsVersion, 1);
          expect(
            fixture.button.properties['buttonIconSize'],
            NativeValue.double(size ?? -1),
          );
          expect(
            fixture.button.properties['buttonIconGap'],
            const NativeValue.double(-1),
          );
          expect(fixture.button.id, id);
        }
        fixture.update(
          MediaQuery(
            data: const MediaQueryData(textScaleFactor: 2),
            child: TextButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.add, applyTextScaling: true),
              label: const Text('Save'),
            ),
          ),
        );
        expect(fixture.service.requests.last.iconSize, isNull);
        expect(fixture.service.requests.last.iconSizeScale, 2);
        fixture.update(
          MediaQuery(
            data: const MediaQueryData(textScaleFactor: 2),
            child: TextButton.icon(
              onPressed: () {},
              style: TextButton.styleFrom(iconSize: 40),
              icon: const Icon(Icons.add, size: 30, applyTextScaling: true),
              label: const Text('Save'),
            ),
          ),
        );
        expect(fixture.service.requests.last.iconSize, 60);
        expect(fixture.service.requests.last.iconSizeScale, 1);
      } finally {
        fixture.dispose();
      }
    },
  );

  test(
    'every icon constructor keeps native metrics while text-only constructors stay v13',
    () {
      final buttons = <Widget>[
        TextButton.icon(
          onPressed: () {},
          icon: const Icon(Icons.add),
          label: const Text('Save'),
        ),
        IconButton(onPressed: () {}, icon: const Icon(Icons.add)),
        IconButton.filled(onPressed: () {}, icon: const Icon(Icons.add)),
        IconButton.filledTonal(onPressed: () {}, icon: const Icon(Icons.add)),
        IconButton.outlined(onPressed: () {}, icon: const Icon(Icons.add)),
      ];
      for (final button in buttons) {
        final fixture = _Fixture(button);
        try {
          expect(fixture.service.requests.last.iconSize, isNull);
          expect(fixture.service.requests.last.iconGap, isNull);
          expect(fixture.service.requests.last.iconMetricsVersion, 1);
        } finally {
          fixture.dispose();
        }
      }
      for (final button in <Widget>[
        TextButton(onPressed: () {}, child: const Text('Save')),
        const SizedBox(
          width: 100,
          height: 40,
          child: Button(label: 'Save', onPressed: null),
        ),
      ]) {
        final fixture = _Fixture(button);
        try {
          // Generic Button's explicit tight geometry needs no intrinsic query.
          expect(
            fixture.service.requests.every((r) => r.iconMetricsVersion == 0),
            isTrue,
          );
          expect(
            fixture.button.properties.containsKey('buttonIconMetricsVersion'),
            isFalse,
          );
        } finally {
          fixture.dispose();
        }
      }
    },
  );

  test(
    'Android omitted typography survives measurement, updates and clearing',
    () {
      final fixture = _Fixture(
        TextButton(onPressed: () {}, child: const Text('Save')),
      );
      try {
        final id = fixture.button.id;
        for (final weight in [null, FontWeight.w400, FontWeight.w700, null]) {
          fixture.update(
            TextButton(
              onPressed: () {},
              style: TextButton.styleFrom(
                textStyle: TextStyle(fontWeight: weight),
              ),
              child: const Text('Save'),
            ),
          );
          final request = fixture.service.requests.last;
          expect(request.typographyVersion, 1);
          expect(request.fontSize, 0);
          expect(request.fontWeight, weight);
          expect(request.fontStyle, isNull);
          expect(fixture.button.id, id);
          expect(
            fixture.button.properties['buttonTypographyVersion'],
            const NativeIntValue(1),
          );
          expect(
            fixture.button.properties['buttonFontWeight'],
            NativeIntValue(weight?.value ?? 0),
          );
        }
        fixture.update(
          TextButton(
            onPressed: () {},
            child: const Text('Save', style: TextStyle(fontSize: 19)),
          ),
        );
        expect(fixture.service.requests.last.fontSize, 19);
        expect(fixture.service.requests.last.fontWeight, isNull);
        expect(fixture.service.requests.last.fontStyle, isNull);
      } finally {
        fixture.dispose();
      }
    },
  );

  test(
    'Android native-default typography fails explicitly on an older host',
    () {
      expect(
        () => _Fixture(
          TextButton(onPressed: () {}, child: const Text('Save')),
          context: const ConfiguredButtonMeasurementContext(
            platform: 2,
            mappingVersion: 3,
            metricContextSerial: 7,
            density: 2,
            locale: 'en',
            resourceIdentity: 'legacy',
          ),
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            contains('typography'),
          ),
        ),
      );
    },
  );

  group('native title/image H4', () {
    test('pinned density arithmetic and allocated padded target deviation', () {
      const limits = BoxConstraints(
        minWidth: 20,
        maxWidth: 100,
        minHeight: 10,
        maxHeight: 60,
      );
      expect(VisualDensity.compact.baseSizeAdjustment, const Offset(-8, -8));
      expect(
        VisualDensity.compact.effectiveConstraints(limits),
        const BoxConstraints(
          minWidth: 12,
          maxWidth: 100,
          minHeight: 2,
          maxHeight: 60,
        ),
      );
      for (final padded in [false, true]) {
        final fixture = _Fixture(
          TextButton(
            onPressed: null,
            style: TextButton.styleFrom(
              fixedSize: const Size(24, 24),
              visualDensity: VisualDensity.compact,
              tapTargetSize: padded
                  ? MaterialTapTargetSize.padded
                  : MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Text('Save'),
          ),
          context: contentContext,
        );
        try {
          expect(
            fixture.button.frame.size,
            padded ? const Size(40, 40) : const Size(24, 24),
          );
        } finally {
          fixture.dispose();
        }
      }
    });

    for (final scale in [1.0, 1.5, 2.0]) {
      test('native-owned icon metrics at local scale $scale', () {
        final fixture = _Fixture(
          MediaQuery(
            data: MediaQueryData(textScaleFactor: scale),
            child: TextButton.icon(
              onPressed: null,
              icon: const Icon(Icons.save),
              label: const Text('Save'),
            ),
          ),
          context: contentContext,
        );
        addTearDown(fixture.dispose);
        expect(fixture.service.requests.last.iconGap, isNull);
        expect(fixture.service.requests.last.iconSize, isNull);
        expect(fixture.service.requests.last.iconSizeScale, 1);
        expect(
          fixture.button.properties['buttonIconMetricsVersion'],
          const NativeValue.int(1),
        );
      });
    }

    test('explicit text size preserves native-owned icon gap', () {
      final fixture = _Fixture(
        TextButton.icon(
          onPressed: null,
          style: TextButton.styleFrom(textStyle: const TextStyle(fontSize: 18)),
          icon: const Icon(Icons.save),
          label: const Text('Save'),
        ),
        context: contentContext,
      );
      addTearDown(fixture.dispose);
      expect(fixture.service.requests.last.iconGap, isNull);
    });

    test('rich title preserves native runs without child native views', () {
      final fixture = _Fixture(
        const TextButton(
          onPressed: null,
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: 'Save ', style: TextStyle(fontSize: 18)),
                TextSpan(
                  text: 'document',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
              ],
            ),
          ),
        ),
        context: contentContext,
      );
      addTearDown(fixture.dispose);
      final request = fixture.service.requests.last;
      expect(request.title, 'Save document');
      expect(request.titleMode, 1);
      expect(
        request.spans.map(
          (run) => [run.start, run.end, run.fontSize, run.fontWeight],
        ),
        [
          [0, 5, 18.0, null],
          [5, 13, 22.0, FontWeight.bold],
        ],
      );
      expect(
        fixture.button.properties['buttonAttributedTitle'],
        isA<NativeAttributedTextValue>(),
      );
      expect(
        fixture.engine.committedSnapshot.nodes.values.where(
          (n) => n.viewType.value == 'UILabel',
        ),
        isEmpty,
      );
    });

    for (final direction in TextDirection.values) {
      for (final alignment in IconAlignment.values) {
        test('real glyph image ${direction.name}/${alignment.name}', () {
          final fixture = _Fixture(
            Directionality(
              textDirection: direction,
              child: TextButton.icon(
                key: const ValueKey('icon-button'),
                onPressed: () {},
                iconAlignment: alignment,
                icon: const _LabelWrapper(
                  child: Icon(Icons.arrow_back, size: 30, color: Colors.red),
                ),
                label: const _LabelWrapper(child: Text('Back')),
              ),
            ),
            context: contentContext,
          );
          addTearDown(fixture.dispose);
          final request = fixture.service.requests.last;
          expect(request.iconTag, 1);
          expect(request.iconCodePoint, 0xe092);
          expect(
            request.iconSelector,
            '["natively_widgets","MaterialIcons",400,"normal"]',
          );
          expect(request.iconSize, 30);
          expect(request.iconGap, isNull);
          expect(request.iconPlacement, alignment.index);
          expect(request.iconMirror, direction == TextDirection.rtl);
          expect(
            fixture.button.properties['buttonIconColor'],
            const NativeValue.color(0xffff0000),
          );
          expect(
            fixture.engine.committedSnapshot.nodes.values.where(
              (n) => n.viewType.value == 'UILabel',
            ),
            isEmpty,
          );
        });
      }
    }

    test('icon/rich clearing and callback-only update retain identity', () {
      final fixture = _Fixture(
        TextButton.icon(
          key: const ValueKey('retained'),
          onPressed: () {},
          icon: const Icon(Icons.save),
          label: const Text.rich(
            TextSpan(
              text: 'Save',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
        context: contentContext,
      );
      addTearDown(fixture.dispose);
      final id = fixture.button.id;
      final element = fixture.elements.singleWhere(
        (e) => e.widget.key == const ValueKey('retained'),
      );
      final unchanged = fixture.update(
        TextButton.icon(
          key: const ValueKey('retained'),
          onPressed: () {},
          icon: const Icon(Icons.save),
          label: const Text.rich(
            TextSpan(
              text: 'Save',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ),
      );
      expect(unchanged.mutations.whereType<SetPropertyMutation>(), isEmpty);
      final cleared = fixture.update(
        const TextButton(
          key: ValueKey('retained'),
          onPressed: null,
          child: Text('Saved'),
        ),
      );
      expect(fixture.button.id, id);
      expect(
        fixture.elements.singleWhere(
          (e) => e.widget.key == const ValueKey('retained'),
        ),
        same(element),
      );
      expect(
        fixture.button.properties.containsKey('buttonAttributedTitle'),
        isFalse,
      );
      expect(fixture.button.properties.containsKey('buttonIconTag'), isFalse);
      expect(cleared.mutations.whereType<CreateNodeMutation>(), isEmpty);
      expect(cleared.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      expect(
        fixture.button.properties['title'],
        const NativeValue.string('Saved'),
      );
    });

    for (final icon in [
      null,
      const Icon(null),
      const Icon(Icons.save, size: 0),
    ]) {
      test('nullable/empty icon ${icon?.icon?.codePoint}/${icon?.size}', () {
        final fixture = _Fixture(
          TextButton.icon(
            onPressed: null,
            icon: icon,
            label: const Text('Save'),
          ),
          context: contentContext,
        );
        addTearDown(fixture.dispose);
        expect(fixture.service.requests.last.iconTag, icon == null ? 0 : 2);
        expect(
          fixture.service.requests.last.iconSize,
          icon == null || icon.size == 0 ? 0 : null,
        );
      });
    }

    test(
      'local styling wins over component theme and child wins for icon colour',
      () {
        final fixture = _Fixture(
          TextButtonTheme(
            data: TextButtonThemeData(
              style: TextButton.styleFrom(
                iconAlignment: IconAlignment.end,
                iconColor: Colors.red,
                iconSize: 40,
              ),
            ),
            child: TextButton.icon(
              onPressed: null,
              style: TextButton.styleFrom(
                iconAlignment: IconAlignment.start,
                iconSize: 28,
              ),
              icon: const Icon(Icons.check, color: Colors.blue),
              label: const Text('Done'),
            ),
          ),
          context: contentContext,
        );
        addTearDown(fixture.dispose);
        expect(fixture.service.requests.last.iconSize, 28);
        expect(fixture.service.requests.last.iconPlacement, 0);
        expect(
          fixture.button.properties['buttonIconColor'],
          const NativeValue.color(0xff0000ff),
        );
      },
    );

    for (final shape in <OutlinedBorder>[
      const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(8)),
      ),
      const StadiumBorder(),
    ]) {
      test(
        'Android rejects explicit $shape in local and themed button styles',
        () {
          final style = ButtonStyle(shape: WidgetStatePropertyAll(shape));
          final buttons = <Widget>[
            TextButton(
              onPressed: null,
              style: style,
              child: const Text('Save'),
            ),
            TextButton.icon(
              onPressed: null,
              style: style,
              icon: const Icon(Icons.add),
              label: const Text('Add'),
            ),
            IconButton(
              onPressed: null,
              style: style,
              icon: const Icon(Icons.add),
            ),
            IconButton.filled(
              onPressed: null,
              style: style,
              icon: const Icon(Icons.add),
            ),
            IconButton.filledTonal(
              onPressed: null,
              style: style,
              icon: const Icon(Icons.add),
            ),
            IconButton.outlined(
              onPressed: null,
              style: style,
              icon: const Icon(Icons.add),
            ),
            TextButtonTheme(
              data: TextButtonThemeData(style: style),
              child: const TextButton(onPressed: null, child: Text('Save')),
            ),
            IconButtonTheme(
              data: IconButtonThemeData(style: style),
              child: const IconButton(onPressed: null, icon: Icon(Icons.add)),
            ),
          ];
          for (final button in buttons) {
            expect(
              () => _Fixture(button, context: contentContext),
              throwsA(
                isA<UnsupportedError>().having(
                  (error) => error.message,
                  'actionable shape policy',
                  contains('ButtonStyle.shape is not supported on Android'),
                ),
              ),
              reason: button.runtimeType.toString(),
            );
          }
        },
      );
    }

    test('Android stroke and color updates retain native shape ownership', () {
      final fixture = _Fixture(
        const TextButton(onPressed: null, child: Text('Save')),
        context: contentContext,
      );
      addTearDown(fixture.dispose);
      final id = fixture.button.id;
      for (var cycle = 0; cycle < 2; cycle++) {
        fixture.update(
          TextButton(
            onPressed: null,
            style: TextButton.styleFrom(
              backgroundColor: Colors.blue,
              side: const BorderSide(color: Colors.red, width: 2),
            ),
            child: const Text('Save'),
          ),
        );
        expect(fixture.button.id, id);
        expect(fixture.button.properties.containsKey('buttonShape'), isFalse);
        expect(
          fixture.button.properties.containsKey('buttonCornerRadius'),
          isFalse,
        );
        expect(
          fixture.button.properties['buttonBorderWidth'],
          const NativeValue.double(2),
        );
        fixture.update(const TextButton(onPressed: null, child: Text('Save')));
        expect(fixture.button.id, id);
        expect(fixture.button.properties.containsKey('buttonShape'), isFalse);
      }
    });

    test('native border shape clip semantic role and feedback properties', () {
      final fixture = _Fixture(
        TextButton(
          onPressed: null,
          clipBehavior: Clip.hardEdge,
          isSemanticButton: false,
          style: TextButton.styleFrom(
            side: const BorderSide(color: Colors.red, width: 2),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(8)),
            ),
            enableFeedback: false,
          ),
          child: const Text('Save'),
        ),
        context: _styledContext,
      );
      addTearDown(fixture.dispose);
      expect(
        fixture.button.properties['buttonBorderWidth'],
        const NativeValue.double(2),
      );
      expect(
        fixture.button.properties['buttonCornerRadius'],
        const NativeValue.double(8),
      );
      expect(
        fixture.button.properties['buttonClip'],
        const NativeValue.bool(true),
      );
      expect(
        fixture.button.properties['buttonSemanticRole'],
        const NativeValue.bool(false),
      );
      expect(
        fixture.button.properties['buttonEnableFeedback'],
        const NativeValue.bool(false),
      );
    });

    for (final unsupported in <Widget>[
      const Row(children: [Text('Save')]),
      const Column(children: [Text('Save')]),
      const Padding(padding: EdgeInsets.all(8), child: Text('Save')),
      const Stack(children: [Text('Save')]),
    ]) {
      test('reject arbitrary ${unsupported.runtimeType} in button', () {
        expect(
          () => _Fixture(
            TextButton(onPressed: null, child: unsupported),
            context: contentContext,
          ),
          throwsUnsupportedError,
        );
      });
    }

    test(
      'standalone Icon uses validated native glyph property and square layout',
      () {
        const icon = Icon(Icons.save, size: 20, color: Colors.red);
        expect(
          icon.properties['fontGlyph'],
          const NativeValue.string(
            r'["[\"natively_widgets\",\"MaterialIcons\",400,\"normal\"]",58704,20.0]',
          ),
        );
        expect(const Icon(null).properties.containsKey('fontGlyph'), isFalse);
        expect(
          () => const Icon(IconData(0xd800, fontFamily: 'Bad')).properties,
          throwsArgumentError,
        );
      },
    );
  });

  for (final textButton in [true, false]) {
    for (final platform in [1, 2]) {
      test(
        'button-family update contract ${textButton ? "TextButton" : "Button"} platform $platform',
        () {
          final fixture = _Fixture(
            _CallbackUpdatePage(textButton: textButton),
            context: ConfiguredButtonMeasurementContext(
              nativeButtonTypographyVersion: 1,
              nativeButtonIconMetricsVersion: 1,
              platform: platform,
              mappingVersion: platform == 2 ? 3 : 2,
              metricContextSerial: 7,
              density: 2,
              locale: 'en',
              resourceIdentity: 'fixture',
            ),
          );
          addTearDown(fixture.dispose);
          final state =
              fixture.elements.whereType<StatefulElement>().single.state
                  as _CallbackUpdatePageState;
          final element = fixture.elements.singleWhere(
            (e) => e.widget.key == const ValueKey('save'),
          );
          final projected = textButton
              ? fixture.elements.singleWhere(
                  (e) => e.widget is Text && (e.widget as Text).data == 'Save',
                )
              : null;
          final id = fixture.button.id;
          final frame = fixture.button.frame;
          final queries = fixture.service.requests.length;

          void retained() {
            expect(fixture.button.id, id);
            expect(
              fixture.elements.singleWhere(
                (e) => e.widget.key == const ValueKey('save'),
              ),
              same(element),
            );
            if (projected != null) {
              expect(fixture.elements, contains(same(projected)));
            }
          }

          List<SetPropertyMutation> properties(MutationBatch batch) => batch
              .mutations
              .whereType<SetPropertyMutation>()
              .where((m) => m.id == id)
              .toList();
          void untouched(MutationBatch batch) {
            retained();
            expect(properties(batch), isEmpty);
            expect(
              batch.mutations.whereType<SetFrameMutation>().where(
                (m) => m.id == id,
              ),
              isEmpty,
            );
            expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
            expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
            expect(fixture.button.frame, frame);
          }

          for (var i = 1; i <= 6; i++) {
            fixture.root.dispatchEvent(
              NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
            );
            untouched(fixture.engine.flush());
            expect(state.saves, i);
          }
          state.change(() {});
          untouched(fixture.engine.flush());
          expect(fixture.service.requests.length, queries);

          for (final label in ['Saved', 'Save', 'Saved', 'Save']) {
            state.change(() => state.label = label);
            final batch = fixture.engine.flush();
            retained();
            expect(properties(batch).map((m) => m.name), ['title']);
            expect(
              fixture.button.properties['title'],
              NativeValue.string(label),
            );
          }
          if (textButton) {
            fixture.root.dispatchEvent(
              NativeEventDescriptor(nodeId: id, eventType: 'buttonPressed'),
              Uint8List.fromList([1]),
            );
            untouched(fixture.engine.flush());
            state.change(() => state.red = true);
            final style = fixture.engine.flush();
            retained();
            expect(properties(style).map((m) => m.name).toSet(), {
              'textColor',
              'buttonResolvedForeground',
              if (platform == 2) 'buttonOverlay',
            });
            expect(properties(style).any((m) => m.name == 'title'), isFalse);
            expect(
              fixture.button.properties['textColor'],
              NativeValue.color(Colors.red.value),
            );

            fixture.root.dispatchEvent(
              NativeEventDescriptor(nodeId: id, eventType: 'buttonPressed'),
              Uint8List.fromList([0]),
            );
            fixture.engine.flush();
          }

          state.change(() => state.latestCallback = true);
          untouched(fixture.engine.flush());
          fixture.root.dispatchEvent(
            NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
          );
          untouched(fixture.engine.flush());
          expect(state.originalCalls, 6);
          expect(state.latestCalls, 1);

          for (final enabled in [false, true]) {
            state.change(() => state.enabled = enabled);
            final batch = fixture.engine.flush();
            retained();
            expect(properties(batch).map((m) => m.name).toSet(), {
              'enabled',
              if (textButton) 'textColor',
              if (textButton) 'buttonResolvedForeground',
            });
            fixture.root.dispatchEvent(
              NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
            );
            untouched(fixture.engine.flush());
            expect(state.latestCalls, enabled ? 2 : 1);
          }

          state.change(() => state.visible = false);
          final removed = fixture.engine.flush();
          expect(element.mounted, isFalse);
          expect(
            fixture.engine.committedSnapshot.nodes.containsKey(id),
            isFalse,
          );
          expect(
            removed.mutations.whereType<DeleteNodeMutation>().map((m) => m.id),
            contains(id),
          );
          fixture.root.dispatchEvent(
            NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
          );
          fixture.engine.flush();
          expect(state.latestCalls, 2);
        },
      );
    }
  }

  test('iOS omits foreground-derived overlays without losing style values', () {
    final states = WidgetStatesController({WidgetState.pressed});
    final fixture = _Fixture(
      TextButton(
        onPressed: () {},
        statesController: states,
        style: TextButton.styleFrom(
          foregroundColor: const Color(0xff6750a4),
          textStyle: const TextStyle(fontSize: 18),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        ),
        child: const Text('Save changes'),
      ),
      context: _styledContext,
    );
    addTearDown(fixture.dispose);
    addTearDown(states.dispose);

    expect(fixture.button.properties, isNot(contains('buttonOverlay')));
    expect(fixture.button.properties, isNot(contains('buttonBackground')));
    expect(
      fixture.button.properties['textColor'],
      const NativeValue.color(0xff6750a4),
    );
    expect(fixture.service.requests.single.fontSize, 18);
    expect(
      fixture.service.requests.single.padding,
      const EdgeInsets.fromLTRB(16, 10, 16, 10),
    );

    final identity = fixture.button.id;
    fixture.update(
      TextButton(
        onPressed: () {},
        statesController: states,
        style: TextButton.styleFrom(foregroundColor: Colors.red)
            .copyWith(
              textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 22)),
            )
            .merge(
              const ButtonStyle(
                padding: WidgetStatePropertyAll(EdgeInsets.all(10)),
              ),
            ),
        child: const Text('Save changes'),
      ),
    );
    expect(fixture.button.id, identity);
    expect(fixture.button.properties, isNot(contains('buttonOverlay')));
    expect(
      fixture.button.properties['textColor'],
      NativeValue.color(Colors.red.value),
    );
  });

  test(
    'explicit widget and component overlays retain iOS precedence and clearing',
    () {
      final states = WidgetStatesController({WidgetState.pressed});
      final theme = const ButtonStyle(
        overlayColor: WidgetStatePropertyAll(Color(0x33112233)),
      );
      final fixture = _Fixture(
        _StyledFixtureWidget(
          statesController: states,
          component: theme,
          style: TextButton.styleFrom(foregroundColor: Colors.red),
        ),
        context: _styledContext,
      );
      addTearDown(fixture.dispose);
      addTearDown(states.dispose);

      expect(
        fixture.button.properties['buttonOverlay'],
        const NativeValue.color(0x33112233),
      );
      fixture.update(
        _StyledFixtureWidget(
          statesController: states,
          component: theme,
          style: TextButton.styleFrom(
            foregroundColor: Colors.red,
            overlayColor: const Color(0xff445566),
          ),
        ),
      );
      expect(
        fixture.button.properties['buttonOverlay'],
        const NativeValue.color(0x1a445566),
      );
      fixture.update(
        _StyledFixtureWidget(
          statesController: states,
          component: theme,
          style: TextButton.styleFrom(
            foregroundColor: Colors.red,
            overlayColor: const Color(0),
            backgroundColor: const Color(0xffabcdef),
          ),
        ),
      );
      expect(
        fixture.button.properties['buttonOverlay'],
        const NativeValue.color(0),
      );
      expect(
        fixture.button.properties['buttonBackground'],
        const NativeValue.color(0xffabcdef),
      );
      fixture.update(
        _StyledFixtureWidget(
          statesController: states,
          component:
              TextButton.styleFrom(
                foregroundColor: const Color(0xff6750a4),
              ).copyWith(
                textStyle: const WidgetStatePropertyAll(
                  TextStyle(fontSize: 18),
                ),
              ),
          style: TextButton.styleFrom(foregroundColor: Colors.red),
        ),
      );
      expect(fixture.button.properties, isNot(contains('buttonOverlay')));
      expect(fixture.button.properties, isNot(contains('buttonBackground')));
    },
  );

  test(
    'Android retains derived Material overlays and explicit override resolution',
    () {
      final states = WidgetStatesController({WidgetState.pressed});
      final style = TextButton.styleFrom(
        foregroundColor: const Color(0xff6750a4),
      );
      expect(
        style.overlayColor!.resolve(states.value),
        const Color(0x1a6750a4),
      );
      final fixture = _Fixture(
        TextButton(
          onPressed: () {},
          statesController: states,
          style: style,
          child: const Text('Save changes'),
        ),
        context: const ConfiguredButtonMeasurementContext(
          nativeButtonTypographyVersion: 1,
          nativeButtonIconMetricsVersion: 1,
          platform: 2,
          mappingVersion: 3,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'fixture',
        ),
      );
      addTearDown(fixture.dispose);
      addTearDown(states.dispose);
      expect(
        fixture.button.properties['buttonOverlay'],
        const NativeValue.color(0x1a6750a4),
      );
      states.update(WidgetState.pressed, false);
      states.update(WidgetState.hovered, true);
      fixture.engine.flush();
      expect(
        fixture.button.properties['buttonOverlay'],
        const NativeValue.color(0x146750a4),
      );
      states.update(WidgetState.hovered, false);
      states.update(WidgetState.focused, true);
      fixture.engine.flush();
      expect(
        fixture.button.properties['buttonOverlay'],
        const NativeValue.color(0x1a6750a4),
      );
      states.update(WidgetState.focused, false);
      fixture.engine.flush();
      expect(fixture.button.properties, isNot(contains('buttonOverlay')));

      states.update(WidgetState.pressed, true);
      fixture.update(
        TextButton(
          onPressed: () {},
          statesController: states,
          style: TextButton.styleFrom(
            foregroundColor: Colors.red,
            overlayColor: const Color(0xff445566),
          ),
          child: const Text('Save changes'),
        ),
      );
      expect(
        fixture.button.properties['buttonOverlay'],
        const NativeValue.color(0x1a445566),
      );
    },
  );

  test('lazy-list removal retires the retained configured control', () {
    final fixture = _Fixture(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          children: const [
            Text('Ready'),
            Center(
              key: ValueKey('action'),
              child: TextButton(onPressed: null, child: Text('Save')),
            ),
            SizedBox(height: 100),
          ],
        ),
      ),
      context: _styledContext,
    );
    addTearDown(fixture.dispose);
    final id = fixture.button.id;
    final batch = fixture.update(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ListView(
          children: const [Text('Removed'), SizedBox(height: 100)],
        ),
      ),
    );
    expect(fixture.engine.committedSnapshot.nodes.containsKey(id), isFalse);
    expect(
      batch.mutations.whereType<DeleteNodeMutation>().map((m) => m.id),
      contains(id),
    );
  });

  for (final layout in _NaturalLayout.values) {
    test('oracle structural counterpart: unsized ${layout.name}', () {
      final fixture = _Fixture(
        Directionality(
          textDirection: TextDirection.ltr,
          child: _NaturalFixture(layout),
        ),
        context: _styledContext,
      );
      addTearDown(fixture.dispose);
      expect(fixture.button.frame.width, greaterThan(0));
      expect(fixture.button.frame.height, greaterThan(0));
      expect(
        fixture.button.frame.width.isFinite &&
            fixture.button.frame.height.isFinite,
        isTrue,
      );
      expect(fixture.service.requests, isNotEmpty);
      expect(fixture.service.requests.last.title, 'Save');
      // This protects structural ownership. Independent native tests establish preferred fit.
      expect(fixture.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
    });
  }

  test(
    'component wrappers retain State and project the current terminal before publication',
    () {
      final fixture = _Fixture(
        TextButton(
          onPressed: () {},
          child: const _LabelWrapper(
            child: _StatefulLabel(key: ValueKey('state'), child: Text('Save')),
          ),
        ),
      );
      addTearDown(fixture.dispose);
      final wrapper = fixture.elements.whereType<StatefulElement>().single;
      final state = wrapper.state as _StatefulLabelState;
      final terminal = fixture.elements.singleWhere((e) => e.widget is Text);
      final id = fixture.button.id;
      state.change();
      fixture.engine.flush();
      expect(
        fixture.button.properties['title'],
        const NativeValue.string('Changed 1'),
      );
      expect(
        fixture.elements.singleWhere((e) => e.widget is Text),
        same(terminal),
      );
      fixture.update(
        TextButton(
          onPressed: null,
          style: TextButton.styleFrom(foregroundColor: const Color(0xff123456)),
          child: const _LabelWrapper(
            child: _StatefulLabel(key: ValueKey('state'), child: Text('Save')),
          ),
        ),
      );
      expect(
        fixture.elements.whereType<StatefulElement>().single.state,
        same(state),
      );
      expect(fixture.button.id, id);
      expect(
        fixture.engine.committedSnapshot.nodes.values.where(
          (n) => n.viewType.value == 'UILabel',
        ),
        isEmpty,
      );
      fixture.update(
        const TextButton(
          onPressed: null,
          child: _LabelWrapper(
            child: Text('Replacement', key: ValueKey('new')),
          ),
        ),
      );
      expect(state.mounted, isFalse);
      expect(terminal.mounted, isFalse);
      expect(fixture.button.id, id);
    },
  );

  test(
    'inherited wrapper updates const terminal and unrelated branch remains isolated',
    () {
      const label = Text('Save');
      final fixture = _Fixture(
        const TextButton(
          onPressed: null,
          child: MediaQuery(
            data: MediaQueryData(),
            child: _LabelWrapper(child: label),
          ),
        ),
      );
      addTearDown(fixture.dispose);
      final terminal = fixture.elements.singleWhere((e) => e.widget is Text);
      fixture.update(
        const TextButton(
          onPressed: null,
          child: MediaQuery(
            data: MediaQueryData(textScaleFactor: 2),
            child: _LabelWrapper(child: label),
          ),
        ),
      );
      expect(
        fixture.elements.singleWhere((e) => e.widget is Text),
        same(terminal),
      );
      expect(fixture.service.requests.last.textScaleFactor, 2);
      expect(fixture.service.requests.last.fontSize, 0);
      expect(fixture.button.id, isNotNull);
    },
  );

  test(
    'unsupported wrapped terminal aborts the batch and normal repair commits once',
    () {
      final fixture = _Fixture(
        const TextButton(
          onPressed: null,
          child: _LabelWrapper(child: Text('Save')),
        ),
      );
      addTearDown(fixture.dispose);
      final before = fixture.engine.committedSnapshot;
      final count = fixture.transport.batches.length;
      expect(
        () => fixture.update(
          const TextButton(
            onPressed: null,
            child: _LabelWrapper(
              child: Padding(padding: EdgeInsets.all(2), child: Text('Bad')),
            ),
          ),
        ),
        throwsUnsupportedError,
      );
      expect(fixture.engine.committedSnapshot, same(before));
      expect(fixture.transport.batches.length, count);
      fixture.update(
        const TextButton(
          onPressed: null,
          child: _LabelWrapper(child: Text('Repaired')),
        ),
      );
      expect(
        fixture.button.id,
        before.nodes.values
            .singleWhere((n) => n.viewType.value == 'TextButton')
            .id,
      );
      expect(
        fixture.button.properties['title'],
        const NativeValue.string('Repaired'),
      );
      expect(fixture.transport.batches.length, count + 1);
    },
  );

  test(
    'resolved nullable properties fall through independently and child style merges last',
    () {
      final inherited = TextButton.styleFrom(
        textStyle: const TextStyle(fontSize: 28, color: Color(0xff112233)),
        foregroundColor: const Color(0xff445566),
      );
      final fixture = _Fixture(_StyledFixtureWidget(component: inherited));
      addTearDown(fixture.dispose);
      expect(fixture.service.requests.last.fontSize, 28);
      expect(
        fixture.button.properties['textColor'],
        const NativeValue.color(0xff445566),
      );
      fixture.update(
        _StyledFixtureWidget(
          component: inherited,
          style: const ButtonStyle(
            textStyle: WidgetStatePropertyAll(
              TextStyle(fontWeight: FontWeight.w700),
            ),
            foregroundColor: WidgetStatePropertyAll(null),
          ),
          childStyle: const TextStyle(color: Color(0xff778899)),
        ),
      );
      expect(
        fixture.service.requests.last.fontSize,
        0,
      ); // Whole TextStyle property, not field-wise theme merge.
      expect(fixture.service.requests.last.fontWeight, FontWeight.w700);
      expect(
        fixture.button.properties['textColor'],
        const NativeValue.color(0xff778899),
      );
      fixture.update(_StyledFixtureWidget(component: inherited));
      expect(fixture.service.requests.last.fontSize, 28);
      expect(
        fixture.button.properties['textColor'],
        const NativeValue.color(0xff445566),
      );
    },
  );

  test(
    'styled padding and Dart min fixed max respect parent constraints and RTL once',
    () {
      final fixture = _Fixture(
        MediaQuery(
          data: const MediaQueryData(textScaleFactor: 2),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: TextButton(
              onPressed: null,
              style: TextButton.styleFrom(
                padding: const EdgeInsetsDirectional.fromSTEB(7, 3, 13, 5),
                minimumSize: const Size(100, 40),
                fixedSize: const Size(180, 70),
                maximumSize: const Size(160, 60),
                alignment: AlignmentDirectional.centerStart,
              ),
              child: const Text('Save'),
            ),
          ),
        ),
        context: _styledContext,
        constraints: const BoxConstraints(maxWidth: 120, maxHeight: 50),
      );
      addTearDown(fixture.dispose);
      final request = fixture.service.requests.single;
      expect(request.padding, const EdgeInsets.fromLTRB(13, 3, 7, 5));
      expect(request.paddingMode, 1);
      expect(request.textScaleFactor, 2);
      expect(
        [
          request.minWidth,
          request.maxWidth,
          request.minHeight,
          request.maxHeight,
        ],
        [120, 120, 50, 50],
      );
      expect(fixture.button.frame.width, 120);
      expect(fixture.button.frame.height, 50);
      expect(
        fixture.button.properties['buttonAlignment'],
        const NativeValue.int(2),
      );
    },
  );

  test(
    'native state and caller controller/focus replacement preserve ownership',
    () {
      final first = WidgetStatesController();
      final second = WidgetStatesController();
      final firstFocus = FocusNode();
      final secondFocus = FocusNode();
      var focusCalls = 0;
      final fixture = _Fixture(
        TextButton(
          onPressed: null,
          onLongPress: () {},
          statesController: first,
          focusNode: firstFocus,
          onFocusChange: (_) => focusCalls++,
          style: const ButtonStyle(
            foregroundColor: WidgetStatePropertyAll(Color(0xff123456)),
          ),
          child: const Text('Save'),
        ),
      );
      final id = fixture.button.id;
      expect(
        fixture.button.properties['enabled'],
        const NativeValue.bool(true),
      );
      expect(
        fixture.button.eventTypes,
        containsAll([
          'onLongPress',
          'buttonPressed',
          'buttonHover',
          'buttonFocus',
        ]),
      );
      void event(String name, bool value) => fixture.root.dispatchEvent(
        NativeEventDescriptor(nodeId: id, eventType: name),
        Uint8List.fromList([value ? 1 : 0]),
      );
      event('buttonPressed', true);
      event('buttonFocus', true);
      fixture.engine.flush();
      expect(
        first.value,
        containsAll([WidgetState.pressed, WidgetState.focused]),
      );
      expect(firstFocus.hasFocus, isTrue);
      expect(focusCalls, 1);
      fixture.update(
        TextButton(
          onPressed: () {},
          statesController: second,
          focusNode: secondFocus,
          child: const Text('Save'),
        ),
      );
      expect(
        second.value,
        containsAll([WidgetState.pressed, WidgetState.focused]),
      );
      expect(firstFocus.hasFocus, isFalse);
      expect(
        secondFocus.hasFocus,
        isTrue,
      ); // A prior actual native focus report, not a controller request.
      first.update(WidgetState.error, true);
      expect(fixture.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
      secondFocus.requestFocus();
      fixture.engine.flush();
      expect(
        fixture.button.properties['buttonFocusTarget'],
        const NativeValue.bool(true),
      );
      event('buttonFocus', false);
      event('buttonPressed', false);
      fixture.engine.flush();
      expect(secondFocus.hasFocus, isFalse);
      second.update(WidgetState.focused, true);
      expect(
        secondFocus.hasFocus,
        isFalse,
      ); // Style state never manufactures native focus.
      fixture.dispose();
      expect(secondFocus.hasFocus, isFalse);
      first.update(WidgetState.selected, true);
      second.update(WidgetState.selected, true);
      firstFocus.requestFocus();
      secondFocus.requestFocus();
      first.dispose();
      second.dispose();
      firstFocus.dispose();
      secondFocus.dispose();
    },
  );

  test(
    'oracle counterpart: fixed size clamps to style bounds before parent bounds',
    () {
      final fixture = _Fixture(
        TextButton(
          onPressed: () {},
          style: TextButton.styleFrom(
            minimumSize: const Size(90, 30),
            maximumSize: const Size(110, 40),
            fixedSize: const Size(120, 44),
          ),
          child: const Text('Save'),
        ),
        context: _styledContext,
      );
      addTearDown(fixture.dispose);
      expect(fixture.button.frame.width, 110);
      expect(fixture.button.frame.height, 40);
      final id = fixture.button.id;

      fixture.owner.stageRootConstraints(
        BoxConstraints.tight(const Size(70, 20)),
      );
      fixture.engine.flush();
      expect(fixture.button.frame.width, 70);
      expect(fixture.button.frame.height, 20);
      expect(fixture.button.id, id);
    },
  );

  test(
    'oracle counterpart: const button tracks application theme fallback and clearing',
    () {
      const content = TextButton(onPressed: null, child: Text('Save'));
      const initial = ThemeData(
        brightness: Brightness.light,
        textButtonTheme: TextButtonThemeData(
          style: ButtonStyle(
            foregroundColor: WidgetStatePropertyAll(Color(0xff008000)),
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 18)),
          ),
        ),
      );
      final fixture = _Fixture(
        const Theme(data: initial, child: content),
        context: _styledContext,
      );
      addTearDown(fixture.dispose);
      final button = fixture.elements.singleWhere(
        (e) => e.widget is TextButton,
      );
      final id = fixture.button.id;
      expect(
        fixture.button.properties['textColor'],
        const NativeValue.color(0xff008000),
      );
      expect(fixture.service.requests.last.fontSize, 18);

      fixture.update(
        Theme(
          data: initial.copyWith(
            textButtonTheme: const TextButtonThemeData(
              style: ButtonStyle(
                foregroundColor: WidgetStatePropertyAll(Color(0xff808080)),
                textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 28)),
              ),
            ),
          ),
          child: content,
        ),
      );
      expect(
        fixture.button.properties['textColor'],
        const NativeValue.color(0xff808080),
      );
      expect(fixture.service.requests.last.fontSize, 28);

      fixture.update(
        const Theme(
          data: ThemeData(brightness: Brightness.light),
          child: content,
        ),
      );
      expect(fixture.button.properties.containsKey('textColor'), isFalse);
      expect(fixture.service.requests.last.fontSize, 14);
      expect(
        fixture.elements.singleWhere((e) => e.widget is TextButton),
        same(button),
      );
      expect(fixture.button.id, id);
    },
  );

  test(
    'standalone Text and generic Button retain their independent physical roles',
    () {
      final fixture = _Fixture(
        const Column(
          children: [
            Text('Standalone', key: ValueKey('standalone')),
            SizedBox(
              width: 100,
              height: 30,
              child: Button(label: 'Generic', onPressed: null),
            ),
            TextButton(
              key: ValueKey('configured'),
              onPressed: null,
              child: Text('Projected'),
            ),
          ],
        ),
      );
      addTearDown(fixture.dispose);
      final nodes = fixture.engine.committedSnapshot.nodes.values;
      expect(
        nodes.where((n) => n.viewType.value == 'NativeParagraph'),
        hasLength(1),
      );
      expect(nodes.where((n) => n.viewType.value == 'UIButton'), hasLength(1));
      expect(
        nodes.where((n) => n.viewType.value == 'TextButton'),
        hasLength(1),
      );
      final standalone = fixture.elements.singleWhere(
        (e) => e.widget is Text && (e.widget as Text).data == 'Standalone',
      );
      expect(standalone, isA<LayoutElement>());
      expect(standalone, isA<NativeHostElement>());
    },
  );

  test('equal payload key replacement replaces only the logical Text', () {
    final fixture = _Fixture(
      const _Retained(title: Text('Save', key: ValueKey('a'))),
    );
    addTearDown(fixture.dispose);
    final projected = fixture.elements.singleWhere((e) => e.widget is Text);
    final id = fixture.button.id;
    final count = fixture.service.requests.length;
    final batch = fixture.update(
      const _Retained(title: Text('Save', key: ValueKey('b'))),
    );
    expect(projected.mounted, isFalse);
    expect(
      fixture.elements.singleWhere((e) => e.widget is Text),
      isNot(same(projected)),
    );
    expect(fixture.button.id, id);
    expect(batch.isEmpty, isTrue);
    expect(fixture.service.requests.length, count);
  });

  test(
    'invalid inherited scale aborts publication and a valid retry retains identity',
    () {
      const content = _Retained(title: Text('Save'));
      final fixture = _Fixture(
        const MediaQuery(data: MediaQueryData(), child: content),
      );
      addTearDown(fixture.dispose);
      final before = fixture.engine.committedSnapshot;
      final count = fixture.transport.batches.length;
      expect(
        () => fixture.update(
          const MediaQuery(
            data: MediaQueryData(textScaleFactor: 0),
            child: content,
          ),
        ),
        throwsStateError,
      );
      expect(fixture.engine.committedSnapshot, same(before));
      expect(fixture.transport.batches.length, count);
      fixture.update(
        const MediaQuery(
          data: MediaQueryData(textScaleFactor: 2),
          child: content,
        ),
      );
      expect(
        fixture.button.id,
        before.nodes.values
            .singleWhere((n) => n.viewType.value == 'TextButton')
            .id,
      );
      expect(
        fixture.button.properties['buttonTextScale'],
        const NativeValue.double(2),
      );
      expect(fixture.transport.batches.length, count + 1);
    },
  );

  test(
    'native retirement lease freezes configured content during context changes',
    () {
      final fixture = _Fixture(const _Retained(title: Text('Leased')));
      addTearDown(fixture.dispose);
      final buttonElement = fixture.elements.singleWhere(
        (e) => e.widget is TextButton,
      );
      final before = fixture.button;
      fixture.root.acknowledgePendingMutations(
        snapshot: fixture.engine.committedSnapshot,
      );
      fixture.root.retainNativeBranch(
        buttonElement,
        navigatorId: before.id,
        hasUnreleasedTransaction: () => true,
      );
      fixture.root.updateMeasurementContext(
        const ConfiguredButtonMeasurementContext(
          platform: 1,
          mappingVersion: 1,
          metricContextSerial: 8,
          density: 2,
          locale: 'fr',
          resourceIdentity: 'new',
        ),
      );
      fixture.engine.flush();
      expect(fixture.engine.committedSnapshot[before.id], before);
      expect(fixture.service.requests, hasLength(1));
      fixture.root.releaseNativeBranch(buttonElement);
      fixture.engine.flush();
      expect(fixture.engine.committedSnapshot[before.id], isNull);
      expect(buttonElement.mounted, isFalse);
    },
  );

  test(
    'actual projected Text has logical identity and one physical button',
    () {
      const title = Text(
        'Save',
        key: ValueKey('title'),
        semanticsLabel: 'Save changes',
      );
      final fixture = _Fixture(const _Retained(title: title));
      addTearDown(fixture.dispose);
      final projected = fixture.elements.singleWhere(
        (e) => identical(e.widget, title),
      );
      final state = fixture.elements.whereType<StatefulElement>().single.state;
      final buttonElement = fixture.elements.singleWhere(
        (e) => e.widget is TextButton,
      );
      final id = fixture.button.id;
      expect(projected, isNot(isA<LayoutElement>()));
      expect(projected, isNot(isA<NativeHostElement>()));
      expect(projected.parent, same(buttonElement));
      expect(fixture.engine.committedSnapshot.nodeCount, 2);
      expect(fixture.button.frame, const Rect.fromLTWH(0, 0, 82, 31));
      expect(fixture.button.children, isEmpty);
      expect(
        fixture.button.properties['semanticsLabel'],
        const NativeValue.string('Save changes'),
      );

      fixture.update(
        const _Retained(title: Text('Saved', key: ValueKey('title'))),
      );
      expect(fixture.button.id, id);
      expect(
        fixture.elements.whereType<StatefulElement>().single.state,
        same(state),
      );
      expect(
        fixture.elements.singleWhere((e) => e.widget is Text),
        same(projected),
      );
      expect((projected.widget as Text).data, 'Saved');
      fixture.update(
        const _Retained(title: Text('Replacement', key: ValueKey('new'))),
      );
      expect(projected.mounted, isFalse);
      expect(fixture.button.id, id);
      expect(
        fixture.button.properties['title'],
        const NativeValue.string('Replacement'),
      );
    },
  );

  test('const child local scale/direction resolves before parent commit', () {
    const title = Text('Save', textAlign: TextAlign.start);
    final fixture = _Fixture(
      const MediaQuery(
        data: MediaQueryData(textScaleFactor: 1),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: _Retained(title: title),
        ),
      ),
    );
    addTearDown(fixture.dispose);
    final projected = fixture.elements.singleWhere(
      (e) => identical(e.widget, title),
    );
    final before = fixture.transport.batches.length;
    fixture.update(
      const MediaQuery(
        data: MediaQueryData(textScaleFactor: 2),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: _Retained(title: title),
        ),
      ),
    );
    expect(
      fixture.elements.singleWhere((e) => identical(e.widget, title)),
      same(projected),
    );
    expect(
      fixture.button.properties['buttonFontSize'],
      const NativeValue.double(0),
    );
    expect(
      fixture.button.properties['buttonTextScale'],
      const NativeValue.double(2),
    );
    expect(
      fixture.button.properties['textDirection'],
      const NativeValue.int(0),
    );
    expect(
      fixture.button.properties['buttonAlignment'],
      const NativeValue.int(2),
    );
    expect(fixture.button.frame, const Rect.fromLTWH(0, 0, 134, 48));
    expect(fixture.transport.batches.length, before + 1);
    expect(fixture.engine.dirtyQueue.hasLiveScheduledWork, isFalse);
  });

  test(
    'foreground/semantics/callback changes do not remeasure retained control',
    () {
      var calls = 0;
      final fixture = _Fixture(
        _Retained(title: const Text('Save'), callback: () => calls++),
      );
      addTearDown(fixture.dispose);
      final id = fixture.button.id;
      final queries = fixture.service.requests.length;
      final batch = fixture.update(
        _Retained(
          title: const Text(
            'Save',
            style: TextStyle(color: Color(0xffff0000)),
            semanticsLabel: 'Save changes',
          ),
          callback: () => calls += 10,
        ),
      );
      expect(fixture.service.requests.length, queries);
      expect(batch.mutations.whereType<SetFrameMutation>(), isEmpty);
      expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
      fixture.root.dispatchEvent(
        NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
      );
      expect(calls, 10);
      final cleared = fixture.update(const _Retained(title: Text('Save')));
      expect(fixture.button.properties.containsKey('textColor'), isFalse);
      expect(
        cleared.mutations
            .whereType<SetPropertyMutation>()
            .where((m) => m.name == 'textColor')
            .single
            .value
            .isNull,
        isTrue,
      );
      fixture.root.dispatchEvent(
        NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
      );
      expect(calls, 10);
      expect(fixture.service.requests.length, queries);
    },
  );

  test('unrelated media aspect leaves projected/button work untouched', () {
    const content = _Retained(title: Text('Save'));
    final fixture = _Fixture(
      const MediaQuery(data: MediaQueryData(), child: content),
    );
    addTearDown(fixture.dispose);
    final count = fixture.service.requests.length;
    final batch = fixture.update(
      const MediaQuery(
        data: MediaQueryData(padding: EdgeInsets.only(top: 20)),
        child: content,
      ),
    );
    expect(batch.isEmpty, isTrue);
    expect(fixture.service.requests.length, count);
  });

  test('loose tight unbounded geometry uses four received bounds', () {
    for (final c in [
      const BoxConstraints(),
      const BoxConstraints(maxWidth: 24, maxHeight: 16),
      BoxConstraints.tight(const Size(20, 12)),
    ]) {
      final fixture = _Fixture(
        const _Retained(title: Text('Save')),
        constraints: c.maxWidth.isFinite ? c : null,
      );
      if (!c.maxWidth.isFinite) {
        // LayoutOwner requires a finite application viewport. Exercise the leaf's
        // admitted unbounded query directly, without changing that root contract.
        fixture.service.requests.clear();
        (fixture.elements.singleWhere((e) => e.widget is TextButton)
                as LayoutElement)
            .layoutNode
            .layout(c);
      }
      final request = fixture.service.requests.single;
      expect(
        [
          request.minWidth,
          request.maxWidth,
          request.minHeight,
          request.maxHeight,
        ],
        [c.minWidth, c.maxWidth, c.minHeight, c.maxHeight],
      );
      expect(
        (fixture.elements.singleWhere((e) => e.widget is TextButton)
                as LayoutElement)
            .layoutNode
            .size,
        c.isTight
            ? const Size(20, 12)
            : c.maxWidth == 24
            ? const Size(24, 16)
            : const Size(82, 31),
      );
      fixture.dispose();
    }
  });

  test('failed native fit commits nothing; corrected retry commits once', () {
    final fixture = _Fixture(const _Retained(title: Text('Save')));
    addTearDown(fixture.dispose);
    final before = fixture.engine.committedSnapshot;
    final count = fixture.transport.batches.length;
    fixture.service.fail = true;
    expect(
      () => fixture.update(
        const _Retained(title: Text('Changed', style: TextStyle(fontSize: 28))),
      ),
      throwsStateError,
    );
    expect(fixture.engine.committedSnapshot, same(before));
    expect(fixture.transport.batches.length, count);
    fixture.service.fail = false;
    fixture.engine.flush();
    expect(fixture.transport.batches.length, count + 1);
    expect(
      fixture.button.properties['title'],
      const NativeValue.string('Changed'),
    );
    expect(
      fixture.button.id,
      before.nodes.values
          .singleWhere((n) => n.viewType.value == 'TextButton')
          .id,
    );
  });

  test(
    'context failure blocks full and incremental publication and repairs normally',
    () {
      final fixture = _Fixture(const _Retained(title: Text('Save')));
      addTearDown(fixture.dispose);
      final before = fixture.engine.committedSnapshot;
      final count = fixture.transport.batches.length;
      fixture.root.updateMeasurementContext(null);
      expect(() => fixture.engine.flush(), throwsUnsupportedError);
      expect(() => fixture.root.materialise(fixture.root), throwsStateError);
      expect(
        () => fixture.root.materialiseIncremental(before),
        throwsStateError,
      );
      expect(fixture.transport.batches.length, count);
      fixture.root.updateMeasurementContext(_context);
      fixture.engine.flush();
      expect(
        fixture.button.id,
        before.nodes.values
            .singleWhere((n) => n.viewType.value == 'TextButton')
            .id,
      );
    },
  );

  test('unsupported content rejected before a native button is registered', () {
    for (final child in [
      const Text('two\nlines'),
      const Text('two\u2028lines'),
      const SizedBox(child: Text('wrapped')),
    ]) {
      final root = NativeControlRoot(
        measurementService: _Measurement(),
        child: TextButton(onPressed: null, child: child),
      ).createElement()..updateMeasurementContext(_context);
      expect(() => root.mount(null, null), throwsUnsupportedError);
      root.layoutNode.layout(BoxConstraints.tight(const Size(240, 120)));
      expect(root.materialise(root).nodeCount, 1);
      root.deactivate();
      root.unmount();
    }
  });
}
