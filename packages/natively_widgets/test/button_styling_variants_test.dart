import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart' hide VoidCallback;
import 'package:test/test.dart';

class _Measurement extends IntrinsicMeasurementService {
  final buttonRequests = <ConfiguredButtonMeasurementRequest>[];

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(40, 20));

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      requests.map(measure).toList();

  @override
  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) {
    buttonRequests.addAll(requests);
    return requests
        .map((_) => const MeasurementResult(size: Size(48, 48)))
        .toList();
  }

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
    int platform = 2,
    int capability = 2,
    int subtreeCapability = 1,
    int labelVariantsCapability = 0,
    int? iosMajor,
    int iosMinor = 0,
  }) {
    engine = NativelyEngine(layoutOwner: owner, consumer: _Consumer());
    root =
        NativeControlRoot(
            measurementService: measurement,
            child: _TestEnvironment(direction: direction, child: child),
          ).createElement()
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
              appBarMenuVersion: capability,
              appBarButtonHostingVersion: platform == 1 ? 2 : 1,
              appBarSubtreeVersion: subtreeCapability,
              staticAppBarMeasurementVersion: 4,
              nativeButtonTypographyVersion: 1,
              nativeButtonIconMetricsVersion: 1,
              labelButtonVariantsVersion: labelVariantsCapability,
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

  final direction = TextDirection.ltr;

  final owner = LayoutOwner();
  final measurement = _Measurement();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;

  NativeNode get trigger => engine.committedSnapshot.nodes.values.singleWhere(
    (n) =>
        n.properties['semanticsLabel'] == const NativeValue.string('Subject'),
  );
  Map<String, dynamic> get descriptor =>
      jsonDecode((trigger.properties['menuAnchor'] as NativeStringValue).value)
          as Map<String, dynamic>;
  List<Map<String, dynamic>> get rows =>
      (descriptor['items'] as List).cast<Map<String, dynamic>>();

  String get token => rows.first['token'] as String;

  void dispose() {
    owner.rootNode = null;
    root.deactivate();
    root.unmount();
  }

  void select(String token) => root.dispatchEvent(
    NativeEventDescriptor(nodeId: trigger.id, eventType: 'nativeMenuSelect'),
    (ByteData(8)..setUint64(0, int.parse(token, radix: 16), Endian.little))
        .buffer
        .asUint8List(),
  );

  void update(Widget child) {
    root.update(
      NativeControlRoot(
        measurementService: measurement,
        child: _TestEnvironment(direction: direction, child: child),
      ),
    );
    engine.flush();
  }
}

class _TestEnvironment extends StatelessWidget {
  const _TestEnvironment({required this.direction, required this.child});

  final TextDirection direction;
  final Widget child;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: direction,
    child: MediaQuery(
      data: const MediaQueryData(size: Size(400, 800)),
      child: child,
    ),
  );
}

class _Case extends StatelessWidget {
  const _Case({
    required this.profile,
    required this.slot,
    this.menu = false,
    this.enabled = true,
    this.selected = false,
    this.style,
    this.themeStyle,
    this.iconColor,
    this.ios,
    this.states,
    this.callback,
  });

  final int profile;
  final int slot;
  final bool menu;
  final bool enabled;
  final bool selected;
  final ButtonStyle? style;
  final ButtonStyle? themeStyle;
  final Color? iconColor;
  final IOSButtonConfiguration? ios;
  final WidgetStatesController? states;
  final void Function()? callback;

