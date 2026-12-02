import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart' hide VoidCallback;
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:test/test.dart';

// Exercise the same application fallback that ships in the runnable example.
// ignore: avoid_relative_lib_imports
import '../../../examples/counter/lib/native_menu_availability_main.dart';

class _Measurement extends IntrinsicMeasurementService {
  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(40, 20));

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
  ) =>
      requests.map((_) => const MeasurementResult(size: Size(48, 48))).toList();

  @override
  MeasurementResult measureAppBar(StaticAppBarMeasurementRequest request) =>
      MeasurementResult(size: Size(request.width, 64));
}

class _Consumer implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}

class _Fixture {
  _Fixture(
    Widget child, {
    this.platform = 2,
    int? capability = 2,
    int subtreeCapability = 1,
    int itemCapability = 1,
    int labelVariantsCapability = 1,
    int? iosMajor,
    int iosMinor = 0,
    this.direction = TextDirection.ltr,
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: _Consumer());
    root = config(child).createElement()
      ..assignScheduler(engine.dirtyQueue)
      ..updateMeasurementContext(
        ConfiguredButtonMeasurementContext(
          platform: platform,
          mappingVersion: platform == 2 ? 3 : 9,
          osMajorVersion: platform == 2 ? 36 : iosMajor ?? 27,
          osMinorVersion: platform == 2 ? 0 : iosMinor,
          osPatchVersion: 0,
          metricContextSerial: 7,
          density: 2,
          locale: 'en',
          resourceIdentity: 'menu-test',
          appBarMenuVersion: capability ?? 0,
          appBarButtonHostingVersion: itemCapability,
          labelButtonVariantsVersion: labelVariantsCapability,
          appBarSubtreeVersion: subtreeCapability,
          staticAppBarMeasurementVersion: 4,
          nativeButtonTypographyVersion: 1,
          nativeButtonIconMetricsVersion: 1,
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

  final TextDirection direction;
  final int platform;

  final owner = LayoutOwner();
  final measurement = _Measurement();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  NativeControlRoot config(Widget child) => NativeControlRoot(
    measurementService: measurement,
    child: Directionality(
      textDirection: direction,
      child: MediaQuery(
        data: const MediaQueryData(size: Size(400, 800)),
        child: _MenuTestPlatform(platform: platform, child: child),
      ),
    ),
  );

  NativeNode get trigger => engine.committedSnapshot.nodes.values.singleWhere(
    (n) =>
        n.properties.containsKey('menuAnchor') ||
        n.viewType.value == 'AppBarIconButton',
  );
  Map<String, dynamic> get descriptor =>
      jsonDecode((trigger.properties['menuAnchor'] as NativeStringValue).value)
          as Map<String, dynamic>;
  List<Map<String, dynamic>> get rows =>
      (descriptor['items'] as List).cast<Map<String, dynamic>>();

  String get token => rows.first['token'] as String;

  void select(String token) => root.dispatchEvent(
    NativeEventDescriptor(nodeId: trigger.id, eventType: 'nativeMenuSelect'),
    (ByteData(8)..setUint64(0, int.parse(token, radix: 16), Endian.little))
        .buffer
        .asUint8List(),
  );

  void update(Widget child) {
    root.update(config(child));
    engine.flush();
  }
}

class _MenuTestPlatform extends InheritedWidget {
  const _MenuTestPlatform({required this.platform, required super.child});

  final int platform;

  @override
  bool updateShouldNotify(_MenuTestPlatform oldWidget) =>
      platform != oldWidget.platform;
}

class _MenuBar extends StatelessWidget {
  const _MenuBar({
    required this.controller,
    required this.items,
    this.enabled = true,
    this.avatar = false,
    this.onOpen,
    this.onClose,
    this.decline = false,
    this.triggerKey = const ValueKey("trigger"),
    this.observations,
  });

  final MenuController controller;
  final List<Widget> items;
  final bool enabled;
  final bool avatar;
  final bool decline;
  final Key triggerKey;
  final List<bool?>? observations;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Menus'),
      actions: [
        MenuAnchor(
          controller: controller,
          menuChildren: items,
          onOpen: onOpen,
          onClose: onClose,
          builder: (context, controller, child) {
            expect(MenuController.maybeOf(context), same(controller));
            observations?.add(MenuController.maybeIsOpenOf(context));
            final VoidCallback? press = enabled
                ? () {
                    if (!decline) controller.open();
                  }
                : null;
            const symbol = Icon.adaptive(
              material: Icons.more_vert,
              sfSymbol: SFSymbols.ellipsis,
            );
            if (context
                    .getInheritedWidgetOfExactType<_MenuTestPlatform>()!
                    .platform ==
                1) {
              return TextButton.icon(
                key: triggerKey,
                onPressed: press,
                label: const Text('Account'),
                icon: symbol,
              );
            }
            return IconButton(
              key: triggerKey,
              tooltip: 'Account',
              onPressed: press,

              icon: avatar ? const _Avatar() : symbol,
            );
          },
        ),
      ],
    ),
    body: const Text('Body'),
  );
}

class _ToolbarMenuBar extends StatelessWidget {
  const _ToolbarMenuBar({
    required this.leading,
    required this.items,
    this.enabled = true,
    this.style,
    this.ios = const IOSBarItemStyle.standalone(),
  });

  final bool leading;
  final List<Widget> items;
  final bool enabled;
  final ButtonStyle? style;
  final IOSBarItemStyle ios;

  @override
  Widget build(BuildContext context) {
    final menu = MenuAnchor.toolbar(
      enabled: enabled,
      builder: (context, onPressed) {
        return IconButton(
          onPressed: onPressed,
          tooltip: 'Options',
          style: style,
          ios: ios,

          icon: const Icon.adaptive(
            material: Icons.more_vert,
            sfSymbol: SFSymbols.ellipsis,
          ),
        );
      },

      menuChildren: items,
    );

    return Scaffold(
      appBar: AppBar(
        leading: leading ? menu : null,
        actions: leading ? null : [menu],
      ),

      body: const Text('Body'),
    );
  }
}

class _ToolbarBuilderBar extends StatelessWidget {
  const _ToolbarBuilderBar({
    required this.leading,
    required this.builder,
    this.enabled = true,
  });

  final bool leading;
  final Widget Function(BuildContext, VoidCallback?) builder;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final menu = MenuAnchor.toolbar(
      builder: builder,
      enabled: enabled,
      menuChildren: const [MenuItemButton(child: Text('Export'))],
    );

    return Scaffold(
      appBar: AppBar(
        leading: leading ? menu : null,
        actions: leading ? null : [menu],
      ),

      body: const Text('Body'),
    );
  }
}

class _DestructivePage extends StatelessWidget {
  const _DestructivePage({
    required this.body,
    required this.controller,
    required this.items,
  });

  final bool body;
  final MenuController controller;
  final List<Widget> items;

  @override
  Widget build(BuildContext context) => body
      ? _BodyMenu(controller: controller, items: items)
      : _MenuBar(controller: controller, items: items);
}

class _Avatar extends StatefulWidget {
  const _Avatar();
  static int mounts = 0;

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
  Widget build(BuildContext context) => const SizedBox(
    width: 32,
    height: 32,
    child: Text('AB', semanticsLabel: ''),
  );
}

class _CheckedBar extends StatelessWidget {
  const _CheckedBar({
    required this.controller,
    this.onSelected,
    this.checked = false,
  });

  final MenuController controller;
  final VoidCallback? onSelected;
  final bool checked;

  @override
  Widget build(BuildContext context) => _MenuBar(
    controller: controller,
    items: [
      CheckboxMenuButton(
        key: const ValueKey('a'),
        value: checked,
        onChanged: onSelected == null
            ? null
            : (value) {
                expect(value, !checked);
                onSelected!();
              },
        child: const Text('Completed'),
      ),
      const MenuItemButton(onPressed: null, child: Text('Export…')),
    ],
  );
}

class _AvatarBar extends StatelessWidget {
  const _AvatarBar({required this.controller});

  final MenuController controller;

  @override
  Widget build(BuildContext context) => _MenuBar(
    controller: controller,
    avatar: true,
    items: const [MenuItemButton(key: ValueKey('a'), child: Text('Profile'))],
  );
}

void _press(_Fixture fixture) => fixture.root.dispatchEvent(
  NativeEventDescriptor(nodeId: fixture.trigger.id, eventType: 'onPressed'),
  null,
);

