import 'dart:typed_data';
import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart' hide VoidCallback;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:natively_widgets/src/navigation/presentation_root.dart';
import 'package:natively_widgets/src/primary_scroll.dart';
import 'package:test/test.dart';

const _context = ConfiguredButtonMeasurementContext(
  platform: 1,
  mappingVersion: 9,
  appBarButtonHostingVersion: 2,
  appBarContentVersion: 1,
  osMajorVersion: 27,
  osMinorVersion: 0,
  osPatchVersion: 0,
  metricContextSerial: 7,
  density: 2,
  locale: 'en',
  resourceIdentity:
      'UIKit/Version 27.0 (Build fixture)/TextButton/system-default',
);

class _IndexedHeader extends StatelessWidget {
  const _IndexedHeader(this.title, this.activate);

  final String title;
  final void Function(String) activate;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(),

      child: AppBar(
        title: Text(title),

        actions: [
          IconButton(
            onPressed: () => activate(title),

            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
            ),
          ),
        ],
      ),
    );
  }
}

class _SheetScrollCandidates extends StatelessWidget {
  const _SheetScrollCandidates({
    required this.firstPrimary,
    this.shared = true,
  });

  final bool firstPrimary;
  final bool shared;

  @override
  Widget build(BuildContext context) {
    return DetachedPresentationChildren(
      children: [
        NavigationPresentationRoot(
          key: ValueKey(shared),
          ownsMaterialSheetScroll: shared,
          environment: const MediaQueryData(
            size: Size(320, 400),
            padding: EdgeInsets.only(bottom: 24),
          ),
          textDirection: TextDirection.ltr,

          content: Column(
            children: [
              SizedBox(
                height: 200,

                child: SingleChildScrollView(
                  primary: firstPrimary,

                  child: const SizedBox(height: 700),
                ),
              ),

              const SizedBox(
                height: 200,

                child: SingleChildScrollView(child: SizedBox(height: 900)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Measurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measureParagraph(ParagraphMeasurementRequest request) =>
      measure(request.text);

  final requests = <ConfiguredButtonMeasurementRequest>[];
  bool fail = false;

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(50, 20));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  final appBarRequests = <StaticAppBarMeasurementRequest>[];

  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) {
    request.validate();
    appBarRequests.add(request);
    return MeasurementResult(size: Size(request.width, 61));
  }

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
            child: Theme(
              data: const ThemeData(brightness: Brightness.light),
              child: child,
            ),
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

class _RetainedIcon extends StatefulWidget {
  const _RetainedIcon({super.key, required this.selected});

  final bool selected;

  @override
  State<_RetainedIcon> createState() => _RetainedIconState();
}

class _RetainedIconState extends State<_RetainedIcon> {
  @override
  Widget build(BuildContext context) => Icon.adaptive(
    material: widget.selected ? Icons.check : Icons.save,
    sfSymbol: widget.selected
        ? SFSymbols.checkmark
        : SFSymbols.squareAndArrowDown,
  );
}

class _RetainedIconButtonScreen extends StatelessWidget {
  const _RetainedIconButtonScreen({
    required this.hosted,
    required this.selected,
    required this.callback,
  });

  final bool hosted;
  final bool selected;
  final VoidCallback callback;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      key: const ValueKey('button'),
      onPressed: callback,
      isSelected: selected,
      icon: const _RetainedIcon(key: ValueKey('content'), selected: false),
      selectedIcon: const _RetainedIcon(
        key: ValueKey('content'),
        selected: true,
      ),
    );
    return hosted ? AppBar(actions: [button]) : button;
  }
}

class _ActionState extends State<_Action> {
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: widget.callback,
    isSelected: widget.selected,
    tooltip: 'Save document',
    icon: const Icon.adaptive(
      material: Icons.save,
      sfSymbol: SFSymbols.squareAndArrowDown,
    ),
    selectedIcon: const Icon.adaptive(
      material: Icons.check,
      sfSymbol: SFSymbols.checkmark,
    ),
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
      icon: const Icon.adaptive(
        material: Icons.save,
        sfSymbol: SFSymbols.squareAndArrowDown,
      ),
    );
  }
}

class _ManagedScreen extends StatelessWidget {
  const _ManagedScreen({
    required this.body,
    required this.behind,
    this.appBar = const AppBar(title: Text('Managed')),
  });

  final Widget body;
  final bool behind;
  final Widget appBar;

  @override
  Widget build(BuildContext context) => MediaQuery(
    data: const MediaQueryData(
      size: Size(400, 800),
      padding: EdgeInsets.only(top: 106, bottom: 34),
      viewPadding: EdgeInsets.only(top: 106, bottom: 34),
    ),
    child: Scaffold(appBar: appBar, extendBodyBehindAppBar: behind, body: body),
  );
}

class _BodyMedia extends StatelessWidget {
  const _BodyMedia({required this.capture, this.wrapSafeArea = true});

  final void Function(MediaQueryData) capture;
  final bool wrapSafeArea;

  @override
  Widget build(BuildContext context) {
    capture(MediaQuery.of(context));
    const content = Text('Body geometry');
    return wrapSafeArea ? const SafeArea(child: content) : content;
  }
}

/// An AppBar extracted into a dedicated application widget.
class _ExtractedBar extends StatelessWidget {
  const _ExtractedBar();

  @override
  Widget build(BuildContext context) => const AppBar(title: Text('Managed'));
}

int _statefulBarStates = 0;

class _StatefulBar extends StatefulWidget {
  const _StatefulBar();

  @override
  State<_StatefulBar> createState() => _StatefulBarState();
}

class _StatefulBarState extends State<_StatefulBar> {
  @override
  void initState() {
    super.initState();
    _statefulBarStates++;
  }

  @override
  Widget build(BuildContext context) => const AppBar(title: Text('Managed'));
}

class _SwitchingBar extends StatefulWidget {
  const _SwitchingBar();

  static _SwitchingBarState? latest;

  @override
  State<_SwitchingBar> createState() => _SwitchingBarState();
}

class _SwitchingBarState extends State<_SwitchingBar> {
  bool managed = true;

  void toggle() => setState(() => managed = !managed);

  @override
  Widget build(BuildContext context) {
    _SwitchingBar.latest = this;
    return managed
        ? const AppBar(title: Text('Managed'))
        : const SizedBox(height: 40);
  }
}

class _ScrollBody extends StatelessWidget {
  const _ScrollBody();

  @override
  Widget build(BuildContext context) => const SingleChildScrollView(
    key: ValueKey('primary-body'),
    child: SizedBox(height: 1000),
  );
}

class _GroupedBar extends StatelessWidget {
  const _GroupedBar({
    this.groups,
    this.isolated,
    this.prominent,
    this.keys = const [ValueKey('a'), ValueKey('b'), ValueKey('c')],
  });

  final List<IOSBarActionGroup>? groups;
  final bool? isolated;
  final bool? prominent;
  final List<Key?> keys;

  @override
  Widget build(BuildContext context) => AppBar(
    ios: IOSAppBarStyle(actionGroups: groups),
    actions: [
      for (var i = 0; i < keys.length; i++)
        _GroupedAction(
          key: keys[i],
          shares: i == 0 ? isolated : null,
          prominent: i == 0 ? prominent : null,
        ),
    ],
  );
}

class _GroupedAction extends StatelessWidget {
  const _GroupedAction({super.key, this.shares, this.prominent});

  final bool? shares;
  final bool? prominent;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: () {},
    ios: shares == null && prominent == null
        ? null
        : prominent == true
        ? const IOSBarItemStyle.prominent()
        : shares == false
        ? const IOSBarItemStyle.standalone()
        : const IOSBarItemStyle.shared(),
    icon: const Icon.adaptive(
      material: Icons.save,
      sfSymbol: SFSymbols.squareAndArrowDown,
    ),
  );
}

class _StyledBar extends StatelessWidget {
  const _StyledBar(this.ios);

  final IOSButtonConfiguration? ios;

  @override
  Widget build(BuildContext context) => AppBar(
    actions: [
      IconButton(
        key: const ValueKey('action'),
        onPressed: () {},
        ios: ios,
        icon: const Icon.adaptive(
          material: Icons.add,
          sfSymbol: SFSymbols.plus,
        ),
      ),
    ],
  );
}

class _RecoveryBar extends StatefulWidget {
  const _RecoveryBar({this.revision = 0});

  final int revision;

  @override
  State<_RecoveryBar> createState() => _RecoveryBarState();
}

class _RecoveryBarState extends State<_RecoveryBar> {
  bool invalid = false;

  void change(bool value) => setState(() => invalid = value);

  @override
  Widget build(BuildContext context) => AppBar(
    actions: [
      IconButton(
        key: const ValueKey('recovering-action'),
        onPressed: () {},
        ios: invalid ? const IOSButtonStyle() : null,
        icon: const Icon.adaptive(
          material: Icons.add,
          sfSymbol: SFSymbols.plus,
        ),
      ),
    ],
  );
}

class _RecoveryCounter extends StatefulWidget {
  const _RecoveryCounter();

  @override
  State<_RecoveryCounter> createState() => _RecoveryCounterState();
}

class _RecoveryCounterState extends State<_RecoveryCounter> {
  int count = 0;

  void increment() => setState(() => count++);

  @override
  Widget build(BuildContext context) => Text('count $count');
}

class _HostedButton extends StatelessWidget {
  const _HostedButton(
    this.variant, {
    super.key,
    this.onPressed,
    this.label = 'Save',
  });

  final int variant;
  final VoidCallback? onPressed;
  final String label;

  @override
  Widget build(BuildContext context) {
    const icon = Icon.adaptive(
      material: Icons.save,
      sfSymbol: SFSymbols.squareAndArrowDown,
    );
    return switch (variant) {
      0 => Button(label: label, onPressed: onPressed),
      1 => TextButton(onPressed: onPressed, child: Text(label)),
      2 => TextButton.icon(
        onPressed: onPressed,
        icon: icon,
        label: Text(label),
      ),
      3 => IconButton(onPressed: onPressed, icon: icon, tooltip: label),
      4 => IconButton.filled(onPressed: onPressed, icon: icon, tooltip: label),
      5 => IconButton.filledTonal(
        onPressed: onPressed,
        icon: icon,
        tooltip: label,
      ),
      _ => IconButton.outlined(
        onPressed: onPressed,
        icon: icon,
        tooltip: label,
      ),
    };
  }
}

class _BarStyleFallbackBar extends StatelessWidget {
  const _BarStyleFallbackBar({required this.styled});

  final bool styled;

  static const fill = Color(0xFF00AF5A);

  @override
  Widget build(BuildContext context) => AppBar(
    leading: IconButton.filled(
      key: const ValueKey('leading'),
      onPressed: () {},
      ios: styled ? const IOSBarItemStyle.standalone() : null,
      icon: const Icon.adaptive(
        sfSymbol: SFSymbols.ellipsis,
        material: Icons.more_horiz,
      ),
    ),
    actions: [
      IconButton.filled(
        key: const ValueKey('camera'),
        onPressed: () {},
        ios: styled ? const IOSBarItemStyle.standalone() : null,
        icon: const Icon.adaptive(
          sfSymbol: SFSymbols.cameraFill,
          material: Icons.camera,
        ),
      ),
      IconButton.filled(
        key: const ValueKey('add'),
        onPressed: () {},
        ios: styled ? const IOSBarItemStyle.prominent(fill: fill) : null,
        icon: const Icon.adaptive(
          sfSymbol: SFSymbols.plus,
          material: Icons.add,
        ),
      ),
    ],
  );
}

/// The owner's iOS 18 flow in one root: the home bar's isolated styles, then
/// the next page's explicitly glass text buttons. [glass] false requests the
/// documented plain fallback directly, as an independent reference.
class _LegacyFlowPage extends StatelessWidget {
  const _LegacyFlowPage({required this.next, this.glass = true});

  final bool next;
  final bool glass;

  @override
  Widget build(BuildContext context) {
    if (!next) return const _BarStyleFallbackBar(styled: true);
    final appearance = glass
        ? IOSButtonAppearance.glass
        : IOSButtonAppearance.plain;
    return Row(
      textDirection: TextDirection.ltr,
      children: [
        TextButton(
          key: const ValueKey('text'),
          onPressed: () {},
          ios: IOSButtonStyle(
            controlSize: IOSControlSize.large,
            appearance: appearance,
          ),
          child: const Text('Text Button'),
        ),
        TextButton.icon(
          key: const ValueKey('icon'),
          onPressed: () {},
          ios: IOSButtonStyle(
            controlSize: IOSControlSize.large,
            appearance: appearance,
          ),
          icon: const Icon.adaptive(
            sfSymbol: SFSymbols.plus,
            material: Icons.add,
          ),
          label: const Text('Text Button with Icon'),
        ),
      ],
    );
  }
}

class _ProminentTextBar extends StatelessWidget {
  const _ProminentTextBar({
    required this.image,
    required this.leading,
    this.prominent = true,
    this.fill,
  });

  final bool image;
  final bool leading;
  final bool prominent;
  final Color? fill;

  @override
  Widget build(BuildContext context) {
    final configuration = prominent
        ? IOSBarItemStyle.prominent(fill: fill)
        : null;
    final button = image
        ? TextButton.icon(
            key: const ValueKey('text-action'),
            onPressed: () {},
            ios: configuration,
            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
              color: Colors.red,
            ),
            label: const Text('Add', style: TextStyle(color: Colors.green)),
          )
        : TextButton(
            key: const ValueKey('text-action'),
            onPressed: () {},
            ios: configuration,
            child: const Text('Add', style: TextStyle(color: Colors.green)),
          );
    return AppBar(
      leading: leading ? button : null,
      actions: leading ? null : [button],
    );
  }
}

class _BarVariant extends StatelessWidget {
  const _BarVariant(
    this.profile,
    this.appearance, {
    required this.leading,
    this.configured = false,
    this.iosStyle,
    this.selected = false,
    this.onPressed,
    this.iconSize,
  });

  final int profile;
  final IOSBarItemStyle? appearance;
  final bool leading;
  final bool configured;
  final IOSButtonStyle? iosStyle;
  final bool selected;
  final VoidCallback? onPressed;
  final double? iconSize;

  @override
  Widget build(BuildContext context) {
    final constructor = [
      IconButton.new,
      IconButton.filled,
      IconButton.filledTonal,
      IconButton.outlined,
    ][profile - 1];
    final button = constructor(
      key: const ValueKey('retained'),
      onPressed: onPressed,
      iconSize: iconSize,
      ios: appearance ?? iosStyle,
      isSelected: selected,
      style: configured
          ? IconButton.styleFrom(
              foregroundColor: Colors.red,
              padding: EdgeInsets.zero,
            )
          : null,
      icon: const Icon.adaptive(
        material: Icons.home,
        sfSymbol: SFSymbols.house,
      ),
    );
    return AppBar(
      leading: leading ? button : null,
      actions: leading ? [] : [button],
    );
  }
}

class _ColorBar extends StatelessWidget {
  const _ColorBar({
    this.ios,
    this.style,
    this.iconColor,
    this.leading = false,
    this.grouped = false,
  });

  final IOSBarItemStyle? ios;
  final ButtonStyle? style;
  final Color? iconColor;
  final bool leading;
  final bool grouped;

  @override
  Widget build(BuildContext context) {
    final action = IconButton.filledTonal(
      key: const ValueKey('save'),
      onPressed: () {},
      ios: ios,
      style: style,

      icon: Icon.adaptive(
        sfSymbol: SFSymbols.checkmark,
        material: Icons.check,
        color: iconColor,
      ),
    );

    return AppBar(
      ios: grouped
          ? const IOSAppBarStyle(
              actionGroups: [
                IOSBarActionGroup([ValueKey('save'), ValueKey('undo')]),
              ],
            )
          : null,

      title: const Text('Add Note'),

      leading: leading
          ? action
          : IconButton.filledTonal(
              onPressed: () {},

              icon: const Icon.adaptive(
                sfSymbol: SFSymbols.xmark,
                material: Icons.close,
              ),
            ),

      actions: [
        if (!leading) action,

        if (grouped)
          IconButton(
            key: const ValueKey('undo'),
            onPressed: () {},

            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.arrowUturnBackward,
              material: Icons.undo,
            ),
          ),
      ],
    );
  }
}