  @override
  Widget build(BuildContext context) {
    final icon = Icon.adaptive(
      material: Icons.add,
      sfSymbol: SFSymbols.plus,
      color: iconColor,
    );
    final action = enabled ? callback ?? () {} : null;
    final button = switch (profile) {
      1 => IconButton(
        onPressed: action,
        icon: icon,
        tooltip: 'Subject',
        style: style,
        ios: ios,
        isSelected: selected,
        statesController: states,
      ),
      2 => IconButton.filled(
        onPressed: action,
        icon: icon,
        tooltip: 'Subject',
        style: style,
        ios: ios,
        isSelected: selected,
        statesController: states,
      ),
      3 => IconButton.filledTonal(
        onPressed: action,
        icon: icon,
        tooltip: 'Subject',
        style: style,
        ios: ios,
        isSelected: selected,
        statesController: states,
      ),
      _ => IconButton.outlined(
        onPressed: action,
        icon: icon,
        tooltip: 'Subject',
        style: style,
        ios: ios,
        isSelected: selected,
        statesController: states,
      ),
    };
    final subject = menu
        ? MenuAnchor(
            menuChildren: [
              MenuItemButton(onPressed: () {}, child: const Text('Select')),
            ],
            child: button,
          )
        : button;
    return IconButtonTheme(
      data: IconButtonThemeData(style: themeStyle),
      child: slot == 0
          ? subject
          : Scaffold(
              appBar: AppBar(
                leading: slot == 1 ? subject : null,
                actions: slot == 2 ? [subject] : const [],
              ),
            ),
    );
  }
}

class _LabelThemeCases extends StatelessWidget {
  const _LabelThemeCases({
    required this.tonal,
    this.outlineForeground = const Color(0xff778899),
  });

  final bool tonal;
  final Color outlineForeground;

  @override
  Widget build(BuildContext context) {
    const local = ButtonStyle(
      foregroundColor: WidgetStatePropertyAll(Color(0xff445566)),
    );

    return Theme(
      data: ThemeData(
        brightness: Brightness.light,
        filledButtonTheme: const FilledButtonThemeData(
          style: ButtonStyle(
            backgroundColor: WidgetStatePropertyAll(Color(0xff000000)),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: ButtonStyle(
            foregroundColor: WidgetStatePropertyAll(outlineForeground),
          ),
        ),
      ),

      child: FilledButtonTheme(
        data: const FilledButtonThemeData(
          style: ButtonStyle(
            backgroundColor: WidgetStatePropertyAll(Color(0xff112233)),
          ),
        ),

        child: Column(
          children: [
            tonal
                ? const FilledButton.tonal(
                    onPressed: null,
                    style: local,

                    child: Text('Primary'),
                  )
                : const FilledButton(
                    onPressed: null,
                    style: local,

                    child: Text('Primary'),
                  ),

            const OutlinedButton(onPressed: null, child: Text('Outline')),

            const ElevatedButton(onPressed: null, child: Text('Raise')),
          ],
        ),
      ),
    );
  }
}

class _LabelAppearanceCases extends StatelessWidget {
  const _LabelAppearanceCases({this.ios});

  final IOSButtonStyle? ios;

  @override
  Widget build(BuildContext context) {
    const icon = Icon.adaptive(material: Icons.add, sfSymbol: SFSymbols.plus);

    return Column(
      children: [
        FilledButton(onPressed: null, ios: ios, child: const Text('Filled')),

        FilledButton.tonalIcon(
          onPressed: null,
          ios: ios,

          icon: icon,
          label: const Text('Tonal'),
        ),

        OutlinedButton.icon(
          onPressed: null,
          ios: ios,

          icon: icon,
          label: const Text('Outlined'),
        ),

        ElevatedButton(
          onPressed: null,
          ios: ios,
          child: const Text('Elevated'),
        ),
      ],
    );
  }
}

class _ThemedIOSButton extends StatelessWidget {
  const _ThemedIOSButton(this.fill);

  final Color? fill;

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
        brightness: Brightness.light,
        filledButtonTheme: FilledButtonThemeData(
          ios: fill == null ? null : IOSButtonStyle(backgroundColor: fill),
        ),
      ),

      child: FilledButton(
        ios: const IOSButtonStyle(foregroundColor: Color(0xFFFFFF00)),
        onPressed: () {},

        child: const Text('Palette'),
      ),
    );
  }
}