void _observe(_Fixture fixture, bool open, {int? owner}) =>
    fixture.root.dispatchEvent(
      NativeEventDescriptor(
        nodeId: fixture.trigger.id,
        eventType: 'nativeMenuLifecycle',
      ),
      (ByteData(9)
            ..setUint64(
              0,
              owner ??
                  int.parse(fixture.descriptor['owner'] as String, radix: 16),
              Endian.little,
            )
            ..setUint8(8, open ? 1 : 0))
          .buffer
          .asUint8List(),
    );

class _EquivalentTriggerBar extends StatelessWidget {
  const _EquivalentTriggerBar({
    required this.menu,
    required this.avatar,
    required this.enabled,
    this.style,
  });

  final bool menu;
  final bool avatar;
  final bool enabled;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        if (menu)
          MenuAnchor(
            menuChildren: const [
              MenuItemButton(onPressed: null, child: Text('Export')),
            ],
            builder: (context, controller, child) => _EquivalentTrigger(
              avatar: avatar,
              enabled: enabled,
              style: style,
              onPressed: controller.open,
            ),
          )
        else
          _EquivalentTrigger(
            avatar: avatar,
            enabled: enabled,
            style: style,
            onPressed: () {},
          ),
      ],
    ),
  );
}

class _EquivalentTrigger extends StatelessWidget {
  const _EquivalentTrigger({
    required this.avatar,
    required this.enabled,
    required this.onPressed,
    this.style,
  });

  final bool avatar;
  final bool enabled;
  final VoidCallback onPressed;
  final ButtonStyle? style;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Options',
    onPressed: enabled ? onPressed : null,
    style: style,
    icon: avatar
        ? const _Avatar()
        : const Icon.adaptive(
            material: Icons.more_vert,
            sfSymbol: SFSymbols.ellipsis,
          ),
  );
}

class _AppBarMenuTrigger extends StatelessWidget {
  const _AppBarMenuTrigger({
    required this.leading,
    this.composed = false,
    this.controller,
    this.onSelected,
  });

  final bool leading;
  final bool composed;
  final MenuController? controller;
  final VoidCallback? onSelected;

  @override
  Widget build(BuildContext context) {
    final menu = MenuAnchor(
      controller: controller,

      menuChildren: [
        MenuItemButton(
          onPressed: onSelected,

          child: Text(onSelected == null ? 'Unavailable' : 'Command'),
        ),
      ],

      builder: (context, controller, child) {
        return IconButton(
          onPressed: controller.open,
          tooltip: 'Account',
          ios: const IOSBarItemStyle.standalone(),

          icon: composed
              ? const _Avatar()
              : const Icon.adaptive(
                  material: Icons.more_vert,
                  sfSymbol: SFSymbols.ellipsis,
                ),
        );
      },
    );
    return Scaffold(
      appBar: AppBar(
        leading: leading ? menu : null,
        actions: leading ? const [] : [menu],
      ),
    );
  }
}

class _BodyMenu extends StatelessWidget {
  const _BodyMenu({
    required this.controller,
    required this.items,
    this.enabled = true,
    this.text = false,
    this.avatar = false,
  });

  final MenuController controller;
  final List<Widget> items;
  final bool enabled;
  final bool text;
  final bool avatar;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 160,
    height: 80,
    child: MenuAnchor(
      controller: controller,
      menuChildren: items,
      builder: (context, controller, child) => text
          ? TextButton(
              onPressed: enabled ? controller.open : null,
              child: const Text('Options'),
            )
          : IconButton(
              tooltip: 'Options',
              onPressed: enabled ? controller.open : null,
              icon: avatar
                  ? const _Avatar()
                  : const Icon.adaptive(
                      material: Icons.more_vert,
                      sfSymbol: SFSymbols.ellipsis,
                    ),
            ),
    ),
  );
}

class _BodyConstraintCase extends StatelessWidget {
  const _BodyConstraintCase({required this.bounded});

  final bool bounded;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (bounded)
        const SizedBox(width: 160, height: 80, child: _UnconstrainedAvatar())
      else
        const _UnconstrainedAvatar(),
    ],
  );
}

class _UnconstrainedAvatar extends StatelessWidget {
  const _UnconstrainedAvatar();

  @override
  Widget build(BuildContext context) => MenuAnchor(
    menuChildren: const [MenuItemButton(child: Text('Profile'))],
    builder: (context, controller, child) => IconButton(
      tooltip: 'Avatar',
      onPressed: controller.open,
      icon: const _Avatar(),
    ),
  );
}

class _HierarchyBody extends StatelessWidget {
  const _HierarchyBody({
    required this.controller,
    required this.branch,
    required this.onChanged,
  });

  final MenuController controller;
  final bool branch;
  final ValueChanged<bool?> onChanged;

  @override
  Widget build(BuildContext context) => _BodyMenu(
    controller: controller,
    items: [
      SubmenuButton(
        key: const ValueKey('branch'),
        menuChildren: branch
            ? [
                CheckboxMenuButton(
                  key: const ValueKey('leaf'),
                  value: true,
                  onChanged: onChanged,
                  child: const Text('Checked'),
                ),
              ]
            : const [],
        child: const Text('Options'),
      ),
    ],
  );
}

class _AvailabilityPage extends StatelessWidget {
  const _AvailabilityPage({required this.onChanged, this.enabled = true});

  final ValueChanged<bool?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        MenuAvailabilityAction(
          enabled: enabled,
          showCompleted: false,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}

class _MenuSupportProbe extends StatelessWidget {
  const _MenuSupportProbe({required this.onResult});

  final void Function(bool) onResult;