void main() {
  const green = Color(0xFF00AF5A);
  final addNoteColors = IconButton.styleFrom(
    backgroundColor: green,
    foregroundColor: Colors.black,
  );
  NativeNode saveItem(_Fixture fixture, {bool android = false}) =>
      fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (node) =>
            node.viewType.value == 'AppBarIconButton' &&
            (android
                ? node.properties['buttonIconCodePoint'] ==
                      NativeIntValue(Icons.check.codePoint)
                : node.properties['buttonIconSymbol'] ==
                      const NativeStringValue('checkmark')),
      );

  for (final leading in [false, true]) {
    test('system bar colors and clearing retain the item ($leading)', () {
      final fixture = _Fixture(
        _ColorBar(style: addNoteColors, leading: leading),
      );
      addTearDown(fixture.dispose);
      final item = saveItem(fixture);
      expect(item.properties['buttonHostedControl'], isNull);
      expect(
        item.properties['buttonIOSBarProminent'],
        const NativeBoolValue(true),
      );
      expect(
        item.properties['buttonIOSBarSharesBackground'],
        const NativeBoolValue(false),
      );
      expect(item.properties['buttonIconColor'], NativeColorValue(green.value));
      expect(
        item.properties['buttonIOSBarForegroundColor'],
        NativeColorValue(Colors.black.value),
      );

      for (final (ios, fill, glyph, shares) in const [
        (
          IOSBarItemStyle.shared(foregroundColor: Colors.red),
          null,
          Colors.red,
          true,
        ),
        (
          IOSBarItemStyle.standalone(foregroundColor: Colors.red),
          null,
          Colors.red,
          false,
        ),
        (IOSBarItemStyle.prominent(fill: green), green, null, false),
        (
          IOSBarItemStyle.prominent(foregroundColor: Colors.red),
          null,
          Colors.red,
          false,
        ),
        (
          IOSBarItemStyle.prominent(fill: green, foregroundColor: Colors.red),
          green,
          Colors.red,
          false,
        ),
      ]) {
        final plain =
            ios == const IOSBarItemStyle.shared(foregroundColor: Colors.red) ||
            ios ==
                const IOSBarItemStyle.standalone(foregroundColor: Colors.red);
        final batch = fixture.update(
          _ColorBar(
            ios: ios,
            style: plain ? addNoteColors : null,
            iconColor: plain ? Colors.blue : null,
            leading: leading,
          ),
        );
        final next = saveItem(fixture);
        expect(next.id, item.id);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(next.properties['buttonHostedControl'], isNull);
        expect(
          next.properties['buttonIOSBarSharesBackground'],
          shares ? null : const NativeBoolValue(false),
        );
        final tint = plain ? glyph : fill;
        expect(
          next.properties['buttonIconColor'],
          tint == null ? null : NativeColorValue(tint.value),
        );
        expect(
          next.properties['buttonIOSBarForegroundColor'],
          plain || glyph == null ? null : NativeColorValue(glyph.value),
        );
      }
      fixture.update(_ColorBar(leading: leading));
      expect(saveItem(fixture).id, item.id);
      expect(
        saveItem(fixture).properties,
        isNot(contains('buttonIOSBarForegroundColor')),
      );
    });
  }

  test('inferred bar fill requires a singleton declared group', () {
    expect(
      () => _Fixture(_ColorBar(style: addNoteColors, grouped: true)),
      throwsA(
        isA<ArgumentError>().having(
          (error) => error.message,
          'group',
          contains('singleton'),
        ),
      ),
    );
    final shared = _Fixture(
      _ColorBar(
        style: addNoteColors,
        grouped: true,
        ios: const IOSBarItemStyle.shared(),
      ),
    );
    addTearDown(shared.dispose);
    expect(saveItem(shared).properties['buttonIOSBarProminent'], isNull);
    expect(
      saveItem(shared).properties['buttonIconColor'],
      NativeColorValue(Colors.black.value),
    );
  });

  test('UIKit manages press feedback with a custom color resolver', () {
    final fixture = _Fixture(
      _ColorBar(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? Colors.red
                : Colors.black,
          ),
        ),
      ),
    );
    addTearDown(fixture.dispose);
    final item = saveItem(fixture);
    expect(item.properties['buttonHostedControl'], isNull);
    expect(
      item.properties['buttonIconColor'],
      NativeColorValue(Colors.black.value),
    );
    expect(item.eventTypes, isNot(contains('buttonPressed')));
  });

  test('older iOS maps foreground or fill into its single glyph tint', () {
    const context = ConfiguredButtonMeasurementContext(
      platform: 1,
      mappingVersion: 9,
      appBarButtonHostingVersion: 1,
      osMajorVersion: 18,
      osMinorVersion: 0,
      osPatchVersion: 0,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'older UIKit',
    );
    final fixture = _Fixture(_ColorBar(style: addNoteColors), context: context);
    addTearDown(fixture.dispose);
    expect(
      saveItem(fixture).properties['buttonIconColor'],
      NativeColorValue(Colors.black.value),
    );
    expect(saveItem(fixture).properties['buttonIOSBarProminent'], isNull);
    fixture.update(
      const _ColorBar(ios: IOSBarItemStyle.prominent(fill: green)),
    );
    expect(
      saveItem(fixture).properties['buttonIconColor'],
      NativeColorValue(green.value),
    );
    expect(saveItem(fixture).properties['buttonIOSBarForegroundColor'], isNull);
  });

  test(
    'Android keeps shared Add Note colors and ignores the iOS bar override',
    () {
      const context = ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 2,
        appBarButtonHostingVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        nativeButtonTypographyVersion: 1,
        metricContextSerial: 7,
        density: 3,
        locale: 'en',
        resourceIdentity: 'Material',
      );
      final fixture = _Fixture(
        _ColorBar(style: addNoteColors),
        context: context,
      );
      addTearDown(fixture.dispose);
      final expected = saveItem(fixture, android: true);
      expect(
        expected.properties['buttonBackground'],
        NativeColorValue(green.value),
      );
      expect(
        expected.properties['buttonIconColor'],
        NativeColorValue(Colors.black.value),
      );
      fixture.update(
        _ColorBar(
          style: addNoteColors,
          ios: const IOSBarItemStyle.prominent(
            fill: Colors.blue,
            foregroundColor: Colors.red,
          ),
        ),
      );
      expect(saveItem(fixture, android: true).properties, expected.properties);
    },
  );

  test(
    'IndexedStack retains native AppBar actions and dispatches only the active branch',
    () {
      final activations = <String>[];
      final first = _IndexedHeader('First', activations.add);
      final second = _IndexedHeader('Second', activations.add);
      final branches = [first, second, const Text('Headerless')];
      final fixture = _Fixture(
        IndexedStack(alignment: Alignment.topLeft, children: branches),
      );

      List<NativeNodeId> actions() => fixture
          .engine
          .committedSnapshot
          .nodes
          .values
          .where((node) => node.viewType.value == 'AppBarIconButton')
          .map((node) => node.id)
          .toList();
      final retained = actions();
      expect(retained, hasLength(2));

      void tapBoth() {
        for (final id in retained) {
          fixture.root.dispatchEvent(
            NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
          );
        }
      }

      tapBoth();
      expect(activations, ['First']);

      fixture.update(
        IndexedStack(
          alignment: Alignment.topLeft,
          index: 1,
          children: branches,
        ),
      );
      expect(actions(), retained);
      tapBoth();
      expect(activations, ['First', 'Second']);

      fixture.update(
        IndexedStack(
          alignment: Alignment.topLeft,
          index: 2,
          children: branches,
        ),
      );
      expect(actions(), retained);
      tapBoth();
      expect(activations, ['First', 'Second']);

      fixture.update(
        IndexedStack(alignment: Alignment.topLeft, children: branches),
      );
      expect(actions(), retained);
      tapBoth();
      expect(activations, ['First', 'Second', 'First']);
    },
  );
  test('subtitle availability is distinct from projection protocol', () {
    for (final major in [25, 26, 27]) {
      final context = ConfiguredButtonMeasurementContext(
        platform: 1,
        mappingVersion: 9,
        appBarContentVersion: 1,
        osMajorVersion: major,
        osMinorVersion: 0,
        osPatchVersion: 0,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'fixture',
      );
      expect(context.supportsAppBarSubtitle, major >= 26);
      final fixture = _Fixture(
        const AppBar(title: Text('Title'), subtitle: Text('Sub')),
        context: context,
      );
      // Even legacy iOS transports validated intent; the host performs its no-op.
      expect(
        fixture.engine.committedSnapshot.nodes.values
            .singleWhere((n) => n.viewType.value == 'AppBar')
            .properties['appBarSubtitle.text'],
        const NativeValue.string('Sub'),
      );
      fixture.dispose();
    }
    const oldHost = ConfiguredButtonMeasurementContext(
      platform: 1,
      mappingVersion: 9,
      osMajorVersion: 27,
      osMinorVersion: 0,
      osPatchVersion: 0,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'fixture',
    );
    expect(
      () => _Fixture(const AppBar(subtitle: Text('Sub')), context: oldHost),
      throwsA(
        isA<UnsupportedError>().having(
          (e) => e.message,
          'setting',
          contains('projection capability 1'),
        ),
      ),
    );
  });

  test(
    'Android alignments emit and clear; iOS alignment is a documented no-op',
    () {
      const android = ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 3,
        appBarContentVersion: 1,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'fixture',
      );
      const configured = AppBar(
        title: Text('Title'),
        android: AndroidAppBarStyle(
          titleAlignment: AndroidAppBarTitleAlignment.center,
          expandedTitleAlignment: AndroidAppBarTitleAlignment.start,
        ),
      );
      for (final context in [android, _context]) {
        final fixture = _Fixture(configured, context: context);
        addTearDown(fixture.dispose);
        final bar = fixture.engine.committedSnapshot.nodes.values.singleWhere(
          (n) => n.viewType.value == 'AppBar',
        );
        expect(
          bar.properties['appBarTitleAlignment'],
          context.platform == 2 ? const NativeValue.int(2) : null,
        );
        expect(
          bar.properties['appBarExpandedTitleAlignment'],
          context.platform == 2 ? const NativeValue.int(1) : null,
        );
        fixture.update(const AppBar(title: Text('Title')));
        final cleared = fixture.engine.committedSnapshot.nodes[bar.id]!;
        expect(cleared.properties.containsKey('appBarTitleAlignment'), isFalse);
        expect(
          cleared.properties.containsKey('appBarExpandedTitleAlignment'),
          isFalse,
        );
      }
      expect(
        const AndroidAppBarStyle(
          titleAlignment: AndroidAppBarTitleAlignment.start,
        ),
        const AndroidAppBarStyle(
          titleAlignment: AndroidAppBarTitleAlignment.start,
        ),
      );
    },
  );

  test(
    'subtitle optional intent projects and clears without replacing actions',
    () {
      final fixture = _Fixture(
        AppBar(
          title: const Text('Title'),
          subtitle: const Text(
            'Sub',
            textDirection: TextDirection.rtl,
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          actions: [
            IconButton(
              key: const ValueKey('save'),
              onPressed: () {},
              icon: const Icon.adaptive(
                sfSymbol: SFSymbols.plus,
                material: Icons.add,
              ),
            ),
          ],
        ),
      );
      addTearDown(fixture.dispose);
      final first = fixture.engine.committedSnapshot.nodes.values
          .singleWhere((n) => n.viewType.value == 'AppBarIconButton')
          .id;
      final bar = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (n) => n.viewType.value == 'AppBar',
      );
      expect(
        bar.properties['appBarSubtitle.text'],
        const NativeValue.string('Sub'),
      );
      expect(
        bar.properties['appBarSubtitle.textDirection'],
        const NativeValue.int(0),
      );
      expect(
        bar.properties['appBarSubtitle.fontWeight'],
        const NativeValue.int(700),
      );
      expect(bar.properties.containsKey('appBarSubtitle.fontSize'), isFalse);
      fixture.update(
        AppBar(
          title: const Text('Title'),
          actions: [
            IconButton(
              key: const ValueKey('save'),
              onPressed: () {},
              icon: const Icon.adaptive(
                sfSymbol: SFSymbols.plus,
                material: Icons.add,
              ),
            ),
          ],
        ),
      );
      final cleared = fixture.engine.committedSnapshot.nodes[bar.id]!;
      expect(
        cleared.properties.keys.where((k) => k.startsWith('appBarSubtitle.')),
        isEmpty,
      );
      expect(
        fixture.engine.committedSnapshot.nodes[first]?.viewType.value,
        'AppBarIconButton',
      );
    },
  );

  test('generic Button preserves its public child and callback contract', () {
    void press() {}
    final button = Button(label: 'Save', onPressed: press);
    expect(button.child, isNull);
    expect(button.callbacks['onPressed'], same(press));
    expect(button.properties['title'], const NativeValue.string('Save'));
  });

  for (final hosted in [false, true]) {
    test('selected Icon content retains mounted State, hosted $hosted', () {
      var calls = 0;
      final fixture = _Fixture(
        _RetainedIconButtonScreen(
          hosted: hosted,
          selected: false,
          callback: () {},
        ),
      );
      addTearDown(fixture.dispose);
      final content =
          fixture.elements.singleWhere((e) => e.widget is _RetainedIcon)
              as StatefulElement;
      final state = content.state;
      final native = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (node) =>
            node.viewType.value == (hosted ? 'AppBarIconButton' : 'IconButton'),
      );
      final update = fixture.update(
        _RetainedIconButtonScreen(
          hosted: hosted,
          selected: true,
          callback: () => calls++,
        ),
      );
      expect(
        fixture.elements.singleWhere((e) => e.widget is _RetainedIcon),
        same(content),
      );
      expect(content.state, same(state));
      expect(state.mounted, isTrue);
      expect(
        fixture
            .engine
            .committedSnapshot
            .nodes[native.id]!
            .properties['buttonIconSymbol'],
        const NativeValue.string('checkmark'),
      );
      expect(update.mutations.whereType<CreateNodeMutation>(), isEmpty);
      expect(update.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      fixture.root.dispatchEvent(
        NativeEventDescriptor(nodeId: native.id, eventType: 'onPressed'),
      );
      expect(calls, 1);
    });
  }

  test(
    'independent IconButton retains public members without a text placeholder',
    () {
      final Widget icon = const Icon.adaptive(
        material: Icons.save,
        sfSymbol: SFSymbols.squareAndArrowDown,
      );
      final button = IconButton(onPressed: () {}, icon: icon);
      expect(button, isNot(isA<TextButton>()));
      expect(button, isA<NativeControl>());
      expect(button.child, same(icon));
      expect(button.onFocusChange, isNull);
      expect(button.clipBehavior, Clip.none);
      expect(button.isSemanticButton, isTrue);
      final fixture = _Fixture(button);
      addTearDown(fixture.dispose);
      expect(fixture.elements.where((e) => e.widget is Text), isEmpty);
      expect(fixture.button.properties['title'], const NativeValue.string(''));
      expect(
        fixture.button.properties['buttonFamily'],
        const NativeValue.int(2),
      );
    },
  );

  for (final platform in [1, 2]) {
    test('configured glass does not imply isolated grouping on $platform', () {
      final fixture = _Fixture(
        AppBar(
          actions: [
            TextButton.icon(
              key: const ValueKey('save'),
              onPressed: () {},
              ios: const IOSButtonStyle(
                appearance: IOSButtonAppearance.prominentGlass,
              ),
              icon: const Icon.adaptive(
                material: Icons.save,
                sfSymbol: SFSymbols.squareAndArrowDown,
              ),
              label: const Text('Save'),
            ),
            IconButton(
              key: const ValueKey('other'),
              onPressed: () {},
              icon: const Icon.adaptive(
                material: Icons.check,
                sfSymbol: SFSymbols.checkmark,
              ),
            ),
          ],
          ios: const IOSAppBarStyle(
            actionGroups: [
              IOSBarActionGroup([ValueKey('save'), ValueKey('other')]),
            ],
          ),
        ),
        context: platform == 1
            ? _context
            : const ConfiguredButtonMeasurementContext(
                nativeButtonTypographyVersion: 1,
                nativeButtonIconMetricsVersion: 1,
                platform: 2,
                staticAppBarMeasurementVersion: 2,
                mappingVersion: 3,
                appBarButtonHostingVersion: 1,
                metricContextSerial: 7,
                density: 2,
                locale: 'en',
                resourceIdentity: 'fixture',
              ),
      );
      addTearDown(fixture.dispose);
      expect(
        fixture.engine.committedSnapshot.nodes.values.where(
          (node) => node.viewType.value == 'AppBarIconButton',
        ),
        hasLength(2),
      );
    });

    for (final kind in ['text', 'textIcon', 'generic']) {
      test('isolated $kind action requires singleton group on $platform', () {
        final context = platform == 1
            ? _context
            : const ConfiguredButtonMeasurementContext(
                nativeButtonTypographyVersion: 1,
                nativeButtonIconMetricsVersion: 1,
                platform: 2,
                staticAppBarMeasurementVersion: 2,
                mappingVersion: 3,
                appBarButtonHostingVersion: 1,
                metricContextSerial: 7,
                density: 2,
                locale: 'en',
                resourceIdentity: 'fixture',
              );
        final Widget isolated = switch (kind) {
          'text' => TextButton(
            key: const ValueKey('isolated'),
            onPressed: () {},
            ios: const IOSBarItemStyle.prominent(),
            child: const Text('Save'),
          ),
          'textIcon' => TextButton.icon(
            key: const ValueKey('isolated'),
            onPressed: () {},
            ios: const IOSBarItemStyle.prominent(),
            icon: const Icon.adaptive(
              material: Icons.save,
              sfSymbol: SFSymbols.squareAndArrowDown,
            ),
            label: const Text('Save'),
          ),
          _ => Button(
            key: const ValueKey('isolated'),
            onPressed: () {},
            ios: const IOSBarItemStyle.prominent(),
            label: 'Save',
          ),
        };
        final fixture = _Fixture(const AppBar(), context: context);
        addTearDown(fixture.dispose);
        expect(
          () => fixture.update(
            AppBar(
              actions: [
                isolated,
                TextButton(
                  key: const ValueKey('other'),
                  onPressed: () {},
                  child: const Text('Other'),
                ),
              ],
              ios: const IOSAppBarStyle(
                actionGroups: [
                  IOSBarActionGroup([ValueKey('isolated'), ValueKey('other')]),
                ],
              ),
            ),
          ),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'reason',
              contains('singleton'),
            ),
          ),
        );
      });
    }
  }

  for (final leading in [false, true]) {
    test(
      'AppBar rejects IOSButtonStyle in either IconButton slot ($leading)',
      () {
        for (final style in const [
          IOSButtonStyle(),
          IOSButtonStyle(backgroundColor: Colors.green),
        ]) {
          expect(
            () => _Fixture(
              _BarVariant(2, null, leading: leading, iosStyle: style),
            ),
            throwsA(
              isA<UnsupportedError>().having(
                (error) => error.message,
                'migration',
                allOf(contains('IOSBarItemStyle'), contains('AppBar.leading')),
              ),
            ),
          );
        }
      },
    );
  }

  for (final leading in [false, true]) {
    test(
      'implicit and explicit filled prominence share system hosting leading $leading',
      () {
        final fixture = _Fixture(const AppBar());
        addTearDown(fixture.dispose);
        NativeNodeId? retained;
        var oldCalls = 0;
        var currentCalls = 0;
        Map<String, NativeValue>? implicit;
        for (final appearance in const [
          null,
          IOSBarItemStyle.prominent(fill: Color(0xFF00AF5A)),
          null,
        ]) {
          fixture.update(
            _BarVariant(
              2,
              appearance,
              leading: leading,
              onPressed: () => oldCalls++,
            ),
          );
          final node = fixture.engine.committedSnapshot.nodes.values
              .singleWhere((node) => node.viewType.value == 'AppBarIconButton');
          retained ??= node.id;
          expect(node.id, retained);
          expect(node.properties['buttonHostedControl'], isNull);
          expect(node.properties['buttonStyle'], isNull);
          expect(node.properties['buttonIOSAppearance'], isNull);
          expect(
            node.properties['buttonIOSBarProminent'],
            const NativeValue.bool(true),
          );
          expect(
            node.properties['buttonIconSymbol'],
            const NativeValue.string('house'),
          );
          expect(
            node.properties['buttonIconColor'],
            appearance == null ? null : const NativeValue.color(0xFF00AF5A),
          );
          final withoutFill = Map<String, NativeValue>.of(node.properties)
            ..remove('buttonIconColor');
          implicit ??= withoutFill;
          expect(withoutFill, implicit);

          fixture.update(
            _BarVariant(
              2,
              appearance,
              leading: leading,
              onPressed: () => currentCalls++,
            ),
          );
          fixture.root.dispatchEvent(
            NativeEventDescriptor(nodeId: node.id, eventType: 'onPressed'),
          );
          expect(oldCalls, 0);
          fixture.update(_BarVariant(2, appearance, leading: leading));
          expect(
            fixture
                .engine
                .committedSnapshot
                .nodes[node.id]!
                .properties['enabled'],
            const NativeValue.bool(false),
          );
          fixture.root.dispatchEvent(
            NativeEventDescriptor(nodeId: node.id, eventType: 'onPressed'),
          );
        }
        expect(currentCalls, 3);
      },
    );
  }

  for (final leading in [false, true]) {
    test(
      'iOS system item diagnoses unsupported requests, leading $leading',
      () {
        final focus = FocusNode();
        addTearDown(focus.dispose);
        const bell = Icon.adaptive(
          material: Icons.notifications_none,
          sfSymbol: SFSymbols.bell,
          size: 21,
        );
        for (final (button, message) in [
          (
            const IconButton(
              onPressed: null,

              icon: Padding(padding: EdgeInsets.zero, child: bell),
            ),
            'requires an Icon terminal',
          ),
          (
            IconButton(onPressed: () {}, onLongPress: () {}, icon: bell),
            'onLongPress',
          ),
          (
            IconButton(onPressed: () {}, onHover: (_) {}, icon: bell),
            'onHover',
          ),
          (
            IconButton(onPressed: () {}, focusNode: focus, icon: bell),
            'focusNode',
          ),
          (
            IconButton(onPressed: () {}, autofocus: true, icon: bell),
            'autofocus',
          ),
        ]) {
          expect(
            () => _Fixture(
              AppBar(
                leading: leading ? button : null,
                actions: leading ? [] : [button],
              ),
            ),
            throwsA(
              isA<UnsupportedError>().having(
                (error) => error.message,
                'message',
                contains(message),
              ),
            ),
          );
        }
      },
    );

    test(
      'filled style and glyph size retain the system item leading $leading',
      () {
        final fixture = _Fixture(const AppBar());
        addTearDown(fixture.dispose);
        NativeNodeId? retained;
        for (final appearance in const [
          null,
          IOSBarItemStyle.prominent(),
          null,
        ]) {
          for (final feature in ['size', 'style']) {
            fixture.update(
              _BarVariant(
                2,
                appearance,
                leading: leading,
                onPressed: () {},
                iconSize: feature == 'size' ? 30 : null,
                configured: feature == 'style',
              ),
            );
            final node = fixture.engine.committedSnapshot.nodes.values
                .singleWhere(
                  (node) => node.viewType.value == 'AppBarIconButton',
                );
            retained ??= node.id;
            expect(node.id, retained);
            expect(node.properties['buttonHostedControl'], isNull);
            expect(
              node.properties['buttonIOSBarProminent'],
              const NativeValue.bool(true),
            );
            expect(node.properties['buttonIOSAppearance'], isNull);
            expect(
              node.properties['buttonIconSize'],
              NativeValue.double(feature == 'size' ? 30 : 0),
            );
          }
          fixture.update(
            _BarVariant(2, appearance, leading: leading, onPressed: () {}),
          );
          final simple = fixture.engine.committedSnapshot.nodes[retained]!;
          expect(simple.properties['buttonHostedControl'], isNull);
          expect(simple.properties['buttonIOSAppearance'], isNull);
          expect(simple.properties['buttonForeground'], isNull);
          expect(
            simple.properties['buttonIconSize'],
            const NativeValue.double(0),
          );
        }
      },
    );
  }

  for (final platform in [1, 2]) {
    for (final leading in [false, true]) {
      for (final configured in [false, true]) {
        test(
          'bar appearance overrides constructor platform $platform leading $leading configured $configured',
          () {
            final fixture = _Fixture(
              const AppBar(),
              context: ConfiguredButtonMeasurementContext(
                nativeButtonTypographyVersion: 1,
                nativeButtonIconMetricsVersion: 1,
                platform: platform,
                staticAppBarMeasurementVersion: 2,
                mappingVersion: platform == 1 ? 9 : 3,
                appBarButtonHostingVersion: platform == 1 ? 2 : 1,
                osMajorVersion: 27,
                osMinorVersion: 0,
                osPatchVersion: 0,
                metricContextSerial: 7,
                density: 2,
                locale: 'en',
                resourceIdentity: 'fixture',
              ),
            );
            addTearDown(fixture.dispose);
            NativeNodeId? retained;
            var calls = 0;
            for (final appearance in const [
              IOSBarItemStyle.shared(),
              IOSBarItemStyle.standalone(),
              IOSBarItemStyle.prominent(fill: Colors.green),
              null,
            ]) {
              for (var profile = 1; profile <= 4; profile++) {
                fixture.update(
                  _BarVariant(
                    profile,
                    appearance,
                    leading: leading,
                    configured: configured,
                    selected: true,
                    onPressed: () => calls++,
                  ),
                );
                final node = fixture.engine.committedSnapshot.nodes.values
                    .singleWhere((n) => n.viewType.value == 'AppBarIconButton');
                retained ??= node.id;
                expect(node.id, retained);
                final control = platform == 2 && (configured || profile != 1);
                expect(
                  node.properties['buttonHostedControl'],
                  control ? const NativeValue.int(1) : null,
                );
                if (control) {
                  expect(
                    node.properties['buttonStyle'],
                    NativeValue.int(profile),
                  );
                }
                expect(
                  node.properties['buttonSelected'],
                  const NativeValue.bool(true),
                );
                expect(
                  node.properties['buttonIOSBarProminent'],
                  platform == 1 &&
                          (appearance ==
                                  const IOSBarItemStyle.prominent(
                                    fill: Colors.green,
                                  ) ||
                              (appearance == null && profile == 2))
                      ? const NativeValue.bool(true)
                      : null,
                );
                final before = calls;
                fixture.root.dispatchEvent(
                  NativeEventDescriptor(
                    nodeId: node.id,
                    eventType: 'onPressed',
                  ),
                );
                expect(calls, before + 1);
                fixture.update(
                  _BarVariant(
                    profile,
                    appearance,
                    leading: leading,
                    configured: configured,
                  ),
                );
                fixture.root.dispatchEvent(
                  NativeEventDescriptor(
                    nodeId: node.id,
                    eventType: 'onPressed',
                  ),
                );
                expect(calls, before + 1);
                expect(
                  fixture
                      .engine
                      .committedSnapshot
                      .nodes[node.id]!
                      .properties['enabled'],
                  const NativeValue.bool(false),
                );
              }
            }
          },
        );
      }
    }
  }
  for (final os in [26, 27]) {
    for (final image in [false, true]) {
      for (final leading in [false, true]) {
        test('prominent text hosting OS $os image $image leading $leading', () {
          final context = ConfiguredButtonMeasurementContext(
            platform: 1,
            mappingVersion: 9,
            appBarButtonHostingVersion: 1,
            osMajorVersion: os,
            osMinorVersion: 0,
            osPatchVersion: 0,
            metricContextSerial: 7,
            density: 2,
            locale: 'en',
            resourceIdentity: 'fixture',
          );
          final fixture = _Fixture(
            _ProminentTextBar(image: image, leading: leading),
            context: context,
          );
          addTearDown(fixture.dispose);
          final original = fixture.engine.committedSnapshot.nodes.values
              .singleWhere((node) => node.viewType.value == 'AppBarIconButton');
          for (final fill in [null, Colors.blue]) {
            fixture.update(
              _ProminentTextBar(image: image, leading: leading, fill: fill),
            );
            final properties =
                fixture.engine.committedSnapshot.nodes[original.id]!.properties;
            expect(properties['buttonHostedControl'], const NativeValue.int(1));
            expect(
              properties['buttonIOSAppearance'],
              NativeValue.int(IOSButtonAppearance.plain.index + 1),
            );
            expect(
              properties['buttonIOSNativeStyle'],
              const NativeValue.bool(true),
            );
            expect(
              properties['textColor'],
              NativeValue.color(Colors.green.value),
            );
            if (image) {
              expect(
                properties['buttonIconColor'],
                NativeValue.color(Colors.red.value),
              );
            }
            expect(
              properties['buttonBackground'],
              fill == null ? null : NativeValue.color(fill.value),
            );
            expect(
              properties['buttonIOSBarProminent'],
              const NativeValue.bool(true),
            );
          }
          final batch = fixture.update(
            _ProminentTextBar(image: image, leading: leading, prominent: false),
          );
          expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
          final plain =
              fixture.engine.committedSnapshot.nodes[original.id]!.properties;
          expect(plain['buttonIOSAppearance'], const NativeValue.int(1));
          expect(plain.containsKey('buttonBackground'), isFalse);
          expect(plain.containsKey('buttonIOSNativeStyle'), isFalse);
          expect(plain.containsKey('buttonIOSBarProminent'), isFalse);
        });
      }
    }
  }
  test(
    'isolated bar styles fall back before iOS 26 instead of failing the build',
    () {
      ConfiguredButtonMeasurementContext ios(int major) =>
          ConfiguredButtonMeasurementContext(
            nativeButtonTypographyVersion: 1,
            nativeButtonIconMetricsVersion: 1,
            platform: 1,
            mappingVersion: 9,
            appBarButtonHostingVersion: 1,
            osMajorVersion: major,
            osMinorVersion: 7,
            osPatchVersion: 9,
            metricContextSerial: 7,
            density: 2,
            locale: 'en',
            resourceIdentity: 'fixture',
          );
      List<Map<String, NativeValue>> items(_Fixture fixture) => fixture
          .engine
          .committedSnapshot
          .nodes
          .values
          .where((node) => node.viewType.value == 'AppBarIconButton')
          .map((node) => node.properties)
          .toList();

      // iOS 18: standalone has no effect, so those items match an unstyled bar
      // exactly; a prominent system item keeps its fill as the glyph tint.
      final reference = _Fixture(
        const _BarStyleFallbackBar(styled: false),
        context: ios(18),
      );
      addTearDown(reference.dispose);
      final legacy = _Fixture(
        const _BarStyleFallbackBar(styled: true),
        context: ios(18),
      );
      addTearDown(legacy.dispose);
      final expected = items(reference);
      final actual = items(legacy);
      expect(actual, hasLength(3));
      expect(actual[0], expected[0]);
      expect(actual[1], expected[1]);
      for (final properties in actual) {
        expect(properties.containsKey('buttonIOSBarSharesBackground'), isFalse);
        expect(properties.containsKey('buttonIOSBarProminent'), isFalse);
      }
      // The prominent system item keeps its fill as the glyph tint.
      expect(actual[2], {
        ...expected[2],
        'buttonIconColor': NativeValue.color(_BarStyleFallbackBar.fill.value),
      });

      // iOS 26 keeps the bar-owned isolation and prominence.
      final current = _Fixture(
        const _BarStyleFallbackBar(styled: true),
        context: ios(26),
      );
      addTearDown(current.dispose);
      final modern = items(current);
      for (final properties in modern) {
        expect(
          properties['buttonIOSBarSharesBackground'],
          const NativeValue.bool(false),
        );
      }
      expect(modern[2]['buttonIOSBarProminent'], const NativeValue.bool(true));
    },
  );

  test(
    'iOS 18 flow builds the home bar and then the next page\'s explicit glass buttons',
    () {
      final context = const ConfiguredButtonMeasurementContext(
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        platform: 1,
        mappingVersion: 9,
        appBarButtonHostingVersion: 1,
        osMajorVersion: 18,
        osMinorVersion: 7,
        osPatchVersion: 9,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'fixture',
      );
      List<Map<String, NativeValue>> buttons(_Fixture fixture) => fixture
          .engine
          .committedSnapshot
          .nodes
          .values
          .where((node) => node.viewType.value == 'TextButton')
          .map((node) => node.properties)
          .toList();
      const wide = BoxConstraints(maxWidth: 600, maxHeight: 200);

      // Launch: the home bar's standalone/prominent styles build on iOS 18.
      final flow = _Fixture(
        const _LegacyFlowPage(next: false),
        context: context,
        constraints: wide,
      );
      addTearDown(flow.dispose);
      expect(flow.engine.dirtyQueue.hasUnresolvedBuildFailure, isFalse);

      // Next page: explicit glass resolves to the documented plain fallback
      // instead of rejecting the build that a push would need.
      flow.update(const _LegacyFlowPage(next: true));
      expect(flow.engine.dirtyQueue.hasUnresolvedBuildFailure, isFalse);
      final reference = _Fixture(
        const _LegacyFlowPage(next: true, glass: false),
        context: context,
        constraints: wide,
      );
      addTearDown(reference.dispose);
      final actual = buttons(flow);
      expect(actual, hasLength(2));
      expect(actual, buttons(reference));
    },
  );

  test(
    'prominent text falls back to its own filled appearance before iOS 26 and is ignored on Android',
    () {
      for (final platform in [1, 2]) {
        final context = ConfiguredButtonMeasurementContext(
          nativeButtonTypographyVersion: 1,
          nativeButtonIconMetricsVersion: 1,
          platform: platform,
          staticAppBarMeasurementVersion: 2,
          mappingVersion: platform == 1 ? 9 : 3,
          appBarButtonHostingVersion: 1,
          osMajorVersion: 25,
          osMinorVersion: 9,
          osPatchVersion: 0,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'fixture',
        );
        if (platform == 1) {
          // Before iOS 26 UIKit bar items have no prominent background: the
          // hosted control keeps its own appearance with `fill` as background.
          final fixture = _Fixture(
            const _ProminentTextBar(image: true, leading: false),
            context: context,
          );
          addTearDown(fixture.dispose);
          final original = fixture.engine.committedSnapshot.nodes.values
              .singleWhere((node) => node.viewType.value == 'AppBarIconButton');
          for (final fill in [Colors.blue, null]) {
            fixture.update(
              _ProminentTextBar(image: true, leading: false, fill: fill),
            );
            final properties =
                fixture.engine.committedSnapshot.nodes[original.id]!.properties;
            expect(properties['buttonHostedControl'], const NativeValue.int(1));
            expect(properties.containsKey('buttonIOSBarProminent'), isFalse);
            expect(
              properties.containsKey('buttonIOSBarSharesBackground'),
              isFalse,
            );
            expect(
              properties['buttonBackground'],
              fill == null ? null : NativeValue.color(fill.value),
            );
          }
        } else {
          final fixture = _Fixture(
            const _ProminentTextBar(
              image: true,
              leading: false,
              prominent: false,
            ),
            context: context,
          );
          addTearDown(fixture.dispose);
          final before = fixture.engine.committedSnapshot.nodes.values
              .singleWhere((node) => node.viewType.value == 'AppBarIconButton');
          fixture.update(
            const _ProminentTextBar(
              image: true,
              leading: false,
              fill: Colors.blue,
            ),
          );
          expect(
            fixture.engine.committedSnapshot.nodes[before.id]!.properties,
            before.properties,
          );
        }
      }
    },
  );

  test(
    'shared iOS foreground overrides both channels and clearing restores hosted defaults',
    () {
      const red = Color(0xffcc2211);
      const blue = Color(0xff1133cc);
      const green = Color(0xff228844);
      final fixture = _Fixture(const _SharedForegroundBar());
      addTearDown(fixture.dispose);
      NativeNode action() => fixture.engine.committedSnapshot.nodes.values
          .singleWhere((n) => n.viewType.value == 'AppBarIconButton');
      final identity = action().id;
      expect(
        action().properties['buttonIOSAppearance'],
        const NativeValue.int(1),
      );
      expect(action().properties['textColor'], isNull);
      expect(action().properties['buttonIconColor'], isNull);
      fixture.update(
        _SharedForegroundBar(
          ios: const IOSButtonStyle(foregroundColor: green),
          symbol: red,
          style: TextButton.styleFrom(foregroundColor: blue),
        ),
      );
      expect(action().properties['textColor'], NativeValue.color(green.value));
      expect(
        action().properties['buttonIconColor'],
        NativeValue.color(green.value),
      );
      fixture.update(
        _SharedForegroundBar(
          style: TextButton.styleFrom(foregroundColor: blue),
          symbol: red,
        ),
      );
      expect(action().properties['textColor'], NativeValue.color(blue.value));
      expect(
        action().properties['buttonIconColor'],
        NativeValue.color(red.value),
      );
      fixture.update(const _SharedForegroundBar());
      expect(action().id, identity);
      expect(action().properties['textColor'], isNull);
      expect(action().properties['buttonIconColor'], isNull);
    },
  );

  test(
    'generic Button retains native identity when adding and clearing shared iOS configuration',
    () {
      final fixture = _Fixture(
        Button(label: 'Save', onPressed: () {}),
        constraints: const BoxConstraints.tightFor(width: 120, height: 48),
      );
      addTearDown(fixture.dispose);
      final before = fixture.engine.committedSnapshot.nodes.values
          .singleWhere((n) => n.viewType.value == 'UIButton')
          .id;
      fixture.update(
        Button(
          label: 'Save',
          onPressed: () {},
          ios: const IOSButtonStyle(foregroundColor: Color(0xff228844)),
        ),
      );
      expect(
        fixture.engine.committedSnapshot.nodes[before]?.properties['textColor'],
        const NativeValue.color(0xff228844),
      );
      fixture.update(Button(label: 'Save', onPressed: () {}));
      expect(
        fixture.engine.committedSnapshot.nodes[before]?.properties['title'],
        const NativeValue.string('Save'),
      );
      expect(
        fixture
            .engine
            .committedSnapshot
            .nodes[before]
            ?.properties['buttonFamily'],
        isNull,
      );
    },
  );
  for (final platform in [1, 2]) {
    final context = ConfiguredButtonMeasurementContext(
      nativeButtonTypographyVersion: 1,
      nativeButtonIconMetricsVersion: 1,
      platform: platform,
      staticAppBarMeasurementVersion: 2,
      mappingVersion: platform == 1 ? 9 : 3,
      appBarButtonHostingVersion: 1,
      osMajorVersion: 27,
      osMinorVersion: 0,
      osPatchVersion: 0,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'fixture',
    );
    for (var variant = 0; variant < 7; variant++) {
      for (final leading in [false, true]) {
        test(
          'hosting variant $variant in ${leading ? "leading" : "actions"}, platform $platform',
          () {
            var old = 0;
            var current = 0;
            final first = _HostedButton(
              variant,
              key: const ValueKey('retained'),
              onPressed: () => old++,
            );
            final fixture = _Fixture(
              AppBar(
                leading: leading ? first : null,
                actions: leading ? [] : [first],
              ),
              context: context,
            );
            addTearDown(fixture.dispose);
            final item = fixture.engine.committedSnapshot.nodes.values
                .singleWhere((n) => n.viewType.value == 'AppBarIconButton');
            expect(item.dartFrame, isNull);
            expect(
              item.properties['buttonHostedControl'],
              variant == 3 || (variant >= 4 && platform == 1)
                  ? isNull
                  : const NativeValue.int(1),
            );
            if (variant == 0) {
              expect(
                item.properties['buttonHostedGeneric'],
                const NativeValue.bool(true),
              );
            }
            if (variant == 2) {
              expect(
                item.properties['title'],
                const NativeValue.string('Save'),
              );
              expect(
                item.properties['buttonIconTag'],
                NativeValue.int(platform == 1 ? 4 : 1),
              );
            }
            final event = NativeEventDescriptor(
              nodeId: item.id,
              eventType: 'onPressed',
            );
            fixture.root.dispatchEvent(event);
            expect(old, 1);
            final updated = _HostedButton(
              variant,
              key: const ValueKey('retained'),
              label: 'Share',
              onPressed: () => current++,
            );
            fixture.update(
              AppBar(
                leading: leading ? updated : null,
                actions: leading ? [] : [updated],
              ),
            );
            final next = fixture.engine.committedSnapshot.nodes[item.id]!;
            expect(next.properties['enabled'], const NativeValue.bool(true));
            fixture.root.dispatchEvent(event);
            expect(old, 1);
            expect(current, 1);
            final disabled = _HostedButton(
              variant,
              key: const ValueKey('retained'),
              label: 'Share',
            );
            fixture.update(
              AppBar(
                leading: leading ? disabled : null,
                actions: leading ? [] : [disabled],
              ),
            );
            fixture.root.dispatchEvent(event);
            expect(current, 1);
            expect(
              fixture
                  .engine
                  .committedSnapshot
                  .nodes[item.id]!
                  .properties['enabled'],
              const NativeValue.bool(false),
            );
            fixture.update(const AppBar());
            fixture.root.dispatchEvent(event);
            expect(current, 1);
            expect(
              fixture.engine.committedSnapshot.nodes.containsKey(item.id),
              false,
            );
          },
        );
      }
    }
    test('hosted rich image-label and control events, platform $platform', () {
      var presses = 0;
      var longPresses = 0;
      final focus = <bool>[];
      final hover = <bool>[];
      final fixture = _Fixture(
        AppBar(
          actions: [
            TextButton.icon(
              onPressed: () => presses++,
              onLongPress: () => longPresses++,
              onFocusChange: focus.add,
              onHover: hover.add,
              icon: const Icon.adaptive(
                material: Icons.save,
                sfSymbol: SFSymbols.squareAndArrowDown,
              ),
              label: const Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: 'Save '),
                    TextSpan(
                      text: 'document',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        context: context,
      );
      addTearDown(fixture.dispose);
      final item = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (n) => n.viewType.value == 'AppBarIconButton',
      );
      expect(
        item.properties['title'],
        const NativeValue.string('Save document'),
      );
      expect(
        item.properties['buttonAttributedTitle'],
        isA<NativeAttributedTextValue>(),
      );
      expect(
        item.properties['buttonIconTag'],
        NativeValue.int(platform == 1 ? 4 : 1),
      );
      expect(
        fixture.engine.committedSnapshot.nodes.values.where(
          (n) => ['UILabel', 'Icon', 'Text'].contains(n.viewType.value),
        ),
        isEmpty,
      );
      for (final name in ['onPressed', 'onLongPress']) {
        fixture.root.dispatchEvent(
          NativeEventDescriptor(nodeId: item.id, eventType: name),
        );
      }
      for (final name in ['buttonFocus', 'buttonHover']) {
        fixture.root.dispatchEvent(
          NativeEventDescriptor(nodeId: item.id, eventType: name),
          Uint8List.fromList([1]),
        );
        fixture.root.dispatchEvent(
          NativeEventDescriptor(nodeId: item.id, eventType: name),
          Uint8List.fromList([0]),
        );
      }
      expect(presses, 1);
      expect(longPresses, 1);
      expect(focus, [true, false]);
      expect(hover, [true, false]);
    });

    test(
      'mixed configured actions reorder without replacing native IDs, platform $platform',
      () {
        final fixture = _Fixture(
          AppBar(
            leading: _HostedButton(1, onPressed: () {}),
            actions: [
              for (var i = 0; i < 7; i++)
                _HostedButton(
                  i,
                  key: ValueKey(i),
                  label: 'Action $i',
                  onPressed: () {},
                ),
            ],
          ),
          context: context,
        );
        addTearDown(fixture.dispose);
        final before = fixture.engine.committedSnapshot.nodes.values
            .where((n) => n.viewType.value == 'AppBarIconButton')
            .map((n) => n.id)
            .toSet();
        final batch = fixture.update(
          AppBar(
            leading: _HostedButton(1, onPressed: () {}),
            actions: [
              for (var i = 6; i >= 0; i--)
                _HostedButton(
                  i,
                  key: ValueKey(i),
                  label: 'Action $i',
                  onPressed: () {},
                ),
            ],
          ),
        );
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
        expect(
          fixture.engine.committedSnapshot.nodes.values
              .where((n) => n.viewType.value == 'AppBarIconButton')
              .map((n) => n.id)
              .toSet(),
          before,
        );
      },
    );
  }

  test('native title styles compare by value', () {
    expect(
      const AndroidAppBarStyle(collapsingSize: AndroidCollapsingSize.large),
      const AndroidAppBarStyle(collapsingSize: AndroidCollapsingSize.large),
    );
    expect(
      const IOSAppBarStyle(
        largeTitleDisplayMode: IOSLargeTitleDisplayMode.always,
      ),
      const IOSAppBarStyle(
        largeTitleDisplayMode: IOSLargeTitleDisplayMode.always,
      ),
    );
    expect(
      const IOSAppBarStyle(),
      isNot(
        const IOSAppBarStyle(
          largeTitleDisplayMode: IOSLargeTitleDisplayMode.always,
        ),
      ),
    );
  });

  test('title tuning rejects contradictions before transport', () {
    for (final bar in <AppBar>[
      const AppBar(
        android: AndroidAppBarStyle(
          collapsingSize: AndroidCollapsingSize.large,
        ),
      ),
      const AppBar(
        ios: IOSAppBarStyle(
          largeTitleDisplayMode: IOSLargeTitleDisplayMode.always,
        ),
      ),
      const AppBar(titleSize: AppBarTitleSize.large, toolbarHeight: 100),
      const AppBar(
        titleSize: AppBarTitleSize.medium,
        android: AndroidAppBarStyle(
          collapsingSize: AndroidCollapsingSize.large,
        ),
      ),
    ]) {
      expect(() => _Fixture(bar), throwsArgumentError);
    }
  });

  test('Android default bars require independent fitting capability', () {
    const android = ConfiguredButtonMeasurementContext(
      nativeButtonTypographyVersion: 1,
      nativeButtonIconMetricsVersion: 1,
      platform: 2,
      staticAppBarMeasurementVersion: 0,
      mappingVersion: 3,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'fixture',
    );
    for (final size in AppBarTitleSize.values) {
      expect(
        () => _Fixture(
          Theme(
            data: const ThemeData(brightness: Brightness.light),
            child: AppBar(title: const Text('Documents'), titleSize: size),
          ),
          context: android,
          constraints: const BoxConstraints(maxWidth: 400, maxHeight: 800),
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'message',
            contains('AppBar intrinsic measurement'),
          ),
        ),
      );
    }
  });

  test('large iOS titles reject unsupported scroll composition', () {
    for (final body in <Widget>[
      const SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(width: 900, height: 100),
      ),
      const SingleChildScrollView(primary: false, child: SizedBox(height: 900)),
      const SingleChildScrollView(
        child: SizedBox(
          height: 600,
          child: SingleChildScrollView(child: SizedBox(height: 900)),
        ),
      ),
    ]) {
      expect(
        () => _Fixture(
          _ManagedScreen(
            behind: false,
            appBar: const AppBar(titleSize: AppBarTitleSize.large),
            body: body,
          ),
          constraints: const BoxConstraints.tightFor(width: 400, height: 800),
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'message',
            contains('one vertical primary'),
          ),
        ),
      );
    }
  });

  test('large title emits selection without overriding native typography', () {
    final fixture = _Fixture(
      const AppBar(title: Text('Documents'), titleSize: AppBarTitleSize.large),
    );
    final bar = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );
    expect(bar.properties['appBarTitleSize'], const NativeValue.int(2));
    expect(bar.properties.containsKey('appBarTitle.fontSize'), isFalse);
  });

  for (final platform in [1, 2]) {
    test('leading is a retained separate slot on platform $platform', () {
      final context = ConfiguredButtonMeasurementContext(
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        platform: platform,
        staticAppBarMeasurementVersion: 2,
        mappingVersion: platform == 1 ? 9 : 3,
        osMajorVersion: 27,
        osMinorVersion: 0,
        osPatchVersion: 0,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'fixture',
      );
      final fixture = _Fixture(
        AppBar(
          leading: _Action(key: const ValueKey('leading'), callback: () {}),
          actions: [_Action(key: const ValueKey('action'), callback: () {})],
          ios: const IOSAppBarStyle(
            actionGroups: [
              IOSBarActionGroup([ValueKey('action')]),
            ],
          ),
        ),
        context: context,
      );
      addTearDown(fixture.dispose);
      NativeNode bar() => fixture.engine.committedSnapshot.nodes.values
          .singleWhere((n) => n.viewType.value == 'AppBar');
      final leading = bar().properties['appBarLeadingId'];
      expect(leading, isNotNull);
      expect(
        fixture.engine.committedSnapshot.nodes.values.where(
          (n) => n.viewType.value == 'AppBarIconButton',
        ),
        hasLength(2),
      );
      fixture.update(
        AppBar(
          leading: _Action(
            key: const ValueKey('leading'),
            callback: () {},
            selected: true,
          ),
          automaticallyImplyLeading: false,
          actions: [_Action(key: const ValueKey('action'), callback: () {})],
        ),
      );
      expect(bar().properties['appBarLeadingId'], leading);
      expect(
        bar().properties[platform == 1
            ? 'appBarAutomaticallyImplyLeading'
            : 'appBarImpliedUp'],
        const NativeValue.bool(false),
      );
      fixture.update(const AppBar());
      expect(bar().properties.containsKey('appBarLeadingId'), isFalse);
      expect(
        bar().properties[platform == 1
            ? 'appBarAutomaticallyImplyLeading'
            : 'appBarImpliedUp'],
        NativeValue.bool(platform == 1),
      );
      expect(
        () => fixture.update(const AppBar(leadingWidth: 48)),
        throwsUnsupportedError,
      );
    });
  }
  test(
    'Android implied leading follows nearest page eligibility and explicit precedence',
    () {
      const android = ConfiguredButtonMeasurementContext(
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        platform: 2,
        staticAppBarMeasurementVersion: 2,
        mappingVersion: 3,
        metricContextSerial: 1,
        density: 1,
        locale: 'en',
        resourceIdentity: 'Android fixture',
      );
      final fixture = _Fixture(const AppBar(), context: android);
      addTearDown(fixture.dispose);
      for (final canPop in [false, true]) {
        for (final imply in [false, true]) {
          for (final explicit in [false, true]) {
            fixture.update(
              NavigationActivity(
                active: true,
                pageCanPop: !canPop,
                child: NavigationActivity(
                  active: true,
                  pageCanPop: canPop,
                  child: AppBar(
                    automaticallyImplyLeading: imply,
                    leading: explicit ? _Action(callback: () {}) : null,
                  ),
                ),
              ),
            );
            final bar = fixture.engine.committedSnapshot.nodes.values
                .singleWhere((node) => node.viewType.value == 'AppBar');
            expect(
              bar.properties['appBarImpliedUp'],
              NativeValue.bool(canPop && imply && !explicit),
            );
          }
        }
      }
    },
  );

  test(
    'leading callback replacement, disabled state and removal reject stale events',
    () {
      var old = 0;
      var current = 0;
      final fixture = _Fixture(AppBar(leading: _Action(callback: () => old++)));
      addTearDown(fixture.dispose);
      final item = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (node) => node.viewType.value == 'AppBarIconButton',
      );
      final event = NativeEventDescriptor(
        nodeId: item.id,
        eventType: 'onPressed',
      );
      final batch = fixture.update(
        AppBar(leading: _Action(callback: () => current++)),
      );
      expect(batch.mutations, isEmpty);
      fixture.root.dispatchEvent(event);
      expect(old, 0);
      expect(current, 1);
      fixture.update(const AppBar(leading: _Action(callback: null)));
      fixture.root.dispatchEvent(event);
      expect(current, 1);
      fixture.update(const AppBar());
      fixture.root.dispatchEvent(event);
      expect(current, 1);
    },
  );

  test(
    'failed AppBar reports once, withholds unrelated input and recovers',
    () {
      final fixture = _Fixture(
        const _ManagedScreen(
          behind: false,
          appBar: _RecoveryBar(),
          body: _RecoveryCounter(),
        ),
      );
      addTearDown(fixture.dispose);
      final states = fixture.elements.whereType<StatefulElement>();
      final bar = states
          .map((e) => e.state)
          .whereType<_RecoveryBarState>()
          .single;
      final counter = states
          .map((e) => e.state)
          .whereType<_RecoveryCounterState>()
          .single;
      final baseline = fixture.engine.committedSnapshot;
      final commits = fixture.transport.batches.length;
      var scheduled = 0;
      fixture.engine.dirtyQueue.onWorkScheduled = () => scheduled++;
      bar.change(true);
      expect(fixture.engine.flush, throwsUnsupportedError);
      final afterFailure = scheduled;
      for (var i = 0; i < 3; i++) {
        expect(fixture.engine.flush().isEmpty, isTrue);
      }
      expect(scheduled, afterFailure);
      counter.increment();
      fixture.engine.flush();
      expect(counter.count, 1);
      expect(fixture.engine.committedSnapshot, same(baseline));
      expect(fixture.transport.batches.length, commits);
      bar.change(false);
      fixture.engine.flush();
      expect(fixture.engine.dirtyQueue.hasUnresolvedBuildFailure, isFalse);
      expect(fixture.transport.batches.length, commits + 1);
      expect(fixture.engine.committedSnapshot.nodes.keys, baseline.nodes.keys);
      expect(
        fixture.engine.committedSnapshot.nodes.values.any(
          (node) => node.properties.values.contains(
            const NativeValue.string('count 1'),
          ),
        ),
        isTrue,
      );
    },
  );

  for (final recovery in [
    'measurement context',
    'subtree removal',
    'widget update',
  ]) {
    test('failed AppBar recovers through $recovery', () {
      final fixture = _Fixture(
        const _ManagedScreen(
          behind: false,
          appBar: _RecoveryBar(),
          body: _RecoveryCounter(),
        ),
      );
      addTearDown(fixture.dispose);
      final bar = fixture.elements
          .whereType<StatefulElement>()
          .map((element) => element.state)
          .whereType<_RecoveryBarState>()
          .single;
      bar.change(true);
      expect(fixture.engine.flush, throwsUnsupportedError);
      final commits = fixture.transport.batches.length;
      expect(fixture.engine.flush().isEmpty, isTrue);
      expect(fixture.transport.batches.length, commits);

      if (recovery == 'measurement context') {
        // Correct the input before an actual host-context invalidation.
        bar.invalid = false;
        fixture.root.updateMeasurementContext(
          const ConfiguredButtonMeasurementContext(
            platform: 1,
            mappingVersion: 9,
            metricContextSerial: 8,
            density: 2,
            locale: 'en',
            resourceIdentity: 'new-host-context',
            osMajorVersion: 27,
            osMinorVersion: 0,
            osPatchVersion: 0,
          ),
        );
        fixture.engine.flush();
      } else if (recovery == 'widget update') {
        bar.invalid = false;
        fixture.update(
          const _ManagedScreen(
            behind: false,
            appBar: _RecoveryBar(revision: 1),
            body: Text('updated'),
          ),
        );
      } else {
        fixture.update(const Text('replacement'));
      }
      expect(fixture.engine.dirtyQueue.hasUnresolvedBuildFailure, isFalse);
      expect(fixture.engine.committedSnapshot.isEmpty, isFalse);
    });
  }

  test('prominent fill is explicit and clearing retains identity', () {
    final fixture = _Fixture(const _StyledBar(null));
    addTearDown(fixture.dispose);
    final original = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBarIconButton',
    );
    for (final style in const [
      IOSBarItemStyle.prominent(fill: Colors.blue),
      IOSBarItemStyle.prominent(),
      IOSBarItemStyle.shared(),
      null,
    ]) {
      final batch = fixture.update(_StyledBar(style));
      expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
      final item = fixture.engine.committedSnapshot.nodes[original.id]!;
      if (style == const IOSBarItemStyle.prominent(fill: Colors.blue)) {
        expect(
          item.properties['buttonIconColor'],
          NativeValue.color(Colors.blue.value),
        );
        expect(item.properties.containsKey('textColor'), isFalse);
      } else if (style == const IOSBarItemStyle.prominent()) {
        expect(item.properties.containsKey('buttonIconColor'), isFalse);
        expect(item.properties.containsKey('textColor'), isFalse);
      } else {
        expect(item.properties, original.properties);
      }
    }
  });

  test('Android ignores every hosted iOS style including fill', () {
    const android = ConfiguredButtonMeasurementContext(
      nativeButtonTypographyVersion: 1,
      nativeButtonIconMetricsVersion: 1,
      platform: 2,
      staticAppBarMeasurementVersion: 2,
      mappingVersion: 3,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'fixture',
    );
    final fixture = _Fixture(const _StyledBar(null), context: android);
    addTearDown(fixture.dispose);
    for (final style in const [
      IOSBarItemStyle.shared(),
      IOSBarItemStyle.standalone(),
      IOSBarItemStyle.prominent(fill: Colors.blue),
      null,
    ]) {
      expect(fixture.update(_StyledBar(style)).mutations, isEmpty);
    }
  });

  for (final style in const [
    IOSBarItemStyle.shared(),
    IOSBarItemStyle.standalone(),
    IOSBarItemStyle.prominent(fill: Colors.blue),
  ]) {
    test('standalone rejects hosted case $style actionably', () {
      expect(
        () => _Fixture(
          IconButton(
            onPressed: () {},
            ios: style,
            icon: const Icon.adaptive(
              material: Icons.add,
              sfSymbol: SFSymbols.plus,
            ),
          ),
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (e) => e.message,
            'context',
            allOf(contains('AppBar'), contains('ios: IOSButtonStyle')),
          ),
        ),
      );
    });
  }

  test('standalone configurations compare by all values', () {
    const one = IOSButtonStyle(
      symbolSize: 24,
      foregroundStateColors: IOSButtonStateColors(disabled: Colors.red),
    );
    final two = IOSButtonStyle(
      symbolSize: 24,
      foregroundStateColors: IOSButtonStateColors(
        disabled: Color(Colors.red.value),
      ),
    );
    expect(one, two);
    expect(one.hashCode, two.hashCode);
    expect(one, isNot(const IOSButtonStyle(symbolSize: 25)));
    expect(
      const IOSButtonStateColors(disabled: Colors.red),
      isNot(const IOSButtonStateColors(selected: Colors.red)),
    );
  });

  const groups = [
    IOSBarActionGroup([ValueKey('a')]),
    IOSBarActionGroup([ValueKey('b'), ValueKey('c')]),
  ];
  test('group styles have ordered value equality', () {
    final a = IOSBarActionGroup(List<Key>.of([const ValueKey('a')]));
    final b = IOSBarActionGroup(List<Key>.of([const ValueKey('a')]));
    expect(a, b);
    expect(a.hashCode, b.hashCode);
    final first = IOSAppBarStyle(actionGroups: [a, groups[1]]);
    final same = IOSAppBarStyle(actionGroups: [b, groups[1]]);
    expect(first, same);
    expect(first.hashCode, same.hashCode);
    expect(first, isNot(IOSAppBarStyle(actionGroups: [groups[1], a])));
    expect(
      const IOSAppBarStyle(),
      isNot(const IOSAppBarStyle(actionGroups: [])),
    );
    expect(
      const IOSBarActionGroup([ValueKey('a'), ValueKey('b')]),
      isNot(const IOSBarActionGroup([ValueKey('b'), ValueKey('a')])),
    );
    for (final style in const [
      IOSBarItemStyle.shared(),
      IOSBarItemStyle.standalone(),
      IOSBarItemStyle.prominent(),
      IOSBarItemStyle.prominent(fill: Colors.blue),
    ]) {
      expect(style, style);
      expect(style.hashCode, style.hashCode);
    }
    expect(
      const IOSBarItemStyle.shared(),
      isNot(const IOSBarItemStyle.standalone()),
    );
    expect(
      const IOSBarItemStyle.standalone(),
      isNot(const IOSBarItemStyle.prominent()),
    );
    expect(
      const IOSBarItemStyle.prominent(),
      isNot(const IOSBarItemStyle.prominent(fill: Colors.blue)),
    );
  });

  for (final version in ['16.7.1', '25.0', '26.0', '27.1']) {
    final context = ConfiguredButtonMeasurementContext(
      platform: 1,
      mappingVersion: 5,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'UIKit/版本 任意文字/cache-only',
      osMajorVersion: int.parse(version.split('.').first),
      osMinorVersion: int.parse(version.split('.')[1]),
      osPatchVersion: version.split('.').length > 2
          ? int.parse(version.split('.')[2])
          : 0,
    );
    for (final entry in <String, Widget>{
      'IOSBarItemStyle.prominent true': const _GroupedBar(prominent: true),
      'IOSAppBarStyle.actionGroups': const _GroupedBar(groups: groups),
      'IOSBarItemStyle.standalone': const _GroupedBar(isolated: false),
    }.entries) {
      test('${entry.key} checks iOS $version before transport', () {
        if (int.parse(version.split('.').first) >= 26) {
          final fixture = _Fixture(entry.value, context: context);
          addTearDown(fixture.dispose);
        } else if (entry.key != 'IOSAppBarStyle.actionGroups') {
          // Before iOS 26 there is no bar-owned background: standalone has no
          // effect and a fill-less prominent item is the plain system item.
          final plain = _Fixture(const _GroupedBar(), context: context);
          addTearDown(plain.dispose);
          Map<String, NativeValue> first() => plain
              .engine
              .committedSnapshot
              .nodes
              .values
              .where((node) => node.viewType.value == 'AppBarIconButton')
              .first
              .properties;
          final expected = first();
          final published = plain.transport.batches.length;
          plain.update(entry.value);
          expect(plain.transport.batches.length, published);
          expect(first(), expected);
        } else {
          final plain = _Fixture(const _GroupedBar(), context: context);
          addTearDown(plain.dispose);
          final published = plain.transport.batches.length;
          expect(
            () => plain.update(entry.value),
            throwsA(
              isA<UnsupportedError>().having(
                (e) => e.message,
                'diagnostic',
                allOf(
                  contains(entry.key.split(' ').first),
                  contains('iOS 26'),
                  contains('iOS $version'),
                ),
              ),
            ),
          );
          expect(plain.transport.batches, hasLength(published));
        }
      });
    }
  }

  test('shared style needs no iOS 26 capability and emits no override', () {
    const old = ConfiguredButtonMeasurementContext(
      platform: 1,
      mappingVersion: 5,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'opaque pre-v10 host',
    );
    final fixture = _Fixture(const _StyledBar(null), context: old);
    addTearDown(fixture.dispose);
    expect(
      fixture.update(const _StyledBar(IOSBarItemStyle.shared())).mutations,
      isEmpty,
    );
  });

  test('unknown host version rejects requested grouping actionably', () {
    const unknown = ConfiguredButtonMeasurementContext(
      platform: 1,
      mappingVersion: 5,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity:
          'UIKit/Version 27.0 (Build fixture)/TextButton/system-default',
    );
    expect(
      () => _Fixture(const _GroupedBar(groups: groups), context: unknown),
      throwsA(
        isA<UnsupportedError>().having(
          (e) => e.message,
          'diagnostic',
          allOf(
            contains('IOSAppBarStyle.actionGroups'),
            contains('iOS 26'),
            contains('Rebuild/update'),
          ),
        ),
      ),
    );
  });

  test('Android rejects invalid partitions and contradictory isolation', () {
    const android = ConfiguredButtonMeasurementContext(
      nativeButtonTypographyVersion: 1,
      nativeButtonIconMetricsVersion: 1,
      platform: 2,
      staticAppBarMeasurementVersion: 2,
      mappingVersion: 3,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'Android/fixture',
    );
    for (final bar in const [
      _GroupedBar(
        groups: [
          IOSBarActionGroup([ValueKey('stale')]),
        ],
      ),
      _GroupedBar(
        groups: [
          IOSBarActionGroup([ValueKey('a'), ValueKey('b'), ValueKey('c')]),
        ],
        isolated: false,
      ),
    ]) {
      expect(() => _Fixture(bar, context: android), throwsArgumentError);
    }
  });

  test(
    'keyed iOS groups project through wrappers and clear without replacing actions',
    () {
      final fixture = _Fixture(
        const _GroupedBar(groups: groups, isolated: false),
      );
      addTearDown(fixture.dispose);
      final nodes = fixture.engine.committedSnapshot.nodes.values;
      final bar = nodes.singleWhere((node) => node.viewType.value == 'AppBar');
      expect(
        bar.properties['appBarIOSActionGroups'],
        const NativeValue.string('1,2'),
      );
      final items = nodes
          .where((node) => node.viewType.value == 'AppBarIconButton')
          .toList();
      expect(
        items.where(
          (node) =>
              node.properties['buttonIOSBarSharesBackground'] ==
              const NativeValue.bool(false),
        ),
        hasLength(1),
      );
      final before = items.map((node) => node.id).toSet();
      final batch = fixture.update(const _GroupedBar());
      expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
      final after = fixture.engine.committedSnapshot.nodes.values;
      expect(
        after
            .where((node) => node.viewType.value == 'AppBarIconButton')
            .map((node) => node.id)
            .toSet(),
        before,
      );
      expect(
        after.any(
          (node) =>
              node.properties.containsKey('appBarIOSActionGroups') ||
              node.properties.containsKey('buttonIOSBarSharesBackground'),
        ),
        isFalse,
      );
    },
  );

  test(
    'iOS group partition rejects missing, duplicate, unknown, reordered and empty keys',
    () {
      for (final invalid in const <List<IOSBarActionGroup>>[
        [],
        [IOSBarActionGroup([])],
        [
          IOSBarActionGroup([ValueKey('a'), ValueKey('b')]),
        ],
        [
          IOSBarActionGroup([ValueKey('a'), ValueKey('b'), ValueKey('d')]),
        ],
        [
          IOSBarActionGroup([ValueKey('a'), ValueKey('a'), ValueKey('c')]),
        ],
        [
          IOSBarActionGroup([ValueKey('b'), ValueKey('a'), ValueKey('c')]),
        ],
      ]) {
        expect(
          () => _Fixture(_GroupedBar(groups: invalid)),
          throwsArgumentError,
        );
      }
      expect(
        () => _Fixture(
          const _GroupedBar(
            groups: groups,
            keys: [null, ValueKey('b'), ValueKey('c')],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => _Fixture(
          const _GroupedBar(
            groups: [
              IOSBarActionGroup([ValueKey('a'), ValueKey('b'), ValueKey('c')]),
            ],
            isolated: false,
          ),
        ),
        throwsArgumentError,
      );
      final empty = _Fixture(const _GroupedBar(groups: [], keys: []));
      addTearDown(empty.dispose);
    },
  );

  test(
    'iOS-only group configuration leaves Android menu properties identical',
    () {
      const android = ConfiguredButtonMeasurementContext(
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        platform: 2,
        staticAppBarMeasurementVersion: 2,
        mappingVersion: 3,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'fixture',
      );
      final fixture = _Fixture(const _GroupedBar(), context: android);
      addTearDown(fixture.dispose);
      expect(
        fixture
            .update(const _GroupedBar(groups: groups, isolated: false))
            .mutations,
        isEmpty,
      );
    },
  );

  test('prominent emits only on iOS and clears without replacing actions', () {
    final fixture = _Fixture(
      const _GroupedBar(groups: groups, prominent: true, isolated: true),
    );
    addTearDown(fixture.dispose);
    final items = fixture.engine.committedSnapshot.nodes.values
        .where((node) => node.viewType.value == 'AppBarIconButton')
        .toList();
    expect(
      items.where(
        (node) =>
            node.properties['buttonIOSBarProminent'] ==
            const NativeValue.bool(true),
      ),
      hasLength(1),
    );
    final ids = items.map((node) => node.id).toSet();
    for (final value in [false, null, true, null]) {
      final batch = fixture.update(
        _GroupedBar(groups: groups, prominent: value),
      );
      expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
      final updated = fixture.engine.committedSnapshot.nodes.values
          .where((node) => node.viewType.value == 'AppBarIconButton')
          .toList();
      expect(updated.map((node) => node.id).toSet(), ids);
      expect(
        updated.where(
          (node) => node.properties.containsKey('buttonIOSBarProminent'),
        ),
        hasLength(value == true ? 1 : 0),
      );
      if (value == true) {
        expect(
          updated
              .singleWhere(
                (node) => node.properties.containsKey('buttonIOSBarProminent'),
              )
              .properties['buttonIOSBarProminent'],
          NativeValue.bool(value!),
        );
      }
    }
  });

  for (final platform in [1, 2]) {
    test(
      'prominent requires singleton explicit group on platform $platform',
      () {
        final context = platform == 1
            ? _context
            : const ConfiguredButtonMeasurementContext(
                nativeButtonTypographyVersion: 1,
                nativeButtonIconMetricsVersion: 1,
                platform: 2,
                staticAppBarMeasurementVersion: 2,
                mappingVersion: 3,
                metricContextSerial: 7,
                density: 2,
                locale: 'en',
                resourceIdentity: 'fixture',
              );
        final fixture = _Fixture(const _GroupedBar(), context: context);
        addTearDown(fixture.dispose);
        expect(
          () => fixture.update(
            const _GroupedBar(
              prominent: true,
              groups: [
                IOSBarActionGroup([
                  ValueKey('a'),
                  ValueKey('b'),
                  ValueKey('c'),
                ]),
              ],
            ),
          ),
          throwsA(
            isA<ArgumentError>().having(
              (e) => e.message,
              'parameter',
              contains('prominent'),
            ),
          ),
        );
        final valid = _Fixture(const _GroupedBar(), context: context);
        addTearDown(valid.dispose);
        for (final value in [true, false, null]) {
          final batch = valid.update(
            _GroupedBar(groups: groups, prominent: value, isolated: true),
          );
          if (platform == 2) expect(batch.mutations, isEmpty);
        }
      },
    );
  }

  test('prominent rejects older hosts without numeric OS metadata', () {
    const context = ConfiguredButtonMeasurementContext(
      platform: 1,
      mappingVersion: 5,
      metricContextSerial: 7,
      density: 2,
      locale: 'en',
      resourceIdentity: 'UIKit/Version 27.0',
    );
    expect(
      () => _Fixture(const _GroupedBar(prominent: true), context: context),
      throwsA(
        isA<UnsupportedError>().having(
          (e) => e.message,
          'diagnostic',
          allOf(contains('IOSBarItemStyle.prominent'), contains('v10')),
        ),
      ),
    );
  });

  test('matching group updates preserve keyed action identity on reorder', () {
    final fixture = _Fixture(const _GroupedBar(groups: groups));
    addTearDown(fixture.dispose);
    final before = fixture.engine.committedSnapshot.nodes.values
        .where((node) => node.viewType.value == 'AppBarIconButton')
        .map((node) => node.id)
        .toSet();
    final batch = fixture.update(
      const _GroupedBar(
        keys: [ValueKey('c'), ValueKey('a'), ValueKey('b')],
        groups: [
          IOSBarActionGroup([ValueKey('c'), ValueKey('a')]),
          IOSBarActionGroup([ValueKey('b')]),
        ],
      ),
    );
    expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
    expect(
      fixture.engine.committedSnapshot.nodes.values
          .where((node) => node.viewType.value == 'AppBarIconButton')
          .map((node) => node.id)
          .toSet(),
      before,
    );
  });

  test('bar item styling is rejected on a standalone button', () {
    expect(
      () => _Fixture(const _GroupedAction(shares: false)),
      throwsUnsupportedError,
    );
  });

  group('review findings 2026-10-21', () {
    test('state-colour-only IconButton overlays resolve every state', () {
      final cases = [
        (
          'focus',
          IconButton.styleFrom(focusColor: Colors.blue),
          WidgetState.focused,
        ),
        (
          'hover',
          IconButton.styleFrom(hoverColor: Colors.blue),
          WidgetState.hovered,
        ),
        (
          'highlight',
          IconButton.styleFrom(highlightColor: Colors.blue),
          WidgetState.pressed,
        ),
      ];
      for (final (name, style, state) in cases) {
        final overlay = style.overlayColor!;
        // No fallback colour exists: unspecified states keep the native default.
        expect(overlay.resolve({}), isNull, reason: name);
        expect(overlay.resolve({WidgetState.disabled}), isNull, reason: name);
        expect(overlay.resolve({state}), Colors.blue, reason: name);
        for (final other in [
          WidgetState.focused,
          WidgetState.hovered,
          WidgetState.pressed,
        ]) {
          if (other == state) continue;
          expect(overlay.resolve({other}), isNull, reason: '$name/$other');
        }
      }
    });

    test(
      'state-colour-only IconButton publishes native defaults when unpressed',
      () {
        final states = WidgetStatesController();
        addTearDown(states.dispose);
        final fixture = _Fixture(
          IconButton(
            onPressed: () {},
            statesController: states,
            style: IconButton.styleFrom(highlightColor: Colors.blue),
            icon: const Icon.adaptive(
              material: Icons.save,
              sfSymbol: SFSymbols.squareAndArrowDown,
            ),
          ),
        );
        addTearDown(fixture.dispose);
        expect(fixture.button.properties, isNot(contains('buttonOverlay')));
        states.update(WidgetState.pressed, true);
        fixture.engine.flush();
        expect(
          fixture.button.properties['buttonOverlay'],
          NativeValue.color(Colors.blue.value),
        );
        fixture.update(
          IconButton(
            onPressed: null,
            style: IconButton.styleFrom(hoverColor: Colors.blue),
            icon: const Icon.adaptive(
              material: Icons.save,
              sfSymbol: SFSymbols.squareAndArrowDown,
            ),
          ),
        );
        expect(fixture.button.properties, isNot(contains('buttonOverlay')));
      },
    );

    test(
      'constructor state colours publish native defaults outside their state',
      () {
        for (final (name, button) in [
          (
            'focus',
            (VoidCallback? onPressed) => IconButton(
              onPressed: onPressed,
              focusColor: Colors.blue,
              icon: const Icon.adaptive(
                material: Icons.save,
                sfSymbol: SFSymbols.squareAndArrowDown,
              ),
            ),
          ),
          (
            'hover',
            (VoidCallback? onPressed) => IconButton(
              onPressed: onPressed,
              hoverColor: Colors.blue,
              icon: const Icon.adaptive(
                material: Icons.save,
                sfSymbol: SFSymbols.squareAndArrowDown,
              ),
            ),
          ),
          (
            'highlight',
            (VoidCallback? onPressed) => IconButton(
              onPressed: onPressed,
              highlightColor: Colors.blue,
              icon: const Icon.adaptive(
                material: Icons.save,
                sfSymbol: SFSymbols.squareAndArrowDown,
              ),
            ),
          ),
        ]) {
          final fixture = _Fixture(button(() {}));
          expect(
            fixture.button.properties,
            isNot(contains('buttonOverlay')),
            reason: name,
          );
          fixture.update(button(null));
          expect(
            fixture.button.properties,
            isNot(contains('buttonOverlay')),
            reason: '$name disabled',
          );
          fixture.dispose();
        }
        final states = WidgetStatesController({WidgetState.pressed});
        addTearDown(states.dispose);
        final pressed = _Fixture(
          IconButton(
            onPressed: () {},
            statesController: states,
            highlightColor: Colors.blue,
            icon: const Icon.adaptive(
              material: Icons.save,
              sfSymbol: SFSymbols.squareAndArrowDown,
            ),
          ),
        );
        addTearDown(pressed.dispose);
        expect(
          pressed.button.properties['buttonOverlay'],
          NativeValue.color(Colors.blue.value),
        );
      },
    );

    test('compatible AppBar title updates enforce the creation contract', () {
      final fixture = _Fixture(const AppBar(title: Text('Native title')));
      addTearDown(fixture.dispose);
      NativeNode bar() => fixture.engine.committedSnapshot.nodes.values
          .singleWhere((node) => node.viewType.value == 'AppBar');
      Element title() =>
          fixture.elements.singleWhere((element) => element.widget is Text);
      final id = bar().id;
      final titleElement = title();
      final snapshot = fixture.engine.committedSnapshot;
      final batches = fixture.transport.batches.length;

      for (final invalid in const [
        Text.rich(TextSpan(text: 'Rich title')),
        Text('Native title', textAlign: TextAlign.center),
        Text('Native title', semanticsLabel: 'Spoken title'),
        Text('Two\nlines'),
      ]) {
        expect(
          () => fixture.update(AppBar(title: invalid)),
          throwsUnsupportedError,
          reason: '$invalid',
        );
        expect(fixture.engine.committedSnapshot, same(snapshot));
        expect(fixture.transport.batches.length, batches);
        expect(identical(title(), titleElement), isTrue);
        expect((title().widget as Text).data, 'Native title');
      }

      final valid = fixture.update(const AppBar(title: Text('Updated title')));
      expect(bar().id, id);
      expect(identical(title(), titleElement), isTrue);
      expect(
        bar().properties['appBarTitle.text'],
        const NativeValue.string('Updated title'),
      );
      expect(valid.mutations.whereType<CreateNodeMutation>(), isEmpty);
    });

    group('extracted AppBar uses the same managed-chrome ownership', () {
      for (final behind in [false, true]) {
        test('non-scroll body with explicit SafeArea, behind=$behind', () {
          final results = <String, (double, double)>{};
          for (final (name, appBar) in const [
            ('direct', AppBar(title: Text('Managed'))),
            ('extracted', _ExtractedBar()),
          ]) {
            MediaQueryData? media;
            final fixture = _Fixture(
              _ManagedScreen(
                appBar: appBar,
                behind: behind,
                body: _BodyMedia(capture: (value) => media = value),
              ),
              constraints: const BoxConstraints.tightFor(
                width: 400,
                height: 800,
              ),
            );
            final content = fixture.engine.committedSnapshot.nodes.values
                .singleWhere(
                  (node) =>
                      node.properties['text'] ==
                      const NativeValue.string('Body geometry'),
                );
            results[name] = (content.frame.top, media!.padding.top);
            fixture.dispose();
          }
          expect(results['direct'], (106.0, behind ? 106.0 : 0.0));
          expect(results['extracted'], results['direct']);
        });
      }

      test('primary scroll body fills the route under managed chrome', () {
        final frames = <String, (Rect, NativeValue?)>{};
        for (final (name, appBar) in const [
          ('direct', AppBar(title: Text('Managed'))),
          ('extracted', _ExtractedBar()),
        ]) {
          final fixture = _Fixture(
            _ManagedScreen(
              appBar: appBar,
              behind: false,
              body: const _ScrollBody(),
            ),
            constraints: const BoxConstraints.tightFor(width: 400, height: 800),
          );
          final scroll = fixture.engine.committedSnapshot.nodes.values
              .singleWhere((node) => node.viewType.value == 'UIScrollView');
          frames[name] = (scroll.frame, scroll.properties['contentScrollView']);
          fixture.dispose();
        }
        expect(frames['direct']!.$1, const Rect.fromLTWH(0, 0, 400, 800));
        expect(frames['direct']!.$2, const NativeValue.bool(true));
        expect(frames['extracted'], frames['direct']);
      });

      test(
        'chrome changes keep geometry and an extracted bar keeps its State',
        () {
          _statefulBarStates = 0;
          MediaQueryData? media;
          Widget screen(Widget appBar) => _ManagedScreen(
            appBar: appBar,
            behind: false,
            body: _BodyMedia(capture: (value) => media = value),
          );
          final fixture = _Fixture(
            screen(const _StatefulBar()),
            constraints: const BoxConstraints.tightFor(width: 400, height: 800),
          );
          addTearDown(fixture.dispose);
          double top() => fixture.engine.committedSnapshot.nodes.values
              .singleWhere(
                (node) =>
                    node.properties['text'] ==
                    const NativeValue.string('Body geometry'),
              )
              .frame
              .top;
          expect(_statefulBarStates, 1);
          expect((top(), media!.padding.top), (106.0, 0.0));

          fixture.update(screen(const _StatefulBar()));
          expect(_statefulBarStates, 1);
          expect((top(), media!.padding.top), (106.0, 0.0));

          fixture.update(screen(const AppBar(title: Text('Managed'))));
          expect((top(), media!.padding.top), (106.0, 0.0));

          // A generic top widget keeps the existing SafeArea slot contract.
          fixture.update(screen(const SizedBox(height: 40)));
          expect((top(), media!.padding.top), (146.0, 0.0));

          fixture.update(screen(const _ExtractedBar()));
          expect((top(), media!.padding.top), (106.0, 0.0));
        },
      );

      test('an extracted bar switching itself reclassifies the slot', () {
        MediaQueryData? media;
        final fixture = _Fixture(
          _ManagedScreen(
            appBar: const _SwitchingBar(),
            behind: false,
            body: _BodyMedia(capture: (value) => media = value),
          ),
          constraints: const BoxConstraints.tightFor(width: 400, height: 800),
        );
        addTearDown(fixture.dispose);
        double top() => fixture.engine.committedSnapshot.nodes.values
            .singleWhere(
              (node) =>
                  node.properties['text'] ==
                  const NativeValue.string('Body geometry'),
            )
            .frame
            .top;
        final state = _SwitchingBar.latest!;
        expect((top(), media!.padding.top), (106.0, 0.0));

        // Only the bar's own State rebuilds; Scaffold and its slot are not updated.
        state.toggle();
        fixture.engine.flush();
        expect((top(), media!.padding.top), (146.0, 0.0));

        state.toggle();
        fixture.engine.flush();
        expect((top(), media!.padding.top), (106.0, 0.0));
        expect(identical(_SwitchingBar.latest, state), isTrue);
      });
    });
  });

  test(
    'Android titles preserve unspecified native font fields and identity',
    () {
      const android = ConfiguredButtonMeasurementContext(
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 2,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'MDC fixture',
      );
      for (final size in AppBarTitleSize.values) {
        final fixture = _Fixture(
          AppBar(titleSize: size, title: const Text('Native title')),
          context: android,
          constraints: const BoxConstraints(maxWidth: 400, maxHeight: 800),
        );
        NativeNode bar() => fixture.engine.committedSnapshot.nodes.values
            .singleWhere((node) => node.viewType.value == 'AppBar');
        final id = bar().id;
        for (final field in [
          'fontSize',
          'fontWeight',
          'fontStyle',
          'fontFamily',
        ]) {
          expect(bar().properties.containsKey('appBarTitle.$field'), isFalse);
        }
        fixture.update(
          AppBar(
            titleSize: size,
            title: const Text(
              'Native title',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        );
        expect(
          bar().properties['appBarTitle.fontWeight'],
          const NativeIntValue(700),
        );
        for (final field in ['fontSize', 'fontStyle', 'fontFamily']) {
          expect(bar().properties.containsKey('appBarTitle.$field'), isFalse);
        }
        final cleared = fixture.update(
          AppBar(titleSize: size, title: const Text('Native title')),
        );
        expect(bar().id, id);
        expect(bar().properties.containsKey('appBarTitle.fontWeight'), isFalse);
        expect(cleared.mutations.whereType<CreateNodeMutation>(), isEmpty);
        fixture.dispose();
      }
    },
  );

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

  test(
    'iOS managed chrome reserves static body top and preserves identity',
    () {
      MediaQueryData? bodyMedia;
      final body = _BodyMedia(
        capture: (media) => bodyMedia = media,
        wrapSafeArea: false,
      );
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
            node.properties['text'] ==
            const NativeValue.string('Body geometry'),
      );
      expect(bar.hasNativeOwnedGeometry, isTrue);
      expect(content.frame.top, 106);
      expect(bodyMedia!.padding.top, 0);
      expect(bodyMedia!.viewPadding.top, 0);
      expect(bodyMedia!.padding.bottom, 34);

      fixture.update(_ManagedScreen(body: body, behind: true));
      expect(
        fixture.engine.committedSnapshot[bar.id]!.hasNativeOwnedGeometry,
        isTrue,
      );
      expect(fixture.engine.committedSnapshot[content.id]!.frame.top, 0);
      expect(bodyMedia!.padding.top, 106);
      expect(bodyMedia!.viewPadding.top, 106);

      fixture.update(_ManagedScreen(body: body, behind: false));
      expect(fixture.engine.committedSnapshot[content.id]!.frame.top, 106);
      expect(bodyMedia!.padding.top, 0);
    },
  );

  test('retained iOS body changes clearance when primary scroll opts out', () {
    Widget screen(bool? primary) => _ManagedScreen(
      behind: false,

      body: SingleChildScrollView(
        primary: primary,

        child: const SizedBox(height: 900),
      ),
    );
    final fixture = _Fixture(
      screen(null),
      constraints: const BoxConstraints.tightFor(width: 400, height: 800),
    );
    addTearDown(fixture.dispose);

    NativeNode scroll() => fixture.engine.committedSnapshot.nodes.values
        .singleWhere((node) => node.viewType.value == 'UIScrollView');
    final id = scroll().id;
    expect(scroll().frame, const Rect.fromLTWH(0, 0, 400, 800));
    expect(
      scroll().properties['contentScrollView'],
      const NativeBoolValue(true),
    );

    fixture.update(screen(false));
    expect(scroll().id, id);
    expect(scroll().frame, const Rect.fromLTWH(0, 106, 400, 694));
    expect(scroll().properties['contentScrollView'], isNull);

    fixture.update(screen(null));
    expect(scroll().id, id);
    expect(scroll().frame, const Rect.fromLTWH(0, 0, 400, 800));
    expect(
      scroll().properties['contentScrollView'],
      const NativeBoolValue(true),
    );
  });

  test(
    'direct multiline editor designates and retires the same native view',
    () {
      const editor = TextField(
        autocorrect: true,
        autofocus: true,
        maxLines: null,
        decoration: InputDecoration(
          hintText: 'Start writing...',
          contentPadding: EdgeInsets.all(16),
          border: InputBorder.none,
        ),
      );
      const capabilities = ConfiguredButtonMeasurementContext(
        platform: 1,
        mappingVersion: 9,
        appBarButtonHostingVersion: 2,
        appBarContentVersion: 5,
        osMajorVersion: 26,
        osMinorVersion: 4,
        osPatchVersion: 0,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'UIKit/fixture',
      );
      final fixture = _Fixture(
        const _ManagedScreen(body: editor, behind: false),
        constraints: const BoxConstraints.tightFor(width: 400, height: 800),
        context: capabilities,
      );
      addTearDown(fixture.dispose);

      NativeNode nativeEditor(_Fixture fixture) => fixture
          .engine
          .committedSnapshot
          .nodes
          .values
          .singleWhere((node) => node.viewType.value == 'NativelyTextView');

      final initial = nativeEditor(fixture);
      expect(initial.frame.top, 0);
      expect(
        initial.properties['contentScrollView'],
        const NativeValue.bool(true),
      );

      fixture.update(const _ManagedScreen(body: editor, behind: true));
      expect(nativeEditor(fixture).id, initial.id);
      expect(nativeEditor(fixture).frame, initial.frame);
      expect(nativeEditor(fixture).properties['contentScrollView'], isNull);

      fixture.update(const _ManagedScreen(body: editor, behind: false));
      expect(nativeEditor(fixture).id, initial.id);
      expect(
        nativeEditor(fixture).properties['contentScrollView'],
        const NativeValue.bool(true),
      );

      fixture.update(
        const _ManagedScreen(
          behind: false,

          body: SingleChildScrollView(child: editor),
        ),
      );
      final outer = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (node) => node.viewType.value == 'UIScrollView',
      );
      expect(
        outer.properties['contentScrollView'],
        const NativeValue.bool(true),
      );
      expect(nativeEditor(fixture).properties['contentScrollView'], isNull);

      final older = _Fixture(
        const _ManagedScreen(body: editor, behind: false),
        constraints: const BoxConstraints.tightFor(width: 400, height: 800),
      );
      addTearDown(older.dispose);
      expect(nativeEditor(older).properties['contentScrollView'], isNull);

      final android = _Fixture(
        const _ManagedScreen(body: editor, behind: false),
        constraints: const BoxConstraints.tightFor(width: 400, height: 800),
        context: const ConfiguredButtonMeasurementContext(
          platform: 2,
          mappingVersion: 3,
          staticAppBarMeasurementVersion: 2,
          appBarContentVersion: 5,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'Android/fixture',
        ),
      );
      addTearDown(android.dispose);
      expect(
        android.engine.committedSnapshot.nodes.values.any(
          (node) => node.properties.containsKey('contentScrollView'),
        ),
        isFalse,
      );
    },
  );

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

  test(
    'shared Material sheet replaces and retires its nested scroll candidate',
    () {
      final fixture = _Fixture(
        const _SheetScrollCandidates(firstPrimary: true),
        constraints: const BoxConstraints.tightFor(width: 400, height: 800),
        context: const ConfiguredButtonMeasurementContext(
          platform: 2,
          mappingVersion: 3,
          metricContextSerial: 1,
          density: 2,
          locale: 'en',
          resourceIdentity: 'Android/sheet',
        ),
      );
      addTearDown(fixture.dispose);

      List<NativeNode> scrolls() => fixture
          .engine
          .committedSnapshot
          .nodes
          .values
          .where(
            (node) =>
                ['UIScrollView', 'ScrollView'].contains(node.viewType.value),
          )
          .toList();

      final initial = scrolls();
      expect(initial, hasLength(2));
      expect(initial.map((node) => node.properties['contentScrollView']), [
        const NativeValue.bool(true),
        null,
      ]);
      final originalFrames = initial.map((node) => node.frame).toList();

      fixture.update(const _SheetScrollCandidates(firstPrimary: false));
      final replaced = scrolls();
      expect(replaced.map((node) => node.id), initial.map((node) => node.id));
      expect(replaced.map((node) => node.frame), originalFrames);
      expect(replaced.map((node) => node.properties['contentScrollView']), [
        null,
        const NativeValue.bool(true),
      ]);

      fixture.update(
        const _SheetScrollCandidates(firstPrimary: true, shared: false),
      );
      final omitted = scrolls();
      expect(omitted.map((node) => node.properties['contentScrollView']), [
        null,
        null,
      ]);
      expect(omitted.map((node) => node.frame), originalFrames);
      expect(
        omitted.map((node) => node.id).toSet(),
        isNot(contains(initial.first.id)),
      );
    },
  );

  test('only the selected IndexedStack branch offers a primary scroll', () {
    Widget screen(int? index) {
      return _ManagedScreen(
        behind: false,
        appBar: const AppBar(
          titleSize: AppBarTitleSize.large,
          title: Text('Managed'),
        ),

        body: IndexedStack(
          index: index,
          sizing: StackFit.expand,
          textDirection: TextDirection.ltr,

          children: const [
            SingleChildScrollView(child: SizedBox(height: 900)),

            SingleChildScrollView(child: SizedBox(height: 1000)),
          ],
        ),
      );
    }

    final fixture = _Fixture(
      screen(0),
      constraints: const BoxConstraints.tightFor(width: 400, height: 800),
    );
    addTearDown(fixture.dispose);
    List<NativeNode> scrolls() => fixture.engine.committedSnapshot.nodes.values
        .where((node) => node.viewType.value == 'UIScrollView')
        .toList();

    final before = scrolls();
    expect(before.map((node) => node.properties['contentScrollView']), [
      const NativeValue.bool(true),
      null,
    ]);

    fixture.update(screen(1));
    final switched = scrolls();
    expect(switched.map((node) => node.id), before.map((node) => node.id));
    expect(switched.map((node) => node.properties['contentScrollView']), [
      null,
      const NativeValue.bool(true),
    ]);

    fixture.update(screen(null));
    expect(scrolls().map((node) => node.properties['contentScrollView']), [
      null,
      null,
    ]);
  });

  test('Android branch large AppBars retain two independent envelopes', () {
    Widget screen(int index) {
      return Scaffold(
        body: IndexedStack(
          index: index,
          sizing: StackFit.expand,
          textDirection: TextDirection.ltr,

          children: const [
            Scaffold(
              appBar: AppBar(title: Text('Feed'), titleSize: .large),

              body: SingleChildScrollView(child: SizedBox(height: 900)),
            ),

            Scaffold(
              appBar: AppBar(title: Text('Saved'), titleSize: .large),

              body: SingleChildScrollView(child: SizedBox(height: 1000)),
            ),
          ],
        ),
      );
    }

    final fixture = _Fixture(
      screen(0),
      constraints: const BoxConstraints.tightFor(width: 400, height: 800),
      context: const ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 3,
        metricContextSerial: 1,
        density: 2,
        locale: 'en',
        resourceIdentity: 'branch-appbars',
      ),
    );
    addTearDown(fixture.dispose);

    List<NativeNode> envelopes() => fixture
        .engine
        .committedSnapshot
        .nodes
        .values
        .where((node) => node.viewType.value == 'AppBarEnvelope')
        .toList();

    bool hidden(NativeNode node) {
      final snapshot = fixture.engine.committedSnapshot;
      for (NativeNode? current = node; current != null;) {
        if (current.properties['hidden'] == const NativeValue.bool(true)) {
          return true;
        }
        final parent = current.parentId;
        current = parent == null ? null : snapshot[parent];
      }
      return false;
    }

    final original = envelopes();
    expect(original, hasLength(2));
    expect(original.map(hidden), [false, true]);
    fixture.update(screen(1));
    final switched = envelopes();
    expect(switched.map((node) => node.id), original.map((node) => node.id));
    expect(switched.map(hidden), [true, false]);
  });

  test('lazy range shifts leave retained primary layout nodes clean', () {
    final controller = ScrollController();
    var rootWalks = 0;
    final fixture = _Fixture(
      _VisitCounter(
        onVisit: () => rootWalks++,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 100000,
            itemExtent: 50,
            itemBuilder: (_, index) => ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 20,
              itemExtent: 50,
              itemBuilder: (_, index) => const Text('Item'),
            ),
          ),
        ),
      ),
      constraints: const BoxConstraints.tightFor(width: 400, height: 850),
    );
    addTearDown(fixture.dispose);
    for (final offset in [200.0, 400.0, 600.0]) {
      final retained = fixture.elements
          .where((element) => element.widget is NativelyPrimaryScroll)
          .cast<LayoutElement>()
          .toList();
      rootWalks = 0;
      controller.jumpTo(offset);
      expect(rootWalks, 0, reason: 'range changes must not walk the root');
      // Range reconciliation is synchronous; layout has not run yet. Existing
      // primary wrappers did not change configuration or constraints.
      expect(
        retained
            .where((element) => element.isActive)
            .where((element) => element.layoutNode.needsLayout),
        isEmpty,
      );
      fixture.engine.flush();
    }
  });

  test(
    'platform changes invalidate primary layout, metric-only changes do not',
    () {
      final fixture = _Fixture(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(child: SizedBox(height: 1200)),
        ),
      );
      addTearDown(fixture.dispose);
      final primary = fixture.elements
          .where((element) => element.widget is NativelyPrimaryScroll)
          .cast<LayoutElement>()
          .single;
      fixture.root.updateMeasurementContext(
        const ConfiguredButtonMeasurementContext(
          platform: 1,
          mappingVersion: 9,
          metricContextSerial: 8,
          density: 2,
          locale: 'en',
          resourceIdentity: 'fixture',
        ),
      );
      expect(primary.layoutNode.needsLayout, isFalse);
      fixture.root.updateMeasurementContext(
        const ConfiguredButtonMeasurementContext(
          nativeButtonTypographyVersion: 1,
          nativeButtonIconMetricsVersion: 1,
          platform: 2,
          staticAppBarMeasurementVersion: 2,
          mappingVersion: 3,
          metricContextSerial: 9,
          density: 2,
          locale: 'en',
          resourceIdentity: 'fixture',
        ),
      );
      expect(primary.layoutNode.needsLayout, isTrue);
      fixture.engine.flush();
    },
  );

  test('large title rejects a nested scroll entering the lazy window', () {
    final fixture = _Fixture(
      _ManagedScreen(
        behind: false,
        appBar: const AppBar(titleSize: AppBarTitleSize.large),
        body: ListView.builder(
          itemCount: 100000,
          itemExtent: 50,
          itemBuilder: (_, index) => index < 100
              ? const Text('Plain')
              : ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: 20,
                  itemExtent: 50,
                  itemBuilder: (_, index) => const Text('Nested'),
                ),
        ),
      ),
      constraints: const BoxConstraints.tightFor(width: 400, height: 850),
    );
    addTearDown(fixture.dispose);
    final scroll = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'UIScrollView',
    );
    final payload = ByteData(8)..setFloat64(0, 6000, Endian.little);
    fixture.root.dispatchEvent(
      NativeEventDescriptor(nodeId: scroll.id, eventType: 'scroll'),
      payload.buffer.asUint8List(),
    );
    expect(() => fixture.engine.flush(), throwsUnsupportedError);
  });

  test('iOS tab pages keep padding inside their full primary viewport', () {
    const media = MediaQueryData(
      size: Size(390, 844),
      padding: EdgeInsets.only(top: 47, bottom: 83),
      viewPadding: EdgeInsets.only(top: 47, bottom: 83),
    );
    for (final (major, padding, automatic, contentHeight) in const [
      (26, EdgeInsets.all(20), true, 640.0),
      (26, null, true, 600.0),
      (18, null, false, 730.0),
    ]) {
      final fixture = _Fixture(
        MediaQuery(
          data: media,

          child: NavigationActivity(
            active: true,
            isTabPage: true,

            child: ListView(
              padding: padding,

              children: const [SizedBox(height: 600)],
            ),
          ),
        ),
        constraints: const BoxConstraints.tightFor(width: 390, height: 844),
        context: ConfiguredButtonMeasurementContext(
          platform: 1,
          osMajorVersion: major,
          osMinorVersion: 0,
          osPatchVersion: 0,
          mappingVersion: 9,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'UIKit tab geometry fixture',
        ),
      );
      final scroll = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (node) => node.viewType.value == 'UIScrollView',
      );
      expect(scroll.frame, const Rect.fromLTWH(0, 0, 390, 844));
      expect(
        scroll.properties['contentScrollView'],
        automatic ? const NativeValue.bool(true) : isNull,
      );
      expect(
        scroll.properties['contentHeight'],
        NativeValue.double(contentHeight),
      );
      fixture.dispose();
    }
  });

  test('primary selection follows candidate mount and removal', () {
    final fixture = _Fixture(
      const _SelectionChanges(first: false),
      constraints: const BoxConstraints.tightFor(width: 400, height: 850),
    );
    addTearDown(fixture.dispose);
    final second = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'UIScrollView',
    );
    expect(
      second.properties['contentScrollView'],
      const NativeValue.bool(true),
    );
    fixture.update(const _SelectionChanges());
    expect(
      fixture
          .engine
          .committedSnapshot[second.id]!
          .properties['contentScrollView'],
      isNull,
    );
    fixture.update(const _SelectionChanges(first: false));
    expect(
      fixture
          .engine
          .committedSnapshot[second.id]!
          .properties['contentScrollView'],
      const NativeValue.bool(true),
    );
  });

  test('primary selection follows retained keyed branch order', () {
    final fixture = _Fixture(
      const _SelectionChanges(),
      constraints: const BoxConstraints.tightFor(width: 400, height: 850),
    );
    addTearDown(fixture.dispose);
    final first = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) =>
          node.properties['contentScrollView'] == const NativeValue.bool(true),
    );
    fixture.update(const _SelectionChanges(reversed: true));
    expect(
      fixture
          .engine
          .committedSnapshot[first.id]!
          .properties['contentScrollView'],
      isNull,
    );
    expect(
      fixture.engine.committedSnapshot.nodes.values.where(
        (node) =>
            node.properties['contentScrollView'] ==
            const NativeValue.bool(true),
      ),
      hasLength(1),
    );
  });

  test('primary selection follows managed AppBar insertion and removal', () {
    final fixture = _Fixture(
      const _SelectionChanges(first: false, bar: false),
      constraints: const BoxConstraints.tightFor(width: 400, height: 850),
    );
    addTearDown(fixture.dispose);
    final scroll = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'UIScrollView',
    );
    expect(scroll.properties['contentScrollView'], isNull);
    fixture.update(const _SelectionChanges(first: false));
    expect(
      fixture
          .engine
          .committedSnapshot[scroll.id]!
          .properties['contentScrollView'],
      const NativeValue.bool(true),
    );
    fixture.update(const _SelectionChanges(first: false, bar: false));
    expect(
      fixture
          .engine
          .committedSnapshot[scroll.id]!
          .properties['contentScrollView'],
      isNull,
    );
  });

  test('retained scrolls validate a change to large-title configuration', () {
    final fixture = _Fixture(
      const _SelectionChanges(),
      constraints: const BoxConstraints.tightFor(width: 400, height: 850),
    );
    addTearDown(fixture.dispose);
    expect(
      () => fixture.update(const _SelectionChanges(large: true)),
      throwsUnsupportedError,
    );
  });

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
    final bars = fixture.elements.where(isManagedAppBarElement).toList();
    final primary = fixture.elements
        .where((element) => element.widget is NativelyPrimaryScroll)
        .cast<LayoutElement>()
        .toList();
    invalidateNativelyPrimaryScrolls(bars.first);
    expect(primary.first.layoutNode.needsLayout, isTrue);
    expect(primary.last.layoutNode.needsLayout, isFalse);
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
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        platform: 2,
        staticAppBarMeasurementVersion: 2,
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
    expect(current.properties['appBarDirection'], const NativeValue.int(0));
    expect(batch.mutations, isNotEmpty);
  });

  test('retained AppBar title tracks ambient direction changes', () {
    const bar = AppBar(
      title: Text('Native actions'),
      actions: [
        IconButton(
          onPressed: null,
          icon: Icon.adaptive(
            material: Icons.save,
            sfSymbol: SFSymbols.squareAndArrowDown,
          ),
        ),
      ],
    );
    final fixture = _Fixture(
      const Directionality(textDirection: TextDirection.ltr, child: bar),
    );
    addTearDown(fixture.dispose);
    final original = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );
    expect(original.properties['appBarDirection'], const NativeValue.int(1));

    fixture.update(
      const Directionality(textDirection: TextDirection.rtl, child: bar),
    );
    final current = fixture.engine.committedSnapshot.nodes[original.id]!;
    expect(current.properties['appBarDirection'], const NativeValue.int(0));
  });

  test('titleless AppBar publishes and tracks ambient bar direction', () {
    // Both hosts read the bar direction from `appBarDirection`. Without a title, an RTL
    // environment must still mirror leading and action items.
    const bar = AppBar(
      leading: IconButton(
        onPressed: null,
        icon: Icon.adaptive(
          material: Icons.more_horiz,
          sfSymbol: SFSymbols.ellipsis,
        ),
      ),
    );
    final fixture = _Fixture(
      const Directionality(textDirection: TextDirection.rtl, child: bar),
    );
    addTearDown(fixture.dispose);
    final original = fixture.engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'AppBar',
    );
    expect(original.properties.containsKey('appBarTitle.text'), isFalse);
    expect(original.properties['appBarDirection'], const NativeValue.int(0));

    fixture.update(
      const Directionality(textDirection: TextDirection.ltr, child: bar),
    );
    final current = fixture.engine.committedSnapshot.nodes[original.id]!;
    expect(current.properties['appBarDirection'], const NativeValue.int(1));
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
        icon: const Icon.adaptive(
          material: Icons.save,
          sfSymbol: SFSymbols.squareAndArrowDown,
        ),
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
      IconButton(
        onPressed: () {},
        icon: const Icon.adaptive(
          material: Icons.save,
          sfSymbol: SFSymbols.squareAndArrowDown,
        ),
      ),
      IconButton.filled(
        onPressed: () {},
        icon: const Icon.adaptive(
          material: Icons.save,
          sfSymbol: SFSymbols.squareAndArrowDown,
        ),
      ),
      IconButton.filledTonal(
        onPressed: () {},
        icon: const Icon.adaptive(
          material: Icons.save,
          sfSymbol: SFSymbols.squareAndArrowDown,
        ),
      ),
      IconButton.outlined(
        onPressed: () {},
        icon: const Icon.adaptive(
          material: Icons.save,
          sfSymbol: SFSymbols.squareAndArrowDown,
        ),
      ),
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
        icon: const Icon.adaptive(
          material: Icons.save,
          sfSymbol: SFSymbols.squareAndArrowDown,
        ),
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

  for (final parameter in ['style', 'padding']) {
    test('old host projects action $parameter as a system item', () {
      final fixture = _Fixture(
        AppBar(
          actions: [
            IconButton(
              onPressed: () {},
              style: parameter == 'style' ? const ButtonStyle() : null,
              padding: parameter == 'padding' ? EdgeInsets.zero : null,

              icon: const Icon.adaptive(
                material: Icons.save,
                sfSymbol: SFSymbols.squareAndArrowDown,
              ),
            ),
          ],
        ),
        context: const ConfiguredButtonMeasurementContext(
          platform: 1,
          mappingVersion: 8,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'old-host',
          osMajorVersion: 27,
          osMinorVersion: 0,
          osPatchVersion: 0,
        ),
      );
      addTearDown(fixture.dispose);
      final item = fixture.engine.committedSnapshot.nodes.values.singleWhere(
        (node) => node.viewType.value == 'AppBarIconButton',
      );
      expect(item.properties['buttonHostedControl'], isNull);
    });
  }

  test(
    'title and action keys are independent; unavailable prominent tint fails before commit',
    () {
      final fixture = _Fixture(
        AppBar(
          title: const Text('Title', key: ValueKey('same')),
          actions: [
            IconButton(
              key: const ValueKey('same'),
              onPressed: () {},
              icon: const Icon.adaptive(
                material: Icons.save,
                sfSymbol: SFSymbols.squareAndArrowDown,
              ),
            ),
          ],
        ),
        context: const ConfiguredButtonMeasurementContext(
          platform: 1,
          mappingVersion: 9,
          appBarButtonHostingVersion: 1,
          osMajorVersion: 26,
          osMinorVersion: 4,
          osPatchVersion: 0,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'UIKit host v1',
        ),
      );
      addTearDown(fixture.dispose);
      final committed = fixture.engine.committedSnapshot;
      expect(
        () => fixture.update(
          AppBar(
            actions: [
              IconButton(
                ios: const IOSBarItemStyle.prominent(),
                color: const Color(0xff123456),
                onPressed: () {},
                icon: const Icon.adaptive(
                  material: Icons.save,
                  sfSymbol: SFSymbols.squareAndArrowDown,
                ),
              ),
            ],
          ),
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'capability',
            contains('AppBar button hosting ABI v2'),
          ),
        ),
      );
      expect(fixture.engine.committedSnapshot, same(committed));
    },
  );

  test(
    'bar follows ambient direction while title direction stays text-only',
    () {
      // The bar always follows ambient direction (`appBarDirection`); an
      // explicit title direction applies only to the title text.
      // UIKit owns iOS bar geometry; Android static bars are also measured,
      // and that request must carry the same direction and title.
      const android = ConfiguredButtonMeasurementContext(
        platform: 2,
        mappingVersion: 3,
        staticAppBarMeasurementVersion: 3,
        appBarButtonHostingVersion: 1,
        appBarContentVersion: 1,
        nativeButtonTypographyVersion: 1,
        nativeButtonIconMetricsVersion: 1,
        metricContextSerial: 7,
        density: 2,
        locale: 'en',
        resourceIdentity: 'fixture',
      );
      for (final context in [_context, android]) {
        final calls = <String>[];
        Widget bar(
          int generation,
          TextDirection ambient, {
          String? title,
          TextDirection? titleDirection,
        }) => Directionality(
          textDirection: ambient,
          child: AppBar(
            title: title == null
                ? null
                : Text(title, textDirection: titleDirection),
            leading: IconButton(
              onPressed: () => calls.add('leading $generation'),
              icon: const Icon.adaptive(
                material: Icons.more_horiz,
                sfSymbol: SFSymbols.ellipsis,
              ),
            ),
            actions: [
              IconButton(
                onPressed: () => calls.add('action $generation'),
                icon: const Icon.adaptive(
                  material: Icons.add,
                  sfSymbol: SFSymbols.plus,
                ),
              ),
            ],
          ),
        );

        var generation = 0;
        final fixture = _Fixture(
          bar(generation, TextDirection.ltr),
          context: context,
        );
        NativeNode node() => fixture.engine.committedSnapshot.nodes.values
            .singleWhere((node) => node.viewType.value == 'AppBar');
        List<NativeNode> buttons() => fixture
            .engine
            .committedSnapshot
            .nodes
            .values
            .where((node) => node.viewType.value == 'AppBarIconButton')
            .toList();
        final barId = node().id;
        final buttonIds = buttons().map((node) => node.id).toSet();
        expect(buttonIds, hasLength(2));

        void expectBar(
          int direction, {
          String? title,
          TextDirection? titleDirection,
        }) {
          final current = node();
          expect(current.id, barId);
          expect(
            current.properties['appBarDirection'],
            NativeValue.int(direction),
          );
          expect(
            current.properties['appBarTitle.textDirection'],
            titleDirection == null
                ? isNull
                : NativeValue.int(titleDirection == TextDirection.rtl ? 0 : 1),
          );
          final titleKeys = current.properties.keys
              .where((key) => key.startsWith('appBarTitle.'))
              .toSet();
          if (title == null) {
            expect(titleKeys, isEmpty);
          } else {
            expect(
              current.properties['appBarTitle.text'],
              NativeValue.string(title),
            );
          }
          if (context.platform == 2) {
            final request = fixture.service.appBarRequests.last;
            expect(request.direction, direction);
            expect(request.title, title ?? '');
          }
          expect(buttons().map((node) => node.id).toSet(), buttonIds);
          for (final button in buttons()) {
            expect(button.properties['enabled'], const NativeValue.bool(true));
          }
          calls.clear();
          for (final id in buttonIds) {
            fixture.root.dispatchEvent(
              NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
            );
          }
          expect(
            calls,
            unorderedEquals(['leading $generation', 'action $generation']),
          );
        }

        // The bar direction is always the ambient direction.
        void step(
          TextDirection ambient, {
          String? title,
          TextDirection? titleDirection,
        }) {
          generation++;
          fixture.update(
            bar(
              generation,
              ambient,
              title: title,
              titleDirection: titleDirection,
            ),
          );
          expectBar(
            ambient == TextDirection.rtl ? 0 : 1,
            title: title,
            titleDirection: titleDirection,
          );
        }

        expectBar(1);

        // Titleless LTR -> RTL -> LTR.
        step(TextDirection.rtl);
        step(TextDirection.ltr);

        // Titleless -> ordinary title -> titleless, in both ambient directions.
        step(TextDirection.ltr, title: 'Chats');
        step(TextDirection.ltr);
        step(TextDirection.rtl, title: 'Chats');
        step(TextDirection.rtl);

        // Explicit LTR title under ambient RTL, then title removal.
        step(
          TextDirection.rtl,
          title: 'Chats',
          titleDirection: TextDirection.ltr,
        );
        step(TextDirection.rtl);

        // Explicit RTL title under ambient LTR, then title removal.
        step(
          TextDirection.ltr,
          title: 'Chats',
          titleDirection: TextDirection.rtl,
        );
        step(TextDirection.ltr);

        // Clearing an explicit direction while retaining the title.
        step(
          TextDirection.rtl,
          title: 'Chats',
          titleDirection: TextDirection.ltr,
        );
        step(TextDirection.rtl, title: 'Chats');

        // Ambient changes while an explicit title direction remains set.
        for (final ambient in [
          TextDirection.ltr,
          TextDirection.rtl,
          TextDirection.ltr,
        ]) {
          step(ambient, title: 'Chats', titleDirection: TextDirection.rtl);
        }
        step(TextDirection.ltr);
        fixture.dispose();
      }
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

// Counting the ordinary Element visitor observes a root walk without adding a
// production test hook or deriving expectations from the selection algorithm.
class _VisitCounter extends StatelessWidget {
  const _VisitCounter({required this.onVisit, required this.child});

  final void Function() onVisit;
  final Widget child;

  @override
  StatelessElement createElement() => _VisitCounterElement(this);

  @override
  Widget build(BuildContext context) => child;
}

class _VisitCounterElement extends StatelessElement {
  _VisitCounterElement(_VisitCounter super.widget);

  @override
  void visitChildren(ElementVisitor visitor) {
    (widget as _VisitCounter).onVisit();
    super.visitChildren(visitor);
  }
}

class _SelectionChanges extends StatelessWidget {
  const _SelectionChanges({
    this.first = true,
    this.bar = true,
    this.large = false,
    this.reversed = false,
  });

  final bool reversed;
  final bool first;
  final bool bar;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final slots = <Widget>[
      if (first)
        const SizedBox(
          key: ValueKey('first-slot'),
          height: 200,
          child: SingleChildScrollView(child: SizedBox(height: 900)),
        ),
      const SizedBox(
        key: ValueKey('second-slot'),
        height: 200,
        child: SingleChildScrollView(child: SizedBox(height: 900)),
      ),
    ];
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(400, 850)),
        child: Scaffold(
          appBar: bar
              ? AppBar(
                  titleSize: large
                      ? AppBarTitleSize.large
                      : AppBarTitleSize.standard,
                )
              : null,
          body: Column(children: reversed ? slots.reversed.toList() : slots),
        ),
      ),
    );
  }
}

class _SharedForegroundBar extends StatelessWidget {
  const _SharedForegroundBar({this.ios, this.style, this.symbol});
  final IOSButtonStyle? ios;
  final ButtonStyle? style;
  final Color? symbol;

  @override
  Widget build(BuildContext context) => AppBar(
    actions: [
      TextButton.icon(
        key: const ValueKey('shared'),
        onPressed: () {},
        ios: ios,
        style: style,
        icon: Icon.adaptive(
          material: Icons.add,
          sfSymbol: SFSymbols.plus,
          color: symbol,
        ),
        label: const Text('Add'),
      ),
    ],
  );
}