void main() {
  test('component iOS fill updates and clears on the same native button', () {
    final fixture = _Fixture(
      const _ThemedIOSButton(Color(0xFF6045B8)),
      platform: 1,
      labelVariantsCapability: 1,
    );
    addTearDown(fixture.dispose);

    NativeNode control() =>
        fixture.engine.committedSnapshot.nodes.values.singleWhere(
          (node) =>
              node.properties['title'] == const NativeValue.string('Palette'),
        );

    final id = control().id;
    expect(
      control().properties['buttonBackground'],
      const NativeValue.color(0xFF6045B8),
    );
    fixture.update(const _ThemedIOSButton(Color(0xFFE890D0)));
    expect(
      control().properties['buttonBackground'],
      const NativeValue.color(0xFFE890D0),
    );
    expect(
      control().properties['textColor'],
      const NativeValue.color(0xFFFFFF00),
    );
    fixture.update(const _ThemedIOSButton(null));
    expect(control().properties['buttonBackground'], isNull);
    expect(control().id, id);
  });
  group('native label profiles', () {
    for (final platform in [1, 2]) {
      test('partial iOS styles preserve body label variants ($platform)', () {
        final fixture = _Fixture(
          const _LabelAppearanceCases(),
          platform: platform,
          labelVariantsCapability: 1,
        );
        addTearDown(fixture.dispose);

        const factories = {
          'Filled': IOSButtonAppearance.filled,
          'Tonal': IOSButtonAppearance.tinted,
          'Outlined': IOSButtonAppearance.bordered,
          'Elevated': IOSButtonAppearance.bordered,
        };
        NativeNode button(String title) =>
            fixture.engine.committedSnapshot.nodes.values.singleWhere(
              (node) => node.properties['title'] == NativeValue.string(title),
            );

        final ids = {
          for (final title in factories.keys) title: button(title).id,
        };
        for (final style in [
          const IOSButtonStyle(
            foregroundColor: Colors.blue,
            controlSize: IOSControlSize.large,
          ),
          const IOSButtonStyle(appearance: IOSButtonAppearance.borderedTinted),
          null,
        ]) {
          fixture.measurement.buttonRequests.clear();
          fixture.update(_LabelAppearanceCases(ios: style));

          for (final entry in factories.entries) {
            final title = entry.key;
            final expected = switch (style) {
              null => 0,
              _ when platform == 2 => 0,
              _ => (style.appearance ?? entry.value).index + 1,
            };
            final control = button(title);
            expect(control.id, ids[title]);
            expect(
              control.properties['buttonIOSAppearance'],
              expected == 0 ? isNull : NativeValue.int(expected),
              reason: title,
            );
            final requests = fixture.measurement.buttonRequests.where(
              (request) => request.title == title,
            );
            if (expected != 0) expect(requests, isNotEmpty, reason: title);
            expect(
              requests,
              everyElement(
                predicate<ConfiguredButtonMeasurementRequest>(
                  (request) => request.iosAppearance == expected,
                ),
              ),
            );
          }
        }
      });
    }

    test(
      'component scope, local style and null fallback resolve independently',
      () {
        final fixture = _Fixture(
          const _LabelThemeCases(tonal: false),
          labelVariantsCapability: 1,
        );
        addTearDown(fixture.dispose);

        NativeNode control(String title) =>
            fixture.engine.committedSnapshot.nodes.values.singleWhere(
              (node) => node.properties['title'] == NativeValue.string(title),
            );

        final first = control('Primary');
        expect(first.properties['buttonStyle'], const NativeValue.int(2));
        expect(
          first.properties['textColor'],
          const NativeValue.color(0xff445566),
        );
        expect(
          first.properties['buttonBackground'],
          const NativeValue.color(0xff112233),
        );
        final outline = control('Outline');
        expect(
          outline.properties['textColor'],
          const NativeValue.color(0xff778899),
        );
        expect(control('Raise').properties['buttonBackground'], isNull);

        fixture.update(
          const _LabelThemeCases(
            tonal: false,
            outlineForeground: Color(0xffaabbcc),
          ),
        );
        expect(control('Outline').id, outline.id);
        expect(
          control('Outline').properties['textColor'],
          const NativeValue.color(0xffaabbcc),
        );

        fixture.update(const _LabelThemeCases(tonal: true));
        final updated = control('Primary');
        expect(updated.id, first.id);
        expect(updated.properties['buttonStyle'], const NativeValue.int(3));
        expect(
          updated.properties['textColor'],
          const NativeValue.color(0xff445566),
        );
      },
    );

    test('an older host fails before publishing a new profile', () {
      final fixture = _Fixture(
        const TextButton(onPressed: null, child: Text('Before')),
      );
      addTearDown(fixture.dispose);
      final snapshot = fixture.engine.committedSnapshot;

      expect(
        () => fixture.update(const _LabelThemeCases(tonal: true)),
        throwsA(
          isA<UnsupportedError>().having(
            (error) => error.message,
            'message',
            contains('Rebuild the native app'),
          ),
        ),
      );
      expect(fixture.engine.committedSnapshot, same(snapshot));
    });
  });

  group('independent native paint and touch allocations', () {
    test('UIKit visual and target sizes resolve separately and clear live', () {
      final fixture = _Fixture(
        const _SizingControl(
          ios: true,
          themeIOS: IOSButtonStyle(minimumTapTargetSize: Size(48, 48)),
          localIOS: IOSButtonStyle(visualSize: Size(32, 32)),
        ),
        platform: 1,
      );
      addTearDown(fixture.dispose);
      final identity = fixture.trigger.id;
      expect(fixture.trigger.dartFrame!.width, 48);
      expect(
        fixture.trigger.properties['buttonVisualInsetX'],
        const NativeValue.double(8),
      );
      expect(
        fixture.trigger.properties['buttonVisualInsetY'],
        const NativeValue.double(8),
      );

      fixture.update(
        const _SizingControl(
          ios: true,
          themeIOS: IOSButtonStyle(
            visualSize: Size(32, 32),
            minimumTapTargetSize: Size(48, 48),
          ),
          localIOS: IOSButtonStyle(minimumTapTargetSize: Size(20, 40)),
        ),
      );
      expect(fixture.trigger.dartFrame!.width, 32);
      expect(fixture.trigger.dartFrame!.height, 40);
      expect(
        fixture.trigger.properties['buttonVisualInsetY'],
        const NativeValue.double(4),
      );

      fixture.update(const _SizingControl(ios: true));
      expect(fixture.trigger.id, identity);
      expect(fixture.trigger.dartFrame!.width, 48);
      expect(fixture.trigger.properties['buttonVisualInsetX'], isNull);
    });

    test('Android ignores iOS visual and target sizes', () {
      final fixture = _Fixture(
        const _SizingControl(
          ios: true,
          localIOS: IOSButtonStyle(
            visualSize: Size(24, 24),
            minimumTapTargetSize: Size(70, 70),
          ),
        ),
      );
      addTearDown(fixture.dispose);
      expect(fixture.trigger.dartFrame!.width, 48);
      expect(fixture.trigger.properties['buttonVisualInsetX'], isNull);
    });

    for (final platform in [1, 2]) {
      for (final ios in [false, true]) {
        test('size/target/update/clear platform=$platform ios=$ios', () {
          final fixture = _Fixture(
            _SizingControl(
              ios: ios,
              fixed: const Size(32, 32),
              target: .padded,
            ),
            platform: platform,
          );
          addTearDown(fixture.dispose);
          final identity = fixture.trigger.id;
          if (platform == 1 && ios) {
            expect(fixture.trigger.properties['buttonVisualInsetX'], isNull);
            fixture.update(
              const _SizingControl(
                ios: true,
                fixed: Size(32, 32),
                target: .shrinkWrap,
              ),
            );
            expect(fixture.trigger.id, identity);
            expect(fixture.trigger.dartFrame!.width, 48);
            expect(fixture.trigger.properties['buttonVisualInsetX'], isNull);
            return;
          }
          expect(fixture.trigger.dartFrame!.width, 48);
          expect(fixture.trigger.dartFrame!.height, 48);
          expect(
            fixture.trigger.properties['buttonVisualInsetX'],
            const NativeValue.double(8),
          );
          expect(
            fixture.trigger.properties['buttonVisualInsetY'],
            const NativeValue.double(8),
          );

          fixture.update(
            _SizingControl(
              ios: ios,
              fixed: const Size(32, 32),
              target: .shrinkWrap,
            ),
          );
          expect(fixture.trigger.id, identity);
          expect(fixture.trigger.dartFrame!.width, 32);
          expect(
            fixture.trigger.properties['buttonVisualInsetX'],
            const NativeValue.double(0),
          );

          fixture.update(_SizingControl(ios: ios, fixed: const Size(32, 32)));
          expect(fixture.trigger.id, identity);
          expect(
            fixture.trigger.dartFrame!.width,
            32,
            reason: 'Explicit visible bounds work without a tap-target switch',
          );

          fixture.update(_SizingControl(ios: ios));
          expect(fixture.trigger.id, identity);
          expect(
            fixture.trigger.properties.containsKey('buttonVisualInsetX'),
            false,
          );
        });
      }
    }
  });

  for (final platform in [1, 2]) {
    for (var profile = 1; profile <= 4; profile++) {
      for (var slot = 0; slot <= 2; slot++) {
        final systemItem = platform == 1 && slot != 0;
        test(
          'local icon foreground beats theme icon platform=$platform profile=$profile slot=$slot',
          () {
            final fixture = _Fixture(
              _Case(
                profile: profile,
                slot: slot,
                style: IconButton.styleFrom(foregroundColor: Colors.red),
                themeStyle: const ButtonStyle(
                  iconColor: WidgetStatePropertyAll(Colors.green),
                ),
              ),
              platform: platform,
              capability: 4,
            );
            addTearDown(fixture.dispose);
            final colorProperty = platform == 1 && slot != 0 && profile == 2
                ? 'buttonIOSBarForegroundColor'
                : 'buttonIconColor';
            expect(
              fixture.trigger.properties[colorProperty],
              NativeValue.color(Colors.red.value),
            );
          },
        );

        if (!systemItem) {
          test(
            'menu association leaves native style unchanged platform=$platform profile=$profile slot=$slot',
            () {
              const style = ButtonStyle(
                foregroundColor: WidgetStatePropertyAll(Colors.red),
                padding: WidgetStatePropertyAll(EdgeInsets.all(10)),
                side: WidgetStatePropertyAll(
                  BorderSide(color: Colors.green, width: 2),
                ),
              );
              final ordinary = _Fixture(
                _Case(profile: profile, slot: slot, style: style),
                platform: platform,
                capability: 4,
              );
              final menu = _Fixture(
                _Case(profile: profile, slot: slot, style: style, menu: true),
                platform: platform,
                capability: 4,
              );
              addTearDown(ordinary.dispose);
              addTearDown(menu.dispose);
              final properties = Map.of(menu.trigger.properties)
                ..remove('menuAnchor');
              expect(properties, ordinary.trigger.properties);
              expect(menu.trigger.dartFrame, ordinary.trigger.dartFrame);
              expect(
                menu.trigger.hasNativeOwnedGeometry,
                ordinary.trigger.hasNativeOwnedGeometry,
              );
            },
          );
        }

        for (final menu in [false, if (!systemItem) true]) {
          test(
            'retained state/style/clear platform=$platform profile=$profile slot=$slot menu=$menu',
            () {
              final states = WidgetStatesController();
              addTearDown(states.dispose);
              var calls = 0;
              final foreground = const WidgetStateProperty<Color?>.fromMap({
                WidgetState.disabled: Color(0xffef9a9a),
                WidgetState.selected: Colors.blue,
                WidgetState.focused: Color(0xffff9800),
                WidgetState.pressed: Color(0xff9c27b0),
                WidgetState.any: Colors.red,
              });
              final style = ButtonStyle(
                foregroundColor: foreground,
                iconSize: const WidgetStatePropertyAll(30),
                padding: const WidgetStatePropertyAll(EdgeInsets.all(10)),
                side: const WidgetStatePropertyAll(
                  BorderSide(color: Colors.green, width: 2),
                ),
              );
              final fixture = _Fixture(
                _Case(
                  profile: profile,
                  slot: slot,
                  menu: menu,
                  states: states,
                  style: style,
                  callback: () => calls++,
                ),
                platform: platform,
                capability: 4,
              );
              addTearDown(fixture.dispose);
              void update({
                ButtonStyle? local,
                ButtonStyle? theme,
                Color? icon,
                bool enabled = true,
                bool selected = false,
                IOSButtonConfiguration? ios,
              }) => fixture.update(
                _Case(
                  profile: profile,
                  slot: slot,
                  menu: menu,
                  enabled: enabled,
                  selected: selected,
                  states: states,
                  style: local,
                  themeStyle: theme,
                  iconColor: icon,
                  ios: ios,
                  callback: () => calls++,
                ),
              );
              final id = fixture.trigger.id;
              void color(Color expected) {
                final prominent =
                    fixture.trigger.properties['buttonIOSBarProminent'] ==
                    const NativeValue.bool(true);
                final property = prominent
                    ? 'buttonIOSBarForegroundColor'
                    : 'buttonIconColor';
                expect(fixture.trigger.id, id);
                expect(
                  fixture.trigger.properties[property],
                  NativeValue.color(expected.value),
                );
              }

              color(Colors.red);
              expect(
                fixture.trigger.properties['buttonIconSize'],
                const NativeValue.double(30),
              );
              expect(
                fixture.trigger.properties['buttonBorderWidth'],
                systemItem ? null : const NativeValue.double(2),
              );
              states.update(WidgetState.pressed, true);
              fixture.engine.flush();
              color(const Color(0xff9c27b0));
              states.update(WidgetState.pressed, false);
              states.update(WidgetState.focused, true);
              fixture.engine.flush();
              color(const Color(0xffff9800));
              update(local: style, selected: true);
              color(Colors.blue);
              update(local: style, enabled: false, selected: true);
              color(const Color(0xffef9a9a));
              fixture.root.dispatchEvent(
                NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
              );
              expect(calls, 0);
              update(local: style, icon: Colors.green);
              color(Colors.green);
              fixture.root.dispatchEvent(
                NativeEventDescriptor(nodeId: id, eventType: 'onPressed'),
              );
              expect(calls, 1);
              states.update(WidgetState.focused, false);
              update(theme: style);
              color(Colors.red);
              if (platform == 1) {
                update(
                  local: style,
                  icon: Colors.green,
                  ios: slot == 0
                      ? const IOSButtonStyle(foregroundColor: Colors.blue)
                      : const IOSBarItemStyle.shared(
                          foregroundColor: Colors.blue,
                        ),
                );
                color(Colors.blue);
              }
              update();
              expect(fixture.trigger.id, id);
              expect(
                fixture.trigger.properties,
                isNot(contains('buttonIconColor')),
              );
              expect(
                fixture.trigger.properties,
                isNot(contains('buttonBorderWidth')),
              );
              expect(
                fixture.trigger.properties['buttonIconSize'],
                NativeValue.double(platform == 1 ? 0 : -1),
              );
            },
          );
        }
      }
    }
  }
}

class _SizingControl extends StatelessWidget {
  const _SizingControl({
    required this.ios,
    this.fixed,
    this.target,
    this.themeIOS,
    this.localIOS,
  });

  final IOSButtonStyle? themeIOS;
  final IOSButtonStyle? localIOS;
  final bool ios;
  final Size? fixed;
  final MaterialTapTargetSize? target;

  @override
  Widget build(BuildContext context) {
    return IconButtonTheme(
      data: IconButtonThemeData(ios: themeIOS),

      child: Align(
        child: IconButton.filled(
          tooltip: "Subject",
          onPressed: () {},
          ios:
              localIOS ??
              (ios ? const IOSButtonStyle(appearance: .filled) : null),
          style: IconButton.styleFrom(
            fixedSize: fixed,
            maximumSize: fixed,
            tapTargetSize: target,
          ),

          icon: const Icon.adaptive(
            material: Icons.mic,
            sfSymbol: SFSymbols.micFill,
          ),
        ),
      ),
    );
  }
}