  @override
  Widget build(BuildContext context) {
    onResult(MenuAnchor.isSupported(context));

    return const Text('Menu capability probe');
  }
}

void main() {
  test(
    'menu support query and base admission share the nearest host rules',
    () {
      for (final runtime in [
        (1, 16, 7),
        (1, 17, 3),
        (1, 17, 4),
        (1, 18, 0),
        (2, 24, 0),
      ]) {
        for (final capability in [null, 0, 1, 2, 3, 4, 5, 99]) {
          bool? supported;
          final fixture = _Fixture(
            _MenuSupportProbe(onResult: (value) => supported = value),
            platform: runtime.$1,
            iosMajor: runtime.$2,
            iosMinor: runtime.$3,
            capability: capability,
          );
          final expectedRuntime =
              runtime.$1 == 2 ||
              runtime.$1 == 1 &&
                  (runtime.$2 > 17 || runtime.$2 == 17 && runtime.$3 >= 4);
          final expected = expectedRuntime && [2, 3, 4, 5].contains(capability);
          expect(supported, expected, reason: '$runtime / $capability');

          final controller = MenuController();
          final menu = _MenuBar(
            controller: controller,
            items: const [MenuItemButton(child: Text('Export'))],
          );

          if (expected) {
            fixture.update(menu);
            expect(fixture.rows.single['label'], 'Export');
          } else {
            expect(() => fixture.update(menu), throwsUnsupportedError);
            expect(controller.open, throwsStateError);
          }
        }
      }
    },
  );

  test('menu support query returns false without a configured native root', () {
    final detached = const Text('Detached').createElement();
    final unconfigured = const NativeControlRoot(
      child: Text('No host snapshot'),
    ).createElement();

    expect(MenuAnchor.isSupported(detached), isFalse);
    expect(MenuAnchor.isSupported(unconfigured), isFalse);
  });

  test('menu query reads current root clearing without retaining support', () {
    final fixture = _Fixture(const Text('Outer host'));
    expect(MenuAnchor.isSupported(fixture.root), isTrue);

    fixture.root.updateMeasurementContext(null);
    expect(MenuAnchor.isSupported(fixture.root), isFalse);
    expect(
      () => _Fixture(const Text('Invalid host'), platform: 99),
      throwsArgumentError,
    );
  });

  test(
    'menu no-ops validate values without ordinary button mapping restrictions',
    () {
      for (final platform in [1, 2]) {
        final seen = <Set<WidgetState>>[];
        final fixture = _Fixture(
          _BodyMenu(
            controller: MenuController(),
            items: [
              MenuItemButton(
                style: ButtonStyle(
                  foregroundColor: WidgetStateProperty.resolveWith((states) {
                    seen.add(Set.of(states));
                    return null;
                  }),
                  padding: const WidgetStatePropertyAll(
                    EdgeInsetsDirectional.fromSTEB(3, 5, 9, 7),
                  ),
                  alignment: const Alignment(0.25, 0.4),
                  shape: const WidgetStatePropertyAll(StadiumBorder()),
                  fixedSize: const WidgetStatePropertyAll(
                    Size(double.infinity, 40),
                  ),
                ),
                child: const Text('Disabled'),
              ),
            ],
          ),
          platform: platform,
          capability: 4,
          direction: TextDirection.rtl,
        );
        expect(seen, isNotEmpty);
        expect(seen, everyElement({WidgetState.disabled}));
        expect((fixture.rows.first['style'] as Map)['padding'], [9, 5, 3, 7]);
        expect(
          (fixture.rows.first['style'] as Map).keys,
          unorderedEquals([
            'foregroundColor',
            'backgroundColor',
            'textStyle',
            'padding',
            'iconSize',
          ]),
        );
        expect(fixture.rows.first['iconColor'], isNull);
        for (final invalid in [
          const ButtonStyle(iconSize: WidgetStatePropertyAll(-1)),
          const ButtonStyle(
            padding: WidgetStatePropertyAll(EdgeInsets.all(-1)),
          ),
          const ButtonStyle(
            overlayColor: WidgetStatePropertyAll(Color(0x100000000)),
          ),
          const ButtonStyle(
            textStyle: WidgetStatePropertyAll(TextStyle(fontSize: double.nan)),
          ),
          const ButtonStyle(alignment: Alignment(double.infinity, 0)),
        ]) {
          expect(
            () => _Fixture(
              _MenuBar(
                controller: MenuController(),
                items: [
                  MenuItemButton(style: invalid, child: const Text('Invalid')),
                ],
              ),
              platform: platform,
              capability: 4,
            ),
            throwsArgumentError,
          );
        }
      }
    },
  );

  test(
    'styled nested leaves retain checkbox and branch declarations and explicit icon tint',
    () {
      for (final platform in [1, 2]) {
        final fixture = _Fixture(
          _MenuBar(
            controller: MenuController(),
            items: [
              SubmenuButton(
                menuChildren: [
                  const MenuItemButton(
                    style: ButtonStyle(
                      iconColor: WidgetStatePropertyAll(Color(0xff00ff00)),
                    ),
                    leadingIcon: Icon.adaptive(
                      material: Icons.person,
                      sfSymbol: SFSymbols.person,
                      color: Color(0xffff0000),
                    ),
                    child: Text('Nested'),
                  ),
                  CheckboxMenuButton(
                    value: true,
                    onChanged: (_) {},
                    child: const Text('Checked'),
                  ),
                ],
                child: const Text('More'),
              ),
            ],
          ),
          platform: platform,
          capability: 4,
        );
        expect(fixture.descriptor['version'], 4);
        final branch = fixture.rows.single;
        expect(branch['style'], isNull);
        final children = (branch['children'] as List)
            .cast<Map<String, Object?>>();
        expect(children.first['iconColor'], 0xffff0000);
        expect(children.last['checked'], true);
        expect(children.last['style'], isNull);
      }
    },
  );

  test(
    'styled commands resolve current state, tint and clearing without replacing trigger',
    () {
      for (final platform in [1, 2]) {
        var count = 0;
        final controller = MenuController();
        final fixture = _Fixture(
          _MenuBar(
            controller: controller,
            items: [
              MenuItemButton(
                onPressed: () => count++,
                style: ButtonStyle(
                  foregroundColor: WidgetStateProperty.resolveWith(
                    (states) => states.contains(WidgetState.disabled)
                        ? const Color(0xff777777)
                        : const Color(0xff123456),
                  ),
                  backgroundColor: const WidgetStatePropertyAll(
                    Color(0xffeeeeee),
                  ),
                  iconSize: const WidgetStatePropertyAll(30),
                  padding: const WidgetStatePropertyAll(
                    EdgeInsetsDirectional.fromSTEB(2, 4, 8, 6),
                  ),
                  textStyle: const WidgetStatePropertyAll(
                    TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                ),
                child: const Text('Styled'),
              ),
            ],
          ),
          platform: platform,
          capability: 4,
        );
        final identity = fixture.trigger.id;
        expect(fixture.descriptor['version'], 4);
        expect(fixture.rows.first['iconColor'], 0xff123456);
        final style = fixture.rows.first['style'] as Map;
        expect(style['padding'], [2, 4, 8, 6]);
        expect(style['iconSize'], 30);
        fixture.select(fixture.token);
        expect(count, 1);
        fixture.update(
          _MenuBar(
            controller: controller,
            items: const [
              MenuItemButton(style: ButtonStyle(), child: Text('Styled')),
            ],
          ),
        );
        expect(fixture.trigger.id, identity);
        expect(fixture.rows.first['enabled'], false);
        expect(
          (fixture.rows.first['style'] as Map).values,
          everyElement(isNull),
        );
        fixture.select(fixture.token);
        expect(count, 1);
        fixture.update(
          _MenuBar(
            controller: controller,
            items: [
              MenuItemButton(
                onPressed: () => count += 10,
                child: const Text('Styled'),
              ),
            ],
          ),
        );
        expect(fixture.descriptor['version'], 3);
        expect(fixture.rows.first.containsKey('style'), false);
        expect(fixture.trigger.id, identity);
        fixture.select(fixture.token);
        expect(count, 11);
      }
    },
  );

  test(
    'menu state maps preserve disabled color, icon precedence and clearing',
    () {
      for (final platform in [1, 2]) {
        for (final body in [false, true]) {
          var calls = 0;
          final controller = MenuController();
          final colors = const WidgetStateProperty<Color?>.fromMap({
            WidgetState.disabled: Color(0xffef9a9a),
            WidgetState.any: Colors.red,
          });
          final icons = const WidgetStateProperty<Color?>.fromMap({
            WidgetState.disabled: Color(0xff81c784),
            WidgetState.any: Color(0xff2457a6),
          });
          final fixture = _Fixture(
            _ColorMenuCase(
              controller: controller,
              body: body,
              enabled: true,
              style: ButtonStyle(foregroundColor: colors),
              onSelected: () => calls++,
            ),
            platform: platform,
            capability: 4,
          );
          final identity = fixture.trigger.id;
          expect(
            (fixture.rows.first['style'] as Map)['foregroundColor'],
            0xffff0000,
          );
          expect(fixture.rows.first['iconColor'], 0xffff0000);
          final oldToken = fixture.token;
          fixture.select(oldToken);
          expect(calls, 1);
          for (final phase in [0, 1, 2, 3, 4, 5]) {
            final enabled = phase == 2 || phase == 5;
            fixture.update(
              _ColorMenuCase(
                controller: controller,
                body: body,
                enabled: enabled,
                onSelected: () => calls += 10,
                explicit: phase == 3,
                style: phase == 4
                    ? null
                    : ButtonStyle(
                        foregroundColor: colors,
                        iconColor: phase >= 1 && phase <= 3 ? icons : null,
                      ),
              ),
            );
            expect(fixture.trigger.id, identity);
            expect(fixture.rows.first['enabled'], enabled);
            if (phase == 4) {
              expect(fixture.rows.first['iconColor'], isNull);
              expect(fixture.rows.first.containsKey('style'), false);
            } else {
              expect(
                (fixture.rows.first['style'] as Map)['foregroundColor'],
                enabled ? 0xffff0000 : 0xffef9a9a,
              );
              expect(
                fixture.rows.first['iconColor'],
                [
                  0xffef9a9a,
                  0xff81c784,
                  0xff2457a6,
                  0xff9c27b0,
                  null,
                  0xffff0000,
                ][phase],
              );
            }
            final before = calls;
            if (!enabled) fixture.select(oldToken);
            fixture.select(fixture.token);
            expect(calls, before + (enabled ? 10 : 0));
          }
          expect(calls, 21);
        }
      }
    },
  );

  test(
    'destructive intent negotiates five and preserves current authority',
    () {
      for (final platform in [1, 2]) {
        for (final body in [false, true]) {
          final controller = MenuController();
          var calls = 0;

          final fixture = _Fixture(
            _DestructivePage(
              body: body,
              controller: controller,
              items: [
                MenuItemButton(
                  destructive: true,
                  onPressed: () => calls++,
                  child: const Text('Delete'),
                ),
                const SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      destructive: true,
                      child: Text('Disabled delete'),
                    ),
                  ],
                  child: Text('More'),
                ),
                CheckboxMenuButton(
                  value: true,
                  onChanged: (_) {},
                  child: const Text('Checked'),
                ),
              ],
            ),
            platform: platform,
            capability: 5,
          );
          final identity = fixture.trigger.id;
          final token = fixture.token;
          expect(fixture.descriptor['version'], 5);
          expect(fixture.rows.first['destructive'], true);
          expect(fixture.rows.first['iconColor'], isNull);
          expect(fixture.rows.first['style'], isNull);
          expect(fixture.rows[1]['destructive'], false);
          final nested = (fixture.rows[1]['children'] as List).single as Map;
          expect(nested['destructive'], true);
          expect(fixture.rows.last['destructive'], false);
          fixture.select(nested['token'] as String);
          fixture.select(token);
          expect(calls, 1);

          fixture.update(
            _DestructivePage(
              body: body,
              controller: controller,
              items: [
                MenuItemButton(
                  destructive: true,
                  onPressed: () => calls += 10,
                  leadingIcon: const Icon.adaptive(
                    material: Icons.delete,
                    sfSymbol: SFSymbols.trash,
                    color: Color(0xff0000ff),
                  ),
                  style: const ButtonStyle(
                    foregroundColor: WidgetStatePropertyAll(Color(0xffff0000)),
                    iconColor: WidgetStatePropertyAll(Color(0xff00ff00)),
                  ),
                  child: const Text('Delete'),
                ),
              ],
            ),
          );
          expect(fixture.trigger.id, identity);
          expect(fixture.token, token);
          expect(fixture.rows.first['iconColor'], 0xff0000ff);
          expect(
            (fixture.rows.first['style'] as Map)['foregroundColor'],
            0xffff0000,
          );
          fixture.select(token);
          expect(calls, 11);

          fixture.update(
            _DestructivePage(
              body: body,
              controller: controller,
              items: const [
                MenuItemButton(destructive: true, child: Text('Delete')),
              ],
            ),
          );
          fixture.select(token);
          expect(calls, 11);
          fixture.update(
            _DestructivePage(
              body: body,
              controller: controller,
              items: [
                MenuItemButton(
                  onPressed: () => calls += 100,
                  child: const Text('Delete'),
                ),
              ],
            ),
          );
          expect(fixture.descriptor['version'], 3);
          expect(fixture.rows.first.containsKey('destructive'), false);
          expect(fixture.trigger.id, identity);
          fixture.select(fixture.token);
          expect(calls, 111);
          fixture.update(
            _DestructivePage(
              body: body,
              controller: controller,
              items: const [],
            ),
          );
          fixture.select(token);
          expect(calls, 111);
        }
      }
    },
  );

  test(
    'destructive rows preserve state maps and explicit image precedence',
    () {
      for (final platform in [1, 2]) {
        final controller = MenuController();
        final fixture = _Fixture(
          _DestructivePage(body: true, controller: controller, items: const []),
          platform: platform,
          capability: 5,
        );
        var calls = 0;
        for (final enabled in [true, false, true]) {
          for (final explicit in [false, true]) {
            fixture.update(
              _DestructivePage(
                body: true,
                controller: controller,
                items: [
                  MenuItemButton(
                    destructive: true,
                    onPressed: enabled ? () => calls++ : null,
                    style: const ButtonStyle(
                      foregroundColor: WidgetStateProperty.fromMap({
                        WidgetState.disabled: Color(0xffef9a9a),
                        WidgetState.any: Color(0xffff0000),
                      }),
                      iconColor: WidgetStateProperty.fromMap({
                        WidgetState.disabled: Color(0xff81c784),
                        WidgetState.any: Color(0xff2457a6),
                      }),
                    ),
                    leadingIcon: Icon.adaptive(
                      material: Icons.delete,
                      sfSymbol: SFSymbols.trash,
                      color: explicit ? const Color(0xff9c27b0) : null,
                    ),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            );
            final row = fixture.rows.single;
            expect(row['enabled'], enabled);
            expect(row['destructive'], true);
            expect(
              (row['style'] as Map)['foregroundColor'],
              enabled ? 0xffff0000 : 0xffef9a9a,
            );
            expect(
              row['iconColor'],
              explicit
                  ? 0xff9c27b0
                  : enabled
                  ? 0xff2457a6
                  : 0xff81c784,
            );
            final before = calls;
            fixture.select(fixture.token);
            expect(calls, before + (enabled ? 1 : 0));
          }
        }
      }
    },
  );

  test('destructive intent requires capability five before publication', () {
    for (final capability in [2, 3, 4, 6]) {
      expect(
        () => _Fixture(
          _MenuBar(
            controller: MenuController(),
            items: const [
              MenuItemButton(destructive: true, child: Text('Delete')),
            ],
          ),
          capability: capability,
        ),
        throwsUnsupportedError,
      );
    }
  });

  test('styling requires capability four even for empty or no-op style', () {
    for (final capability in [2, 3]) {
      expect(
        () => _Fixture(
          _MenuBar(
            controller: MenuController(),
            items: const [
              MenuItemButton(style: ButtonStyle(), child: Text('Style')),
            ],
          ),
          capability: capability,
        ),
        throwsUnsupportedError,
      );
    }
  });

  test(
    'capability example selects a meaningful ordinary action before menus',
    () {
      for (final runtime in [(16, 7), (17, 3), (17, 4), (27, 0)]) {
        for (final capability in [0, 1, 2, 3, 4, 5]) {
          var changed = 0;
          void onChanged(bool? value) {
            expect(value, true);
            changed++;
          }

          final fixture = _Fixture(
            _AvailabilityPage(onChanged: onChanged),
            platform: 1,
            capability: capability,
            iosMajor: runtime.$1,
            iosMinor: runtime.$2,
          );
          final usesMenu =
              (runtime.$1 > 17 || runtime.$1 == 17 && runtime.$2 >= 4) &&
              (capability == 2 ||
                  capability == 3 ||
                  capability == 4 ||
                  capability == 5);
          final trigger = fixture.trigger;
          expect(trigger.properties.containsKey('menuAnchor'), usesMenu);
          fixture.root.dispatchEvent(
            NativeEventDescriptor(nodeId: trigger.id, eventType: 'onPressed'),
          );
          expect(changed, usesMenu ? 0 : 1);
          if (usesMenu) {
            expect(
              fixture.root
                  .takePendingMutations()
                  .whereType<MenuActiveMutation>(),
              hasLength(1),
            );
            fixture.select(fixture.token);
            expect(changed, 1);
          }
          fixture.update(
            _AvailabilityPage(onChanged: onChanged, enabled: false),
          );
          expect(fixture.trigger.id, trigger.id);
          fixture.root.dispatchEvent(
            NativeEventDescriptor(nodeId: trigger.id, eventType: 'onPressed'),
          );
          expect(changed, 1);
        }
      }
    },
  );

  test(
    'older iOS matched action-sheet host admits only flat plain actions',
    () {
      for (final runtime in [(16, 0), (16, 7), (17, 0), (17, 3)]) {
        final controller = MenuController();
        var selected = 0;
        final fixture = _Fixture(
          _MenuBar(
            controller: controller,
            items: [
              MenuItemButton(
                onPressed: () => selected++,
                destructive: true,

                child: const Text('Delete'),
              ),

              const MenuItemButton(child: Text('Unavailable')),
            ],
          ),
          platform: 1,
          capability: 6,
          iosMajor: runtime.$1,
          iosMinor: runtime.$2,
        );
        expect(fixture.descriptor['version'], 5);
        expect(fixture.rows.first['destructive'], isTrue);
        expect(fixture.rows.last['enabled'], isFalse);
        fixture.select(fixture.token);
        expect(selected, 1);
        _observe(fixture, true);
        expect(controller.isOpen, isTrue);
        _observe(fixture, false);
        expect(controller.isOpen, isFalse);
      }
    },
  );

  test(
    'action-sheet host rejects unsupported declarations before attachment',
    () {
      const unsupported = <Widget>[
        CheckboxMenuButton(
          value: false,
          onChanged: null,
          child: Text('Checked'),
        ),

        SubmenuButton(menuChildren: [], child: Text('Submenu')),

        MenuItemButton(style: ButtonStyle(), child: Text('Styled')),

        MenuItemButton(leadingIcon: Icon(Icons.add), child: Text('Icon')),
      ];
      for (final row in unsupported) {
        final controller = MenuController();
        expect(
          () => _Fixture(
            _MenuBar(controller: controller, items: [row]),
            platform: 1,
            capability: 6,
            iosMajor: 17,
            iosMinor: 3,
          ),
          throwsUnsupportedError,
        );
        expect(controller.open, throwsStateError);
      }
    },
  );

  test(
    'action-sheet capability is not guessed on other runtimes/platforms',
    () {
      for (final target in [(1, 15, 0), (1, 17, 4), (1, 27, 0), (2, 37, 0)]) {
        expect(
          () => _Fixture(
            _MenuBar(
              controller: MenuController(),
              items: const [MenuItemButton(child: Text('Export'))],
            ),
            platform: target.$1,
            capability: 6,
            iosMajor: target.$2,
            iosMinor: target.$3,
          ),
          throwsUnsupportedError,
        );
      }
    },
  );

  test('older iOS cannot be admitted by a stale host menu capability', () {
    for (final version in [(16, 7), (17, 0), (17, 3)]) {
      for (final capability in [2, 3]) {
        final controller = MenuController();
        expect(
          () => _Fixture(
            _MenuBar(
              controller: controller,
              items: const [MenuItemButton(child: Text('Export'))],
            ),
            platform: 1,
            capability: capability,
            iosMajor: version.$1,
            iosMinor: version.$2,
          ),
          throwsUnsupportedError,
        );
        expect(controller.isOpen, isFalse);
        expect(controller.open, throwsStateError);
        expect(controller.close, returnsNormally);
      }
    }
  });

  test('iOS 17.4 retains known flat menu2/menu3 negotiation', () {
    for (final capability in [2, 3]) {
      final fixture = _Fixture(
        _MenuBar(
          controller: MenuController(),
          items: const [MenuItemButton(child: Text('Export'))],
        ),
        platform: 1,
        capability: capability,
        iosMajor: 17,
        iosMinor: 4,
      );
      expect(fixture.descriptor['version'], capability >= 4 ? 3 : capability);
    }
  });

  // D1–D4 admits flat AppBar protocol 2. E1–E4 adds body/hierarchy at 3;
  // a protocol fixture does not establish the separate older-iOS runtime gate.
  for (final platform in [1, 2]) {
    for (final capability in [0, 1, 2, 3, 4, 5]) {
      test('platform $platform menu capability $capability admission', () {
        final flat = _MenuBar(
          controller: MenuController(),
          items: const [MenuItemButton(child: Text('Export'))],
        );
        final body = _BodyMenu(
          controller: MenuController(),
          items: const [MenuItemButton(child: Text('Export'))],
        );
        final hierarchy = _MenuBar(
          controller: MenuController(),
          items: const [
            SubmenuButton(
              menuChildren: [MenuItemButton(child: Text('Export'))],
              child: Text('Options'),
            ),
          ],
        );

        if (capability == 2 ||
            capability == 3 ||
            capability == 4 ||
            capability == 5) {
          final fixture = _Fixture(
            flat,
            platform: platform,
            capability: capability,
          );
          expect(
            fixture.descriptor['version'],
            capability >= 4 ? 3 : capability,
          );
          expect(fixture.rows.single['label'], 'Export');
          final controller = flat.controller;
          _observe(fixture, true);
          controller.closeChildren();
          expect(controller.isOpen, true);
          expect(fixture.root.takePendingMutations(), isEmpty);
        } else {
          expect(
            () => _Fixture(flat, platform: platform, capability: capability),
            throwsUnsupportedError,
          );
        }

        for (final declaration in [body, hierarchy]) {
          if (capability >= 3) {
            final fixture = _Fixture(
              declaration,
              platform: platform,
              capability: capability,
            );
            expect(fixture.descriptor['version'], 3);
            expect(fixture.rows, hasLength(1));
            if (identical(declaration, hierarchy)) {
              expect(fixture.rows.single['children'], hasLength(1));
              expect(
                hierarchy.controller.closeChildren,
                throwsUnsupportedError,
              );
            }
          } else {
            expect(
              () => _Fixture(
                declaration,
                platform: platform,
                capability: capability,
              ),
              throwsUnsupportedError,
            );
          }
        }
      });
    }

    for (final subtree in [0, 1, 2, 3, 4, 99]) {
      test('platform $platform body avatar subtree capability $subtree', () {
        final body = _BodyMenu(
          controller: MenuController(),
          avatar: true,
          items: const [MenuItemButton(child: Text('Profile'))],
        );

        if (subtree == 2 || subtree == 3) {
          final fixture = _Fixture(
            body,
            platform: platform,
            capability: 3,
            subtreeCapability: subtree,
          );
          expect(
            fixture.trigger.properties['hostedSubtreeRoot'],
            isA<NativeIntValue>(),
          );
        } else {
          expect(
            () => _Fixture(
              body,
              platform: platform,
              capability: 3,
              subtreeCapability: subtree,
            ),
            throwsUnsupportedError,
          );
        }
      });
    }
  }

  test(
    'body live avatar retains content State, button identity and declaration owner',
    () {
      for (final platform in [1, 2]) {
        _Avatar.mounts = 0;
        final controller = MenuController();
        final fixture = _Fixture(
          _BodyMenu(
            controller: controller,
            avatar: true,
            items: const [MenuItemButton(child: Text('Profile'))],
          ),
          platform: platform,
          capability: 3,
          subtreeCapability: 2,
        );
        final id = fixture.trigger.id;
        final subtree = fixture.trigger.properties['hostedSubtreeRoot'];
        expect(subtree, isA<NativeIntValue>());
        expect(_Avatar.mounts, 1);
        fixture.update(
          _BodyMenu(
            controller: controller,
            avatar: true,
            enabled: false,
            items: const [MenuItemButton(child: Text('Updated profile'))],
          ),
        );
        expect(fixture.trigger.id, id);
        expect(fixture.trigger.properties['hostedSubtreeRoot'], subtree);
        expect(_Avatar.mounts, 1);
        expect(fixture.descriptor['enabled'], false);
        expect(fixture.rows.single['label'], 'Updated profile');
      }
    },
  );
  test(
    'body avatar requires finite constraints without inventing geometry',
    () {
      for (final platform in [1, 2]) {
        expect(
          () => _Fixture(
            const _BodyConstraintCase(bounded: false),
            platform: platform,
            capability: 3,
            subtreeCapability: 2,
          ),
          throwsStateError,
        );
        final bounded = _Fixture(
          const _BodyConstraintCase(bounded: true),
          platform: platform,
          capability: 3,
          subtreeCapability: 2,
        );
        expect(
          bounded.trigger.properties['hostedSubtreeRoot'],
          isA<NativeIntValue>(),
        );
      }
    },
  );

  test('body anchors retain ordinary disabled state and negotiate menu3', () {
    for (final text in [false, true]) {
      final controller = MenuController();
      final fixture = _Fixture(
        _BodyMenu(
          controller: controller,
          text: text,
          enabled: false,
          items: const [MenuItemButton(child: Text('Disabled action'))],
        ),
        capability: 3,
      );
      expect(fixture.descriptor['version'], 3);
      expect(fixture.descriptor['enabled'], false);
      controller.open();
      expect(controller.isOpen, false);
      final id = fixture.trigger.id;
      fixture.update(
        _BodyMenu(
          controller: controller,
          text: text,
          items: const [MenuItemButton(child: Text('Disabled action'))],
        ),
      );
      expect(fixture.trigger.id, id);
      expect(fixture.descriptor['enabled'], true);
    }
  });

  test('hierarchy keeps current leaf callbacks and ancestor membership', () {
    final controller = MenuController();
    var calls = 0;
    final fixture = _Fixture(
      _HierarchyBody(
        controller: controller,
        branch: true,
        onChanged: (value) {
          expect(value, false);
          calls++;
        },
      ),
      capability: 3,
    );
    final branchToken = fixture.rows.first['token'] as String;
    final token =
        ((fixture.rows.first['children'] as List).first as Map)['token']
            as String;
    fixture.select(branchToken);
    expect(calls, 0);
    fixture.update(
      _HierarchyBody(
        controller: controller,
        branch: true,
        onChanged: (value) {
          expect(value, false);
          calls += 10;
        },
      ),
    );
    fixture.select(token);
    expect(calls, 10);
    expect(controller.closeChildren, throwsUnsupportedError);
    fixture.update(
      _HierarchyBody(
        controller: controller,
        branch: false,
        onChanged: (_) {
          calls += 100;
        },
      ),
    );
    expect(fixture.rows.first['enabled'], false);
    expect(fixture.rows.first['children'], isEmpty);
    fixture.select(token);
    expect(calls, 10);
  });

  test(
    'nonempty branches remain accessible when all descendants are disabled',
    () {
      for (final platform in [1, 2]) {
        final fixture = _Fixture(
          _BodyMenu(
            controller: MenuController(),
            items: const [
              SubmenuButton(
                menuChildren: [
                  SubmenuButton(
                    menuChildren: [MenuItemButton(child: Text('Unavailable'))],
                    child: Text('Inner options'),
                  ),
                ],
                child: Text('Options'),
              ),
            ],
          ),
          platform: platform,
          capability: 3,
        );
        final branch = fixture.rows.single;
        final inner = (branch['children'] as List).single as Map;
        final leaf = (inner['children'] as List).single as Map;
        expect(branch['enabled'], true);
        expect(inner['enabled'], true);
        expect(leaf['enabled'], false);
      }
    },
  );

  test(
    'old iOS AppBar hosts diagnose callback-controlled menus in both slots',
    () {
      for (final leading in [true, false]) {
        expect(
          () => _Fixture(
            _AppBarMenuTrigger(leading: leading),
            platform: 1,
            capability: 3,
          ),
          throwsA(
            isA<UnsupportedError>().having(
              (error) => error.message,
              'message',
              contains('AppBar button capability 3'),
            ),
          ),
        );
      }
    },
  );

  test(
    'iOS v3 binds both slots without a hosted control or extra input owner',
    () {
      for (final leading in [false, true]) {
        for (final composed in [false, true]) {
          final fixture = _Fixture(
            _AppBarMenuTrigger(leading: leading, composed: composed),
            platform: 1,
            capability: 5,
            itemCapability: 3,
            subtreeCapability: 3,
          );
          final item = fixture.trigger;
          expect(item.viewType.value, 'AppBarIconButton');
          expect(item.properties['buttonHostedControl'], isNull);
          expect(item.properties['hostedSubtreeRoot'], isNull);
          expect(item.properties.containsKey('navigationArtwork'), composed);
          expect(fixture.rows.single['enabled'], false);
          _press(fixture);
          final request = fixture.root
              .takePendingMutations()
              .whereType<MenuActiveMutation>()
              .single;
          expect(request.id, item.id);
          expect(request.active, true);
          fixture.update(
            _AppBarMenuTrigger(leading: leading, composed: !composed),
          );
          expect(fixture.trigger.id, item.id);
          expect(
            fixture.trigger.properties.containsKey('navigationArtwork'),
            !composed,
          );
        }
      }
    },
  );

  test('iOS v3 retains the admitted older action-sheet declarations', () {
    final fixture = _Fixture(
      const _AppBarMenuTrigger(leading: true),
      platform: 1,
      capability: 6,
      itemCapability: 3,
      iosMajor: 17,
      iosMinor: 3,
    );
    expect(fixture.descriptor['version'], 3);
    expect(fixture.rows.single['enabled'], false);
    expect(fixture.trigger.properties['buttonHostedControl'], isNull);
    _press(fixture);
    expect(
      fixture.root.takePendingMutations().whereType<MenuActiveMutation>(),
      hasLength(1),
    );
  });

  test('iOS v4 keeps toolbar menu actions and explains controller limits', () {
    final controller = MenuController();
    var selected = 0;
    final fixture = _Fixture(
      _AppBarMenuTrigger(
        leading: true,
        controller: controller,
        onSelected: () => selected++,
      ),
      platform: 1,
      capability: 5,
      itemCapability: 4,
    );
    expect(fixture.trigger.viewType.value, 'AppBarIconButton');
    expect(fixture.trigger.properties['buttonHostedControl'], isNull);
    expect(controller.isOpen, false);
    expect(controller.open, throwsUnsupportedError);
    expect(controller.close, throwsUnsupportedError);
    _press(fixture);
    expect(
      fixture.root.takePendingMutations().whereType<MenuActiveMutation>(),
      isEmpty,
    );
    fixture.select(fixture.token);
    expect(selected, 1);

    final id = fixture.trigger.id;
    fixture.update(
      _AppBarMenuTrigger(
        leading: true,
        controller: controller,
        onSelected: () => selected += 10,
      ),
    );
    expect(fixture.trigger.id, id);
    fixture.select(fixture.token);
    expect(selected, 11);
  });

  test('declarative toolbar triggers reuse the admitted native menu paths', () {
    for (final (platform, capability, itemCapability, iosMajor) in [
      (2, 5, 1, 27),
      (1, 5, 4, 27),
      (1, 5, 3, 26),
      (1, 6, 3, 16),
    ]) {
      for (final leading in [true, false]) {
        var selected = 0;
        final fixture = _Fixture(
          _ToolbarMenuBar(
            leading: leading,
            items: [
              MenuItemButton(
                onPressed: () => selected++,
                child: const Text('Export'),
              ),
            ],
          ),
          platform: platform,
          capability: capability,
          itemCapability: itemCapability,
          iosMajor: iosMajor,
        );
        final trigger = fixture.trigger;
        final token = fixture.token;
        final direct = platform == 1 && itemCapability == 4;
        expect(trigger.viewType.value, 'AppBarIconButton');
        expect(trigger.eventTypes.contains('onPressed'), !direct);

        _press(fixture);
        final requests = fixture.root
            .takePendingMutations()
            .whereType<MenuActiveMutation>();
        if (direct) {
          expect(requests, isEmpty);
        } else {
          expect(requests.single.id, trigger.id);
          expect(requests.single.active, true);
        }
        fixture.root.acknowledgePendingMutations();
        fixture.select(token);
        expect(selected, 1);

        fixture.update(
          _ToolbarMenuBar(
            leading: leading,
            enabled: false,
            items: [
              MenuItemButton(
                onPressed: () => selected += 10,
                child: const Text('Export again'),
              ),
            ],
          ),
        );
        expect(fixture.trigger.id, trigger.id);
        expect(fixture.token, token);
        expect(fixture.rows.single['label'], 'Export again');
        expect(fixture.descriptor['enabled'], false);
        _press(fixture);
        fixture.select(token);
        expect(
          fixture.root.takePendingMutations().whereType<MenuActiveMutation>(),
          isEmpty,
        );
        expect(selected, 1);

        fixture.update(_ToolbarMenuBar(leading: leading, items: const []));
        _press(fixture);
        fixture.select(token);
        expect(
          fixture.root.takePendingMutations().whereType<MenuActiveMutation>(),
          isEmpty,
        );
        expect(selected, 1);
      }
    }
  });

  test('declarative toolbar menus diagnose body placement', () {
    expect(
      () => _Fixture(
        Scaffold(
          body: MenuAnchor.toolbar(
            builder: (_, press) => IconButton(
              onPressed: press,
              tooltip: 'Options',

              icon: const Icon(Icons.more_vert),
            ),

            menuChildren: const [],
          ),
        ),
      ),
      throwsA(
        isA<UnsupportedError>().having(
          (error) => error.message,
          'message',
          contains('AppBar.leading or AppBar.actions'),
        ),
      ),
    );
  });

  test('declarative menu trigger uses existing AppBar style precedence', () {
    const menu = _ToolbarMenuBar(
      leading: false,
      items: [MenuItemButton(child: Text('Disabled row'))],
      style: ButtonStyle(foregroundColor: WidgetStatePropertyAll(Colors.red)),
      ios: IOSBarItemStyle.standalone(foregroundColor: Colors.blue),
    );
    final android = _Fixture(menu, capability: 5);
    final ios = _Fixture(menu, platform: 1, capability: 5, itemCapability: 4);
    expect(
      android.trigger.properties['buttonIconColor'],
      NativeValue.color(Colors.red.value),
    );
    expect(
      ios.trigger.properties['buttonIconColor'],
      NativeValue.color(Colors.blue.value),
    );
    expect(ios.trigger.properties['buttonHostedControl'], isNull);
  });

  test(
    'Android toolbar builder preserves each admitted native button profile',
    () {
      const label = Text('Options');
      const icon = Icon(Icons.more_horiz);
      final variants = <(int, int, Widget Function(VoidCallback?))>[
        (
          2,
          2,
          (press) => IconButton.filled(
            onPressed: press,
            icon: icon,
            tooltip: 'Options',
          ),
        ),
        (
          2,
          3,
          (press) => IconButton.filledTonal(
            onPressed: press,
            icon: icon,
            tooltip: 'Options',
          ),
        ),
        (
          2,
          4,
          (press) => IconButton.outlined(
            onPressed: press,
            icon: icon,
            tooltip: 'Options',
          ),
        ),
        (1, 1, (press) => TextButton(onPressed: press, child: label)),
        (
          1,
          1,
          (press) =>
              TextButton.icon(onPressed: press, icon: icon, label: label),
        ),
        (1, 2, (press) => FilledButton(onPressed: press, child: label)),
        (
          1,
          2,
          (press) =>
              FilledButton.icon(onPressed: press, icon: icon, label: label),
        ),
        (1, 3, (press) => FilledButton.tonal(onPressed: press, child: label)),
        (
          1,
          3,
          (press) => FilledButton.tonalIcon(
            onPressed: press,
            icon: icon,
            label: label,
          ),
        ),
        (1, 4, (press) => OutlinedButton(onPressed: press, child: label)),
        (
          1,
          4,
          (press) =>
              OutlinedButton.icon(onPressed: press, icon: icon, label: label),
        ),
        (1, 5, (press) => ElevatedButton(onPressed: press, child: label)),
        (
          1,
          5,
          (press) =>
              ElevatedButton.icon(onPressed: press, icon: icon, label: label),
        ),
      ];
      for (final leading in [false, true]) {
        for (final (family, profile, makeButton) in variants) {
          Widget builder(BuildContext context, VoidCallback? press) =>
              makeButton(press);
          final fixture = _Fixture(
            _ToolbarBuilderBar(leading: leading, builder: builder),
            capability: 5,
          );
          final id = fixture.trigger.id;
          expect(
            fixture.trigger.properties['buttonHostedControl'],
            const NativeValue.int(1),
          );
          expect(
            fixture.trigger.properties['buttonFamily'],
            NativeValue.int(family),
          );
          expect(
            fixture.trigger.properties['buttonStyle'],
            NativeValue.int(profile),
          );
          if (family == 1) {
            expect(
              fixture.trigger.properties['title'],
              const NativeValue.string('Options'),
            );
          }
          _press(fixture);
          expect(
            fixture.root
                .takePendingMutations()
                .whereType<MenuActiveMutation>()
                .single
                .active,
            true,
          );
          fixture.root.acknowledgePendingMutations();
          fixture.update(
            _ToolbarBuilderBar(
              leading: leading,
              builder: builder,
              enabled: false,
            ),
          );
          expect(fixture.trigger.id, id);
          expect(fixture.descriptor['enabled'], false);
          expect(fixture.trigger.eventTypes, isNot(contains('onPressed')));
        }
      }
    },
  );

  test('toolbar builder preserves framework activation ownership', () {
    expect(
      () => _Fixture(
        _ToolbarBuilderBar(
          leading: true,
          builder: (_, press) =>
              TextButton(onPressed: () {}, child: const Text('Options')),
        ),
      ),
      throwsArgumentError,
    );
    expect(
      () => _Fixture(
        _ToolbarBuilderBar(
          leading: true,
          enabled: false,
          builder: (_, press) => TextButton(
            onPressed: press,
            onLongPress: () {},

            child: const Text('Options'),
          ),
        ),
      ),
      throwsArgumentError,
    );
  });

  test('toolbar builder retains compatible variant and row identity', () {
    const label = Text('Options');
    final fixture = _Fixture(
      _ToolbarBuilderBar(
        leading: true,
        builder: (_, press) =>
            FilledButton.tonal(onPressed: press, child: label),
      ),
      capability: 5,
    );
    final item = fixture.trigger.id;
    final owner = fixture.descriptor['owner'];
    final row = fixture.token;

    fixture.update(
      _ToolbarBuilderBar(
        leading: true,
        builder: (_, press) => FilledButton(onPressed: press, child: label),
      ),
    );
    expect(fixture.trigger.id, item);
    expect(fixture.trigger.properties['buttonStyle'], const NativeValue.int(2));
    expect(fixture.descriptor['owner'], owner);
    expect(fixture.token, row);

    fixture.update(
      _ToolbarBuilderBar(
        leading: true,
        builder: (_, press) => OutlinedButton(onPressed: press, child: label),
      ),
    );
    expect(fixture.trigger.id, isNot(item));
    expect(fixture.descriptor['owner'], isNot(owner));
    expect(fixture.token, row);
    _press(fixture);
    expect(
      fixture.root
          .takePendingMutations()
          .whereType<MenuActiveMutation>()
          .single
          .id,
      fixture.trigger.id,
    );
  });

  test('iOS toolbar builder uses a system title item on capable hosts', () {
    for (final leading in [false, true]) {
      final menu = _ToolbarBuilderBar(
        leading: leading,
        builder: (_, press) => TextButton(
          onPressed: press,

          child: const Text('Options', semanticsLabel: 'Menu options'),
        ),
      );
      final fixture = _Fixture(
        menu,
        platform: 1,
        capability: 5,
        itemCapability: 5,
      );
      final id = fixture.trigger.id;
      expect(fixture.trigger.properties['buttonHostedControl'], isNull);
      expect(
        fixture.trigger.properties['buttonIconTag'],
        const NativeValue.int(0),
      );
      expect(
        fixture.trigger.properties['title'],
        const NativeValue.string('Options'),
      );
      expect(
        fixture.trigger.properties['semanticsLabel'],
        const NativeValue.string('Menu options'),
      );
      expect(fixture.trigger.eventTypes, isNot(contains('onPressed')));
      _press(fixture);
      expect(
        fixture.root.takePendingMutations().whereType<MenuActiveMutation>(),
        isEmpty,
      );

      fixture.update(
        _ToolbarBuilderBar(
          leading: leading,
          enabled: false,
          builder: (_, press) =>
              TextButton(onPressed: press, child: const Text('New options')),
        ),
      );
      expect(fixture.trigger.id, id);
      expect(
        fixture.trigger.properties['title'],
        const NativeValue.string('New options'),
      );
      expect(fixture.descriptor['enabled'], false);

      expect(
        () => _Fixture(menu, platform: 1, capability: 5, itemCapability: 4),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'message',
            contains('capability 5'),
          ),
        ),
      );
    }
  });

  test('iOS toolbar builders reject triggers requiring configured labels', () {
    const icon = Icon.adaptive(
      sfSymbol: SFSymbols.ellipsis,
      material: Icons.more_horiz,
    );
    for (final builder in <Widget Function(BuildContext, VoidCallback?)>[
      (_, press) => TextButton.icon(
        onPressed: press,

        icon: icon,
        label: const Text('Options'),
      ),
      (_, press) =>
          FilledButton.tonal(onPressed: press, child: const Text('Options')),
    ]) {
      expect(
        () => _Fixture(
          _ToolbarBuilderBar(leading: true, builder: builder),
          platform: 1,
          capability: 5,
          itemCapability: 5,
        ),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'message',
            contains('plain title-only TextButton'),
          ),
        ),
      );
    }
  });

  test('Android menu association preserves ordinary button configuration', () {
    for (final avatar in [false, true]) {
      for (final enabled in [false, true]) {
        for (final style in <ButtonStyle?>[
          null,
          IconButton.styleFrom(padding: const EdgeInsets.all(6)),
        ]) {
          final ordinary = _Fixture(
            _EquivalentTriggerBar(
              menu: false,
              avatar: avatar,
              enabled: enabled,
              style: style,
            ),
          );
          final associated = _Fixture(
            _EquivalentTriggerBar(
              menu: true,
              avatar: avatar,
              enabled: enabled,
              style: style,
            ),
          );
          Map<String, NativeValue> appearance(_Fixture fixture) => {
            for (final entry in fixture.trigger.properties.entries)
              if (!{'menuAnchor', 'hostedSubtreeRoot'}.contains(entry.key))
                entry.key: entry.value,
          };
          expect(
            appearance(associated),
            appearance(ordinary),
            reason: 'avatar=$avatar enabled=$enabled style=$style',
          );
        }
      }
    }
  });

  for (final platform in [1, 2]) {
    test(
      'platform $platform live route authority gates actions without blocking lifecycle',
      () {
        var eligible = true;
        var oldCalls = 0, currentCalls = 0, closed = 0;
        final controller = MenuController();
        final fixture = _Fixture(
          NavigationActivity(
            active: true,
            nativeActionEligible: () => eligible,
            child: _MenuBar(
              controller: controller,
              items: [
                MenuItemButton(
                  key: const ValueKey('action'),
                  onPressed: () => oldCalls++,
                  child: const Text('Action'),
                ),
              ],
              onClose: () => closed++,
            ),
          ),
          platform: platform,
        );
        final id = fixture.trigger.id, token = fixture.token;
        _press(fixture);
        expect(
          fixture.root.takePendingMutations().whereType<MenuActiveMutation>(),
          hasLength(1),
        );
        fixture.root.acknowledgePendingMutations();
        _observe(fixture, true);

        // Navigation authority can change before the mounted tree rebuilds.
        // A still-registered native recipient is not sufficient authority.
        eligible = false;
        _press(fixture);
        fixture.select(token);
        expect(
          fixture.root.takePendingMutations().whereType<MenuActiveMutation>(),
          isEmpty,
        );
        expect(oldCalls, 0);
        _observe(fixture, false);
        expect(controller.isOpen, false);
        expect(
          closed,
          1,
          reason: 'Covered owners still receive native completion',
        );

        fixture.update(
          NavigationActivity(
            active: true,
            nativeActionEligible: () => eligible,
            child: _MenuBar(
              controller: controller,
              items: [
                MenuItemButton(
                  key: const ValueKey('action'),
                  onPressed: () => currentCalls++,
                  child: const Text('Action'),
                ),
              ],
            ),
          ),
        );
        expect(fixture.trigger.id, id);
        expect(fixture.token, token);
        fixture.select(token);
        expect(currentCalls, 0);
        eligible = true;
        _press(fixture);
        expect(
          fixture.root.takePendingMutations().whereType<MenuActiveMutation>(),
          hasLength(1),
        );
        fixture.select(token);
        expect(oldCalls, 0);
        expect(currentCalls, 1);
      },
    );

    test(
      'platform $platform current callback, keyed membership, checked and disabled',
      () {
        var old = 0, current = 0;
        final c = MenuController();
        final f = _Fixture(
          _CheckedBar(controller: c, onSelected: () => old++),
          platform: platform,
        );
        final id = f.trigger.id, token = f.token;
        expect(f.rows[1]['enabled'], false);
        f.select(token);
        expect(old, 1);
        f.update(
          _CheckedBar(
            controller: c,
            onSelected: () => current++,
            checked: true,
          ),
        );
        expect(f.trigger.id, id);
        expect(f.token, token);
        expect(f.rows[0]['checked'], true);
        f.select(token);
        expect((old, current), (1, 1));
        f.update(_CheckedBar(controller: c));
        f.select(token);
        expect(current, 1);
        f.update(_MenuBar(controller: c, items: const []));
        f.select(token);
        f.update(_CheckedBar(controller: c, onSelected: () => current++));
        expect(f.token, isNot(token));
        f.select(token);
        expect(current, 1);
        f.select(f.token);
        expect(current, 2);
      },
    );

    test(
      'platform $platform ordinary disabled icon variants cannot activate',
      () {
        final c = MenuController();
        final f = _Fixture(
          _MenuBar(
            controller: c,
            enabled: false,
            items: const [MenuItemButton(child: Text('Disabled'))],
          ),
          platform: platform,
        );
        expect(f.trigger.properties['enabled'], const NativeValue.bool(false));
        expect(f.trigger.eventTypes, isNot(contains('onPressed')));
        c.open();
        expect(
          f.root.takePendingMutations().whereType<MenuActiveMutation>(),
          isEmpty,
        );
        for (final button in [
          const IconButton(onPressed: null, icon: Icon(Icons.more_vert)),
          const IconButton.filled(onPressed: null, icon: Icon(Icons.more_vert)),
          const IconButton.filledTonal(
            onPressed: null,
            icon: Icon(Icons.more_vert),
          ),
          const IconButton.outlined(
            onPressed: null,
            icon: Icon(Icons.more_vert),
          ),
        ]) {
          expect(button.enabled, false);
          expect(button.callbacks, isEmpty);
        }
        expect(
          const TextButton(onPressed: null, child: Text('x')).enabled,
          false,
        );
        expect(const Button(label: 'x', onPressed: null).callbacks, isEmpty);
      },
    );

    test(
      'platform $platform explicit opening, asynchronous lifecycle and current callbacks',
      () {
        var opened = 0, closed = 0;
        final c = MenuController();
        final f = _Fixture(
          _MenuBar(
            controller: c,
            items: const [MenuItemButton(child: Text('Export'))],
            onOpen: () => opened++,
            onClose: () => closed++,
          ),
          platform: platform,
        );
        _press(f);
        expect(c.isOpen, false);
        final commands = f.root
            .takePendingMutations()
            .whereType<MenuActiveMutation>()
            .toList();
        expect(commands.single.active, true);
        _observe(f, true);
        expect(c.isOpen, true);
        expect(opened, 1);
        _observe(f, true);
        expect(opened, 1);
        _observe(f, false, owner: commands.single.owner + 1);
        expect(c.isOpen, true);
        c.close();
        expect(c.isOpen, true);
        _observe(f, false);
        expect(c.isOpen, false);
        expect(closed, 1);
        c.closeChildren();
        f.update(
          _MenuBar(
            controller: c,
            decline: true,
            items: const [MenuItemButton(child: Text('Export'))],
          ),
        );
        _press(f);
        expect(c.isOpen, false);
      },
    );

    test(
      'platform $platform disabled and empty updates invalidate snapshot selection',
      () {
        var selected = 0, opened = 0, closed = 0;
        final c = MenuController();
        final rows = [
          MenuItemButton(
            key: const ValueKey('row'),
            onPressed: () => selected++,
            child: const Text('Action'),
          ),
        ];
        final f = _Fixture(
          _MenuBar(
            controller: c,
            items: rows,
            onOpen: () => opened++,
            onClose: () => closed++,
          ),
          platform: platform,
        );
        final oldToken = f.token;
        _observe(f, true);
        f.update(
          _MenuBar(
            controller: c,
            items: rows,
            enabled: false,
            onClose: () => closed += 10,
          ),
        );
        f.select(oldToken);
        expect(selected, 0);
        expect(
          c.isOpen,
          true,
          reason: 'requesting dismissal must not fabricate completion',
        );
        _observe(f, false);
        expect((opened, closed), (1, 10));
        f.update(_MenuBar(controller: c, items: const []));
        c.open();
        expect(
          f.root.takePendingMutations().whereType<MenuActiveMutation>(),
          isEmpty,
        );
        f.select(oldToken);
        expect(selected, 0);
        f.update(const Text('Removed'));
        expect(c.isOpen, false);
        expect(() => c.open(), throwsStateError);
        c.close();
      },
    );

    test(
      'platform $platform trigger replacement retires observed activity',
      () {
        final c = MenuController();
        final observations = <bool?>[];
        final f = _Fixture(
          _MenuBar(controller: c, items: const [], observations: observations),
          platform: platform,
        );
        final oldId = f.trigger.id;
        final oldOwner = int.parse(f.descriptor['owner'] as String, radix: 16);
        _observe(f, true);
        f.update(
          _MenuBar(
            controller: c,
            triggerKey: const ValueKey('replacement'),
            observations: observations,
            items: const [],
          ),
        );
        expect(f.trigger.id, isNot(oldId));
        expect(c.isOpen, false);
        expect(observations.last, false);
        _observe(f, true, owner: oldOwner);
        expect(c.isOpen, false);
      },
    );

    test('platform $platform controller replacement and retained trigger', () {
      _Avatar.mounts = 0;
      final a = MenuController(), b = MenuController();
      final f = _Fixture(_AvatarBar(controller: a), platform: platform);
      final id = f.trigger.id,
          owner = int.parse(f.descriptor['owner'] as String, radix: 16);
      _observe(f, true);
      expect(a.isOpen, true);
      f.update(_AvatarBar(controller: b));
      expect(a.isOpen, false);
      expect(b.isOpen, false);
      expect(() => a.open(), throwsStateError);
      a.close();
      expect(f.trigger.id, id);
      expect(_Avatar.mounts, platform == 2 ? 1 : 0);
      _observe(f, true, owner: owner);
      expect(b.isOpen, false);
      f.update(const Text('Removed'));
      expect(b.isOpen, false);
      expect(() => b.open(), throwsStateError);
    });
  }

  test('old hosts reject facade rather than dropping essential actions', () {
    expect(
      () => _Fixture(
        _MenuBar(controller: MenuController(), items: const []),
        capability: 1,
      ),
      throwsUnsupportedError,
    );
  });
  test(
    'row declarations fail outside an anchor; unsupported row content fails clearly',
    () {
      expect(
        () => _Fixture(const MenuItemButton(child: Text('x'))),
        throwsStateError,
      );
      expect(
        () => _Fixture(
          _MenuBar(
            controller: MenuController(),
            items: const [
              CheckboxMenuButton(
                value: null,
                onChanged: null,
                child: Text('x'),
              ),
            ],
          ),
        ),
        throwsArgumentError,
      );
      expect(
        () => _Fixture(
          _MenuBar(
            controller: MenuController(),
            items: const [
              MenuItemButton(closeOnActivate: false, child: Text('x')),
            ],
          ),
        ),
        throwsUnsupportedError,
      );
    },
  );
}

class _ColorMenuCase extends StatelessWidget {
  const _ColorMenuCase({
    required this.controller,
    required this.body,
    required this.enabled,
    required this.style,
    required this.onSelected,
    this.explicit = false,
  });

  final MenuController controller;
  final bool body;
  final bool enabled;
  final ButtonStyle? style;
  final VoidCallback onSelected;
  final bool explicit;

  @override
  Widget build(BuildContext context) {
    final items = [
      MenuItemButton(
        onPressed: enabled ? onSelected : null,
        style: style,
        leadingIcon: Icon.adaptive(
          material: Icons.person,
          sfSymbol: SFSymbols.person,
          color: explicit ? const Color(0xff9c27b0) : null,
        ),
        child: const Text('Command'),
      ),
    ];
    return body
        ? _BodyMenu(controller: controller, items: items)
        : _MenuBar(controller: controller, items: items);
  }
}
