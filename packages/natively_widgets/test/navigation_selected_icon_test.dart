import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart'
    show Brightness, Color, TextDirection, ValueKey;
import 'package:natively_framework/natively_framework.dart'
    show BuildContext, StatelessWidget, Widget;
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _BarMeasurement extends FakeIntrinsicMeasurementService {
  @override
  double measureNavigationBar({
    required double width,
    required double maxHeight,
    required String configuration,
  }) => 56;
}

class _StaticTabBody extends StatelessWidget {
  const _StaticTabBody({required this.name, this.nestedSafeArea = false});

  final String name;
  final bool nestedSafeArea;

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(2, 3, 4, 20),

      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,

        children: [Text('$name top'), Text('$name bottom')],
      ),
    );
    return nestedSafeArea ? SafeArea(child: content) : content;
  }
}

class _StaticTabScaffold extends StatelessWidget {
  const _StaticTabScaffold({
    required this.index,
    required this.bar,
    this.extendWithoutBars = false,
  });

  final int index;
  final NavigationBar? bar;
  final bool extendWithoutBars;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: const MediaQueryData(
        size: Size(300, 200),
        padding: EdgeInsets.fromLTRB(7, 18, 9, 24),
        viewPadding: EdgeInsets.fromLTRB(7, 18, 9, 24),
      ),

      child: Scaffold(
        bottomNavigationBar: bar,
        extendBody: extendWithoutBars,
        extendBodyBehindAppBar: extendWithoutBars,

        body: IndexedStack(
          index: index,
          alignment: Alignment.topLeft,
          sizing: StackFit.expand,

          children: const [
            _StaticTabBody(name: 'Direct'),

            Scaffold(
              body: _StaticTabBody(name: 'Nested', nestedSafeArea: true),
            ),
          ],
        ),
      ),
    );
  }
}

class _ApplicationThemedBar extends StatelessWidget {
  const _ApplicationThemedBar({required this.paired, this.ios, this.appBar});

  final bool paired;
  final IOSNavigationBarOptions? ios;
  final AppBar? appBar;

  @override
  Widget build(BuildContext context) {
    if (!paired) return _ApplicationBarScaffold(ios: ios);

    return NavigationShell.builder(
      branches: const [
        NavigationBranch(key: ValueKey(0), body: SizedBox()),

        NavigationBranch(key: ValueKey(1), body: SizedBox()),
      ],

      builder: (context, shell) =>
          _ApplicationBarScaffold(shell: shell, ios: ios, appBar: appBar),
    );
  }
}

class _ApplicationBarScaffold extends StatelessWidget {
  const _ApplicationBarScaffold({this.shell, this.ios, this.appBar});

  final NavigationShell? shell;
  final IOSNavigationBarOptions? ios;
  final AppBar? appBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,

      body: shell ?? const SizedBox.expand(),

      bottomNavigationBar: NavigationBar(
        selectedIndex: shell?.currentIndex ?? 0,
        onDestinationSelected: shell?.goBranch,
        elevation: 3,
        ios: ios,

        destinations: const [
          NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.home,
              sfSymbol: SFSymbols.house,
            ),
            label: 'Home',
          ),

          NavigationDestination(
            icon: Icon.adaptive(material: Icons.star, sfSymbol: SFSymbols.star),
            label: 'Other',
          ),
        ],
      ),
    );
  }
}

class _ScopedBar extends StatelessWidget {
  const _ScopedBar({required this.explicit, required this.maintainInset});

  final bool explicit;
  final bool maintainInset;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: const MediaQueryData(
        size: Size(300, 200),
        viewPadding: EdgeInsets.only(bottom: 24),
        viewInsets: EdgeInsets.only(bottom: 120),
      ),

      child: NavigationBarTheme(
        data: const NavigationBarThemeData(
          height: 76,
          elevation: 8,
          backgroundColor: Color(0xff123456),
          indicatorColor: Color(0xff527abc),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        ),

        child: NavigationBar(
          height: explicit ? 90 : null,
          elevation: explicit ? 4 : null,
          backgroundColor: explicit ? const Color(0xff946034) : null,
          maintainBottomViewPadding: maintainInset,

          destinations: const [
            NavigationDestination(
              icon: Icon.adaptive(
                material: Icons.home,
                sfSymbol: SFSymbols.house,
              ),
              label: 'Home',
            ),

            NavigationDestination(
              icon: Icon.adaptive(
                material: Icons.star,
                sfSymbol: SFSymbols.star,
              ),
              label: 'Other',
            ),
          ],
        ),
      ),
    );
  }
}

class _StandaloneScrollScaffold extends StatelessWidget {
  const _StandaloneScrollScaffold({
    required this.index,
    required this.keyboard,
    required this.footer,
    this.innerAppBar,
    this.scrollPadding = const EdgeInsets.only(bottom: 10),
    this.singleChild = false,
    this.safeArea = const EdgeInsets.only(bottom: 24),
    this.nestedSafeArea = false,
  });

  final int index;
  final double keyboard;
  final Widget footer;
  final AppBar? innerAppBar;
  final EdgeInsets? scrollPadding;
  final bool singleChild;
  final EdgeInsets safeArea;
  final bool nestedSafeArea;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(
        size: const Size(300, 200),
        viewPadding: safeArea,
        padding: keyboard == 0 ? safeArea : safeArea.copyWith(bottom: 0),
        viewInsets: EdgeInsets.only(bottom: keyboard),
      ),

      child: Scaffold(
        body: IndexedStack(
          index: index,
          alignment: Alignment.topLeft,
          children: [
            Scaffold(
              appBar: innerAppBar,

              body: Scrollbar(
                child: singleChild
                    ? SingleChildScrollView(
                        padding: scrollPadding,

                        child: nestedSafeArea
                            ? const SafeArea(
                                bottom: false,

                                child: SizedBox(
                                  height: 800,
                                  width: 300,

                                  child: Text('Safe-area marker'),
                                ),
                              )
                            : const SizedBox(height: 800, width: 300),
                      )
                    : ListView.builder(
                        itemCount: 20,
                        itemExtent: 40,
                        padding: scrollPadding,
                        itemBuilder: (context, index) {
                          if (nestedSafeArea && index == 0) {
                            return const SafeArea(
                              bottom: false,

                              child: Text('Safe-area marker'),
                            );
                          }
                          return const SizedBox.expand();
                        },
                      ),
              ),
            ),

            const DecoratedBox(
              decoration: BoxDecoration(color: Color(0xff143752)),

              child: SizedBox.expand(),
            ),
          ],
        ),

        bottomNavigationBar: footer,
      ),
    );
  }
}

void main() {
  test(
    'application bar theme is part of ThemeData value and copy semantics',
    () {
      const empty = ThemeData(brightness: Brightness.light);
      const barTheme = NavigationBarThemeData(
        backgroundColor: Color(0xff195445),
      );
      final styled = empty.copyWith(navigationBarTheme: barTheme);

      expect(empty.navigationBarTheme, const NavigationBarThemeData());
      expect(styled, isNot(empty));
      expect(styled.navigationBarTheme, barTheme);
      expect(styled.copyWith().hashCode, styled.hashCode);
      expect(
        styled.copyWith(navigationBarTheme: const NavigationBarThemeData()),
        empty,
      );
    },
  );

  for (final platform in [1, 2]) {
    test('paired shell retains its outer AppBar on platform $platform', () {
      final scheduler = DeterministicScheduler();
      final measurement = _BarMeasurement();
      NativeControlRoot configuration(AppBar? appBar) {
        return NativeControlRoot(
          measurementService: measurement,

          child: MediaQuery(
            data: const MediaQueryData(size: Size(360, 640)),

            child: _ApplicationThemedBar(paired: true, appBar: appBar),
          ),
        );
      }

      final root =
          configuration(
              AppBar(toolbarHeight: platform == 2 ? 48 : null),
            ).createElement()
            ..assignScheduler(scheduler)
            ..updateMeasurementContext(
              ConfiguredButtonMeasurementContext(
                platform: platform,
                mappingVersion: platform == 1 ? 4 : 3,
                metricContextSerial: 1,
                density: 1,
                locale: 'en',
                resourceIdentity: 'test',
                navigationBarOptionsVersion: 1,
                staticAppBarMeasurementVersion: 1,
              ),
            )
            ..mount(null, null);
      addTearDown(root.deactivate);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);

      NativeTreeSnapshot materialize() {
        scheduler.flush();
        root.layoutNode.layout(
          const BoxConstraints.tightFor(width: 360, height: 640),
        );
        owner.flushLayout();
        return root.materialise(root);
      }

      final before = materialize();
      final appBar = before.nodes.values.singleWhere(
        (node) => node.viewType.value == 'AppBar',
      );
      final shell = before.nodes.values.singleWhere(
        (node) => node.viewType.value == 'NavigationShell',
      );
      expect(appBar.hasNativeOwnedGeometry, platform == 1);
      expect(shell.frame.top, platform == 2 ? 48 : 0);

      root.dispatchEvent(
        NativeEventDescriptor(nodeId: shell.id, eventType: 'tabIntent'),
        Uint8List.fromList([1]),
      );
      final selected = materialize();
      expect(selected[appBar.id], appBar);
      final declaration =
          (selected[shell.id]!.properties['navigationShell']!
                  as NativeStringValue)
              .value;
      expect((jsonDecode(declaration) as List).first, 1);

      root.update(configuration(null));
      final cleared = materialize();
      expect(cleared[appBar.id], isNull);
      expect(cleared[shell.id]!.frame.top, 0);
    });
  }

  for (final (paired, capability) in [
    (false, 3),
    (true, 3),
    (false, 1),
    (true, 1),
  ]) {
    test(
      'application bar theme precedence and reset, paired: $paired, host: $capability',
      () {
        final scheduler = DeterministicScheduler();
        final measurement = _BarMeasurement();
        final bar = _ApplicationThemedBar(paired: paired);
        const first = Color(0xff215544);
        const second = Color(0xff334477);
        const local = Color(0xff633105);

        NativeControlRoot configuration(
          Color? color, {
          NavigationBarThemeData? scope,
        }) {
          return NativeControlRoot(
            measurementService: measurement,

            child: Theme(
              data: ThemeData(
                brightness: Brightness.light,
                navigationBarTheme: NavigationBarThemeData(
                  backgroundColor: color,
                  elevation: 8,
                  android: color == null
                      ? null
                      : const AndroidNavigationBarAppearance(labelMaxLines: 2),
                ),
              ),

              child: scope == null
                  ? bar
                  : NavigationBarTheme(data: scope, child: bar),
            ),
          );
        }

        final root = configuration(first).createElement()
          ..assignScheduler(scheduler)
          ..updateMeasurementContext(
            ConfiguredButtonMeasurementContext(
              platform: 2,
              mappingVersion: 9,
              metricContextSerial: 1,
              density: 1,
              locale: 'en',
              resourceIdentity: 'test',
              navigationBarOptionsVersion: capability,
            ),
          )
          ..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);

        ({NativeNodeId id, Map<String, Object?> options}) materialize() {
          scheduler.flush();
          root.layoutNode.layout(
            const BoxConstraints.tightFor(width: 360, height: 640),
          );
          owner.flushLayout();
          final kind = paired ? 'NavigationShell' : 'NavigationBar';
          final key = paired ? 'navigationShell' : 'navigationBar';
          final node = root
              .materialise(root)
              .nodes
              .values
              .singleWhere((node) => node.viewType.value == kind);
          final payload =
              jsonDecode((node.properties[key]! as NativeStringValue).value)
                  as List;
          return (
            id: node.id,
            options: (payload.last as Map).cast<String, Object?>(),
          );
        }

        try {
          final initial = materialize();
          expect(initial.options['backgroundColor'], first.value);
          expect(initial.options['elevation'], 3);
          expect(
            initial.options['androidAppearance'],
            capability == 3 ? {'labelMaxLines': 2} : isNull,
          );

          root.update(configuration(second));
          final updated = materialize();
          expect(updated.id, initial.id);
          expect(updated.options['backgroundColor'], second.value);

          root.update(
            configuration(
              second,
              scope: const NavigationBarThemeData(backgroundColor: local),
            ),
          );
          expect(materialize().options['backgroundColor'], local.value);
          expect(materialize().options['androidAppearance'], isNull);

          root.update(
            configuration(second, scope: const NavigationBarThemeData()),
          );
          expect(materialize().options['backgroundColor'], isNull);
          expect(materialize().options['elevation'], 3);

          root.update(configuration(second));
          expect(materialize().options['backgroundColor'], second.value);

          root.update(configuration(null));
          expect(materialize().options['backgroundColor'], isNull);
          expect(materialize().options['androidAppearance'], isNull);
        } finally {
          root.deactivate();
          root.unmount();
        }
      },
    );
  }

  for (final paired in [false, true]) {
    for (final (platform, tier) in [(1, 13), (2, 6), (2, 5)]) {
      test(
        'shared navigation paint, paired: $paired, platform: $platform, tier: $tier',
        () {
          const paint = NavigationBarThemeData(
            badgeAppearance: NavigationBarBadgeAppearance(
              backgroundColor: Color(0xff0102ff),
              foregroundColor: Color(0xfff0ff05),
            ),
            android: AndroidNavigationBarAppearance(
              labelFontScalingEnabled: false,
            ),
            ios: IOSNavigationBarThemeData(
              standardAppearance: IOSNavigationBarAppearance(
                backgroundColor: Color(0xff052030),
              ),
              scrollEdgeAppearance: IOSNavigationBarAppearance(
                separatorColor: Color(0xff002505),
              ),
            ),
          );
          expect(paint.copyWith(), paint);
          expect(paint.copyWith().hashCode, paint.hashCode);
          expect(paint, isNot(const NavigationBarThemeData()));

          final scheduler = DeterministicScheduler();
          final layout = LayoutOwner();
          final measurement = _BarMeasurement();
          NativeControlRoot configuration({
            NavigationBarThemeData? local,
            IOSNavigationBarOptions? override,
          }) {
            final bar = _ApplicationThemedBar(paired: paired, ios: override);
            return NativeControlRoot(
              measurementService: measurement,

              child: Theme(
                data: const ThemeData(
                  brightness: Brightness.light,
                  navigationBarTheme: paint,
                ),

                child: local == null
                    ? bar
                    : NavigationBarTheme(data: local, child: bar),
              ),
            );
          }

          final root = configuration().createElement()
            ..assignScheduler(scheduler)
            ..updateMeasurementContext(
              ConfiguredButtonMeasurementContext(
                platform: platform,
                mappingVersion: 9,
                metricContextSerial: 1,
                density: 1,
                locale: 'en',
                resourceIdentity: 'test',
                navigationBarOptionsVersion: tier,
                iosNavigationBarBadgeAppearanceVersion: 1,
                iosNavigationBarAppearanceVersion: 1,
                osMajorVersion: 18,
                osMinorVersion: 0,
                osPatchVersion: 0,
              ),
            )
            ..mount(null, null);
          root.layoutNode.attach(layout);

          Map<String, dynamic>? options() {
            scheduler.flush();
            root.layoutNode.layout(
              const BoxConstraints.tightFor(width: 360, height: 640),
            );
            layout.flushLayout();
            final kind = paired ? 'NavigationShell' : 'NavigationBar';
            final property = paired ? 'navigationShell' : 'navigationBar';
            final nativeBar = root
                .materialise(root)
                .nodes
                .values
                .singleWhere((node) => node.viewType.value == kind);
            final descriptor =
                jsonDecode(
                      (nativeBar.properties[property]! as NativeStringValue)
                          .value,
                    )
                    as List;
            final last = descriptor.last;
            return last is Map<String, dynamic> ? last : null;
          }

          try {
            final themed = options();
            final badgeKey = platform == 1
                ? 'iosBadgeAppearance'
                : 'androidBadgeAppearance';
            expect(
              themed?[badgeKey],
              tier == 5
                  ? isNull
                  : {
                      'backgroundColor': 0xff0102ff,
                      'foregroundColor': 0xfff0ff05,
                    },
            );
            if (platform == 1) {
              expect(themed?['iosBarAppearance'], {
                'standard': {'backgroundColor': 0xff052030},
                if (paired) 'scrollEdge': {'separatorColor': 0xff002505},
              });
              root.update(
                configuration(
                  override: const IOSNavigationBarOptions(
                    badgeAppearance: IOSNavigationBarBadgeAppearance(),
                    standardAppearance: IOSNavigationBarAppearance(
                      separatorColor: Color(0xff123456),
                    ),
                  ),
                ),
              );
              expect(options()?[badgeKey], isNull);
              expect(options()?['iosBarAppearance'], {
                'standard': {'separatorColor': 0xff123456},
                if (paired) 'scrollEdge': {'separatorColor': 0xff002505},
              });
            } else {
              expect(themed?['version'], tier == 6 ? 6 : 5);
              expect(themed?['androidAppearance'], {
                'labelFontScalingEnabled': false,
              });
            }

            root.update(configuration(local: const NavigationBarThemeData()));
            expect(options()?[badgeKey], isNull);
            expect(options()?['iosBarAppearance'], isNull);

            root.update(configuration());
            expect(options(), themed);
          } finally {
            root.deactivate();
            root.unmount();
          }
        },
      );
    }
  }

  const ordinary = Icon.adaptive(
    material: Icons.home,
    sfSymbol: SFSymbols.house,
  );
  const selected = Icon.adaptive(
    material: Icons.check,
    sfSymbol: SFSymbols.checkmark,
  );

  for (final (platform, version, genericFooter, viewport, contentHeight) in [
    (1, 26, false, 200.0, 866.0),
    (1, 25, false, 120.0, 810.0),
    (1, 26, true, 144.0, 810.0),
    (2, 37, false, 120.0, 810.0),
  ]) {
    test('standalone scroll viewport on platform $platform OS $version '
        'with generic footer=$genericFooter', () {
      final service = _BarMeasurement();
      final scheduler = DeterministicScheduler();
      final owner = LayoutOwner();
      const constraints = BoxConstraints.tightFor(width: 300, height: 200);
      final nav = NavigationBar(
        destinations: const [
          NavigationDestination(icon: ordinary, label: 'Home'),

          NavigationDestination(icon: selected, label: 'Profile'),
        ],
      );
      NativeControlRoot configuration({int index = 0, double keyboard = 0}) {
        return NativeControlRoot(
          measurementService: service,

          child: _StandaloneScrollScaffold(
            index: index,
            keyboard: keyboard,
            footer: genericFooter ? const SizedBox(height: 56) : nav,
          ),
        );
      }

      final root = configuration().createElement()
        ..assignScheduler(scheduler)
        ..updateMeasurementContext(
          ConfiguredButtonMeasurementContext(
            platform: platform,
            osMajorVersion: version,
            osMinorVersion: 0,
            osPatchVersion: 0,
            mappingVersion: 9,
            metricContextSerial: 1,
            density: 1,
            locale: 'en',
            resourceIdentity: 'test',
          ),
        )
        ..mount(null, null);
      root.layoutNode.attach(owner);
      root.layoutNode.layout(constraints);

      final scroll = root
          .materialise(root)
          .nodes
          .values
          .singleWhere((node) => node.viewType.value == 'UIScrollView');
      expect(scroll.frame.height, viewport);
      expect(
        scroll.properties['contentHeight'],
        NativeValue.double(contentHeight),
      );

      if (viewport == 200) {
        for (final (index, keyboard, scrollHeight, restingHeight) in [
          (1, 0.0, 144.0, 810.0),
          (0, 100.0, 100.0, 810.0),
          (0, 0.0, 200.0, 866.0),
        ]) {
          root.update(configuration(index: index, keyboard: keyboard));
          scheduler.flush();
          owner.flushLayout();
          final updated = root.materialise(root)[scroll.id]!;
          expect(updated.frame.height, scrollHeight);
          expect(
            updated.properties['contentHeight'],
            NativeValue.double(restingHeight),
          );
        }
      }
      root.deactivate();
      root.unmount();
    });
  }

  test('a LayoutBuilder body can add and remove tab bar underlap', () {
    final scheduler = DeterministicScheduler();
    final owner = LayoutOwner();
    final offeredHeights = <double>[];
    final root =
        NativeControlRoot(
            measurementService: _BarMeasurement(),

            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(300, 200),
                padding: EdgeInsets.only(bottom: 24),
                viewPadding: EdgeInsets.only(bottom: 24),
              ),

              child: Scaffold(
                bottomNavigationBar: NavigationBar(
                  destinations: const [
                    NavigationDestination(icon: ordinary, label: 'Home'),

                    NavigationDestination(icon: selected, label: 'Profile'),
                  ],
                ),

                body: IndexedStack(
                  alignment: Alignment.topLeft,

                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) {
                        offeredHeights.add(constraints.maxHeight);
                        if (constraints.maxWidth < 250) {
                          return const SizedBox.expand();
                        }

                        return ListView.builder(
                          itemCount: 20,
                          itemExtent: 40,
                          padding: const EdgeInsets.only(bottom: 10),
                          itemBuilder: (_, _) => const SizedBox.expand(),
                        );
                      },
                    ),

                    const SizedBox.expand(),
                  ],
                ),
              ),
            ),
          ).createElement()
          ..assignScheduler(scheduler)
          ..updateMeasurementContext(
            const ConfiguredButtonMeasurementContext(
              platform: 1,
              osMajorVersion: 26,
              osMinorVersion: 0,
              osPatchVersion: 0,
              mappingVersion: 9,
              metricContextSerial: 1,
              density: 1,
              locale: 'en',
              resourceIdentity: 'test',
            ),
          )
          ..mount(null, null);
    root.layoutNode.attach(owner);

    try {
      for (final width in [300.0, 220.0, 300.0]) {
        root.layoutNode.layout(
          BoxConstraints.tightFor(width: width, height: 200),
        );
        final nodes = root.materialise(root).nodes.values;
        final scrolls = nodes.where(
          (node) => node.viewType.value == 'UIScrollView',
        );

        if (width >= 250) {
          expect(scrolls.single.frame.height, 200);
          expect(
            scrolls.single.properties['contentHeight'],
            const NativeValue.double(866),
          );
        } else {
          expect(scrolls, isEmpty);
          expect(offeredHeights.last, 144);
        }
      }
    } finally {
      root.deactivate();
      root.unmount();
    }
  });

  test(
    'standalone persistent Search uses its independent option and authored index',
    () {
      for (final (platform, os, detached, persistent, expectsEditor) in [
        (1, 26, 1, 1, true),
        (1, 27, 1, 0, false),
        (1, 27, 1, 2, false),
        (1, 27, 0, 1, false),
        (1, 18, 1, 1, false),
        (2, 37, 0, 0, false),
      ]) {
        final controller = AppBarSearchController();
        final layout = LayoutOwner();
        final requests = <int>[];
        final root =
            NativeControlRoot(
                measurementService: _BarMeasurement(),

                child: Scaffold(
                  body: const SizedBox.expand(),

                  bottomNavigationBar: NavigationBar(
                    selectedIndex: 1,
                    onDestinationSelected: requests.add,
                    ios: const IOSNavigationBarOptions(
                      automaticallyActivatesSearch: false,
                      minimizeBehavior: .onScrollDown,
                      badgeAppearance: IOSNavigationBarBadgeAppearance(
                        foregroundColor: Color(0xff437ba7),
                      ),
                    ),

                    destinations: [
                      const NavigationDestination(
                        icon: ordinary,
                        label: 'Home',
                      ),

                      NavigationDestination.search(
                        icon: selected,
                        label: 'Search',
                        search: AppBarSearch(
                          controller: controller,
                          results: const SizedBox(),
                        ),
                      ),
                    ],
                  ),
                ),
              ).createElement()
              ..assignScheduler(DeterministicScheduler())
              ..updateMeasurementContext(
                ConfiguredButtonMeasurementContext(
                  platform: platform,
                  osMajorVersion: os,
                  osMinorVersion: 0,
                  osPatchVersion: 0,
                  detachedSearchVersion: detached,
                  iosStandalonePersistentSearchVersion: persistent,
                  iosNavigationBarBadgeAppearanceVersion: 1,
                  navigationBarOptionsVersion: platform == 1 ? 12 : 5,
                  mappingVersion: 9,
                  metricContextSerial: 1,
                  density: 1,
                  locale: 'en',
                  resourceIdentity: 'test',
                ),
              )
              ..mount(null, null);

        root.layoutNode.attach(layout);
        root.layoutNode.layout(
          const BoxConstraints.tightFor(width: 300, height: 650),
        );

        final snapshot = root.materialise(root);
        final bar = snapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'NavigationBar',
        );
        final wire =
            jsonDecode(
                  (bar.properties['navigationBar']! as NativeStringValue).value,
                )
                as List;
        expect(wire.first, 1);
        expect(controller.isAttached, expectsEditor);
        expect(bar.children, hasLength(expectsEditor ? 1 : 0));
        if (platform == 1) {
          final options = wire.last as Map;
          expect(options['version'], expectsEditor ? 18 : 15);
          expect(
            options['iosAutomaticallyActivatesSearch'],
            expectsEditor ? false : null,
          );
          expect(
            options['iosMinimizeBehavior'],
            os >= 26 ? 'onScrollDown' : null,
          );
          expect(options['iosBadgeAppearance'], {
            'foregroundColor': 0xff437ba7,
          });
        } else {
          expect(wire, hasLength(4));
        }

        root.dispatchEvent(
          NativeEventDescriptor(nodeId: bar.id, eventType: 'tabIntent'),
          Uint8List.fromList([1]),
        );
        expect(requests, [1]);

        root.update(const NativeControlRoot(child: SizedBox()));
        controller.dispose();
        root.deactivate();
        root.unmount();
      }
    },
  );

  for (final platform in [1, 2]) {
    test('only explicit SafeArea insets static tab content on platform '
        '$platform', () {
      final scheduler = DeterministicScheduler();
      final owner = LayoutOwner();
      final measurement = _BarMeasurement()
        ..setHandler(
          (request) => MeasurementResult(size: Size(request.maxWidth, 14)),
        );
      final bar = NavigationBar(
        destinations: const [
          NavigationDestination(icon: ordinary, label: 'Direct'),

          NavigationDestination(icon: selected, label: 'Nested'),
        ],
      );
      final configurations = [
        for (final (index, footer, extend) in [
          (0, bar, false),
          (1, bar, false),
          (0, bar, false),
          (0, null, true),
        ])
          NativeControlRoot(
            measurementService: measurement,

            child: _StaticTabScaffold(
              index: index,
              bar: footer,
              extendWithoutBars: extend,
            ),
          ),
      ];
      final root = configurations.first.createElement()
        ..assignScheduler(scheduler)
        ..updateMeasurementContext(
          ConfiguredButtonMeasurementContext(
            platform: platform,
            osMajorVersion: platform == 1 ? 27 : 37,
            osMinorVersion: 0,
            osPatchVersion: 0,
            mappingVersion: 9,
            metricContextSerial: 1,
            density: 1,
            locale: 'en',
            resourceIdentity: 'test',
          ),
        )
        ..mount(null, null);
      root.layoutNode.attach(owner);
      const viewport = BoxConstraints.tightFor(width: 300, height: 200);

      NativeNodeId? directId;
      for (final (step, configuration) in configurations.indexed) {
        if (step == 0) {
          root.layoutNode.layout(viewport);
        } else {
          root.update(configuration);
          scheduler.flush();
          owner.flushLayout();
        }
        final nodes = root.materialise(root).nodes.values;
        final name = step == 1 ? 'Nested' : 'Direct';
        final top = nodes.singleWhere(
          (node) => node.properties['text'] == NativeValue.string('$name top'),
        );
        final bottom = nodes.singleWhere(
          (node) =>
              node.properties['text'] == NativeValue.string('$name bottom'),
        );
        final footer = nodes
            .where((node) => node.viewType.value == 'NavigationBar')
            .firstOrNull;
        final parents = {
          for (final node in nodes)
            for (final child in node.children) child: node,
        };
        Rect frameInRoot(NativeNode node) {
          var frame = node.frame;
          for (
            var parent = parents[node.id];
            parent != null;
            parent = parents[parent.id]
          ) {
            frame = frame.translate(parent.frame.left, parent.frame.top);
          }
          return frame;
        }

        expect(
          frameInRoot(top),
          step == 1
              ? const Rect.fromLTWH(9, 21, 278, 14)
              : const Rect.fromLTWH(2, 3, 294, 14),
        );
        expect(
          frameInRoot(bottom).bottom,
          (footer == null ? 200 : frameInRoot(footer).top) - 20,
        );
        if (step != 1) {
          directId ??= top.id;
          expect(top.id, directId);
        }
      }
      root.deactivate();
      root.unmount();
    });
  }

  const nestedAppBar = AppBar(title: Text('Chats'), titleSize: .large);
  const explicitPadding = EdgeInsets.only(bottom: 20);
  for (final (innerAppBar, padding, additionalPadding, singleChild) in [
    (null, const EdgeInsets.only(bottom: 10), 10.0, false),
    (nestedAppBar, null, 0.0, false),
    (nestedAppBar, explicitPadding, 20.0, false),
    (nestedAppBar, null, 0.0, true),
    (nestedAppBar, explicitPadding, 20.0, true),
  ]) {
    test('detached Search keeps compact ordinary scroll underlap with '
        'nested AppBar=${innerAppBar != null}, single child=$singleChild and '
        'bottom padding $padding', () {
      final controller = AppBarSearchController();
      final scheduler = DeterministicScheduler();
      final owner = LayoutOwner();
      final root =
          NativeControlRoot(
              measurementService: _BarMeasurement(),

              child: _StandaloneScrollScaffold(
                index: 0,
                keyboard: 0,
                innerAppBar: innerAppBar,
                scrollPadding: padding,
                singleChild: singleChild,
                footer: NavigationBar(
                  destinations: [
                    const NavigationDestination(icon: ordinary, label: 'Home'),

                    const NavigationDestination(
                      icon: selected,
                      label: 'Profile',
                    ),

                    NavigationDestination.search(
                      icon: ordinary,
                      label: 'Search',
                      search: AppBarSearch(
                        controller: controller,
                        results: const SizedBox(),
                      ),
                    ),
                  ],
                ),
              ),
            ).createElement()
            ..assignScheduler(scheduler)
            ..updateMeasurementContext(
              const ConfiguredButtonMeasurementContext(
                platform: 1,
                osMajorVersion: 26,
                osMinorVersion: 0,
                osPatchVersion: 0,
                detachedSearchVersion: 1,
                mappingVersion: 9,
                metricContextSerial: 1,
                density: 1,
                locale: 'en',
                resourceIdentity: 'test',
              ),
            )
            ..mount(null, null);
      root.layoutNode.attach(owner);
      root.layoutNode.layout(
        const BoxConstraints.tightFor(width: 300, height: 200),
      );

      final snapshot = root.materialise(root);
      final bar = snapshot.nodes.values.singleWhere(
        (node) => node.viewType.value == 'NavigationBar',
      );
      final scroll = snapshot.nodes.values.singleWhere(
        (node) => node.viewType.value == 'UIScrollView',
      );
      expect(controller.isAttached, isTrue);
      final chrome = NativeEventDescriptor(
        nodeId: bar.id,
        eventType: 'tabChrome',
      );
      final restingPadding = innerAppBar == null ? 56.0 : 32.0;
      for (final (top, height, footerPadding) in [
        (-1.0, 200.0, restingPadding),
        (70.0, 130.0, 0.0),
        (-1.0, 200.0, restingPadding),
      ]) {
        final bytes = ByteData(8)..setFloat64(0, top, Endian.little);
        root.dispatchEvent(chrome, bytes.buffer.asUint8List());
        scheduler.flush();
        owner.flushLayout();
        final updated = root.materialise(root);
        final current = updated[scroll.id]!;
        expect(updated[bar.id]!.frame.height, top < 0 ? 56.0 : 0.0);
        expect(current.frame.height, height);
        expect(
          current.properties['contentHeight'],
          NativeValue.double(800 + additionalPadding + footerPadding),
        );
        expect(controller.isAttached, isTrue);
      }

      root.update(const NativeControlRoot(child: SizedBox()));
      expect(controller.isAttached, isFalse);
      controller.dispose();
      root.deactivate();
      root.unmount();
    });
  }

  for (final (singleChild, nestedSafeArea) in [
    (false, true),
    (true, false),
    (true, true),
  ]) {
    test(
      'standalone primary scroll adds residual safe area to authored '
      'padding (single child=$singleChild, nested SafeArea=$nestedSafeArea)',
      () {
        final scheduler = DeterministicScheduler();
        final owner = LayoutOwner();
        final measurement = _BarMeasurement()
          ..setHandler(
            (request) => MeasurementResult(size: Size(request.maxWidth, 14)),
          );
        final footer = NavigationBar(
          destinations: const [
            NavigationDestination(icon: ordinary, label: 'Home'),

            NavigationDestination(icon: selected, label: 'Profile'),
          ],
        );
        final configurations = [
          for (final index in [1, 0, 1, 0])
            NativeControlRoot(
              measurementService: measurement,

              child: _StandaloneScrollScaffold(
                index: index,
                keyboard: 0,
                safeArea: const EdgeInsets.fromLTRB(7, 18, 9, 24),
                scrollPadding: const EdgeInsets.fromLTRB(2, 3, 4, 20),
                singleChild: singleChild,
                nestedSafeArea: nestedSafeArea,
                footer: footer,
              ),
            ),
        ];
        final root = configurations.first.createElement()
          ..assignScheduler(scheduler)
          ..updateMeasurementContext(
            const ConfiguredButtonMeasurementContext(
              platform: 1,
              osMajorVersion: 27,
              osMinorVersion: 0,
              osPatchVersion: 0,
              mappingVersion: 9,
              metricContextSerial: 1,
              density: 1,
              locale: 'en',
              resourceIdentity: 'test',
            ),
          )
          ..mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(
          const BoxConstraints.tightFor(width: 300, height: 200),
        );

        NativeNodeId? scrollId;
        for (final (index, configuration) in configurations.skip(1).indexed) {
          root.update(configuration);
          scheduler.flush();
          owner.flushLayout();
          if (index == 1) continue;

          final nodes = root.materialise(root).nodes.values;
          final scroll = nodes.singleWhere(
            (node) => node.viewType.value == 'UIScrollView',
          );
          scrollId ??= scroll.id;
          expect(scroll.id, scrollId);
          expect(scroll.frame.height, 200);
          expect(
            scroll.properties['contentHeight'],
            const NativeValue.double(897),
          );
          if (nestedSafeArea) {
            final marker = nodes.singleWhere(
              (node) =>
                  node.properties['text'] ==
                  const NativeValue.string('Safe-area marker'),
            );
            expect(marker.frame.left, 9);
            expect(marker.frame.top, 21);
            expect(marker.frame.width, 278);
          }
        }

        root.deactivate();
        root.unmount();
      },
    );
  }

  test(
    'standalone native Search projects the existing editor only on iOS 26',
    () {
      for (final (platform, version, capability) in [
        (1, 26, 1),
        (1, 26, 0),
        (1, 25, 1),
        (2, 37, 0),
      ]) {
        final controller = AppBarSearchController();
        final scheduler = DeterministicScheduler();
        final layout = LayoutOwner();
        const bodyColor = Color(0xff143752);
        final root =
            NativeControlRoot(
                measurementService: _BarMeasurement(),

                child: Scaffold(
                  body: const DecoratedBox(
                    decoration: BoxDecoration(color: bodyColor),

                    child: SizedBox.expand(),
                  ),

                  bottomNavigationBar: NavigationBar(
                    destinations: [
                      const NavigationDestination(
                        icon: ordinary,
                        label: 'Home',
                      ),

                      NavigationDestination.search(
                        icon: selected,
                        label: 'Find',
                        search: AppBarSearch(
                          controller: controller,
                          results: const SizedBox(),
                        ),
                      ),
                    ],
                  ),
                ),
              ).createElement()
              ..assignScheduler(scheduler)
              ..updateMeasurementContext(
                ConfiguredButtonMeasurementContext(
                  platform: platform,
                  osMajorVersion: version,
                  osMinorVersion: 0,
                  osPatchVersion: 0,
                  detachedSearchVersion: capability,
                  mappingVersion: 9,
                  metricContextSerial: 1,
                  density: 1,
                  locale: 'en',
                  resourceIdentity: 'test',
                ),
              )
              ..mount(null, null);
        root.layoutNode.attach(layout);
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 300, maxHeight: 200),
        );

        final snapshot = root.materialise(root);
        final bar = snapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'NavigationBar',
        );
        if (platform == 1 && version == 26 && capability == 1) {
          expect(snapshot[bar.children.single]?.viewType.value, 'AppBarSearch');
          expect(controller.isAttached, isTrue);
          final body = snapshot.nodes.values.singleWhere(
            (node) =>
                node.properties['backgroundColor'] ==
                NativeValue.color(bodyColor.value),
          );
          const top = 74.0;
          final chrome = NativeEventDescriptor(
            nodeId: bar.id,
            eventType: 'tabChrome',
          );
          for (final (value, y, footerHeight) in [
            (top, top, 0.0),
            (-1.0, 0.0, 56.0),
          ]) {
            final bytes = ByteData(8)..setFloat64(0, value, Endian.little);
            root.dispatchEvent(chrome, bytes.buffer.asUint8List());
            scheduler.flush();
            layout.flushLayout();
            final current = root.materialise(root);
            expect(current[body.id]!.frame.top, y);
            expect(current[bar.id]!.frame.height, footerHeight);
          }
        } else {
          expect(bar.children, isEmpty);
          expect(controller.isAttached, isFalse);
        }

        root.update(const NativeControlRoot(child: SizedBox()));
        expect(controller.isAttached, isFalse);
        controller.dispose();
      }
    },
  );

  test('strict precedence and retained Material sizing with the IME inset', () {
    final service = _BarMeasurement();
    final scheduler = DeterministicScheduler();
    final root =
        NativeControlRoot(
            measurementService: service,

            child: const _ScopedBar(explicit: true, maintainInset: true),
          ).createElement()
          ..assignScheduler(scheduler)
          ..updateMeasurementContext(
            const ConfiguredButtonMeasurementContext(
              platform: 2,
              mappingVersion: 9,
              metricContextSerial: 1,
              density: 1,
              locale: 'en',
              resourceIdentity: 'test',
              navigationBarOptionsVersion: 1,
            ),
          )
          ..mount(null, null);
    final owner = LayoutOwner();
    const constraints = BoxConstraints(maxWidth: 300, maxHeight: 200);
    root.layoutNode.attach(owner);
    root.layoutNode.layout(constraints);
    final node = root
        .materialise(root)
        .nodes
        .values
        .singleWhere((node) => node.viewType.value == 'NavigationBar');
    Object? options(NativeNode node) =>
        (jsonDecode(
                  (node.properties['navigationBar']! as NativeStringValue)
                      .value,
                )
                as List<Object?>)
            .last;

    expect(node.frame.height, 114);
    expect(
      node.properties['navigationBarBottomInset'],
      const NativeValue.double(24),
    );
    expect(options(node), {
      'version': 1,
      'labels': 'alwaysShow',
      'backgroundColor': 0xff946034,
      'indicatorColor': 0xff527abc,
      'elevation': 4,
    });

    root.update(
      NativeControlRoot(
        measurementService: service,

        child: const _ScopedBar(explicit: false, maintainInset: false),
      ),
    );
    scheduler.flush();
    owner.flushLayout();
    final next = root.materialise(root)[node.id]!;
    expect(next.frame.height, 76);
    expect(next.properties['navigationBarBottomInset'], isNull);
    expect(options(next), {
      'version': 1,
      'labels': 'alwaysShow',
      'backgroundColor': 0xff123456,
      'indicatorColor': 0xff527abc,
      'elevation': 8,
    });
    root.deactivate();
    root.unmount();
  });

  for (final (platform, capability) in [
    (2, 5),
    (2, 4),
    (2, 3),
    (2, 2),
    (2, 1),
    (1, 0),
    (2, 0),
  ]) {
    test('NavigationBar options on platform $platform, host $capability', () {
      final service = _BarMeasurement();
      final selected = <int>[];
      final bar = NavigationBar(
        labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
        onDestinationSelected: selected.add,
        destinations: const [
          NavigationDestination(icon: ordinary, label: 'Home', tooltip: ''),

          NavigationDestination(icon: ordinary, label: 'Other', enabled: false),
        ],
      );
      final root =
          NativeControlRoot(
            measurementService: service,

            child: Directionality(
              textDirection: TextDirection.rtl,

              child: NavigationBarTheme(
                data: const NavigationBarThemeData(
                  android: AndroidNavigationBarAppearance(
                    indicatorShape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.only(
                        topLeft: Radius.circular(2),
                        topRight: Radius.circular(6),
                      ),
                    ),
                    mirrorIndicatorShapeInRtl: true,
                    rippleColor: WidgetStateProperty.fromMap({
                      WidgetState.pressed: Color(0xff008844),
                    }),
                    activeLabelStyle: AndroidNavigationBarLabelStyle.large,
                    indicatorWidth: 52.2,
                    indicatorHeight: 39.4,
                    indicatorHorizontalMargin: 12.6,
                    itemPaddingTop: 13.25,
                    itemPaddingBottom: 11.75,
                    labelMaxLines: 2,
                    expandedIndicatorWidth:
                        AndroidNavigationBarExpandedIndicatorWidth.matchAvailable(),
                    expandedIndicatorHeight: 36.5,
                    expandedIndicatorHorizontalMargin: 8.25,
                    activeIndicatorEnabled: false,
                    labelFontScalingEnabled: false,
                    activeIndicatorLabelPadding: 0,
                    iconLabelHorizontalSpacing: 14.25,
                  ),
                ),

                child: bar,
              ),
            ),
          ).createElement()..updateMeasurementContext(
            ConfiguredButtonMeasurementContext(
              platform: platform,
              mappingVersion: 9,
              metricContextSerial: 1,
              density: 1,
              locale: 'en',
              resourceIdentity: 'test',
              navigationBarOptionsVersion: capability,
            ),
          );
      if (platform == 2 && capability == 0) {
        expect(() => root.mount(null, null), throwsUnsupportedError);
        return;
      }

      root.mount(null, null);
      final owner = LayoutOwner();
      const constraints = BoxConstraints(maxWidth: 300, maxHeight: 200);
      root.layoutNode.attach(owner);
      root.layoutNode.layout(constraints);
      final node = root
          .materialise(root)
          .nodes
          .values
          .singleWhere((node) => node.viewType.value == 'NavigationBar');
      final declaration =
          jsonDecode(
                (node.properties['navigationBar']! as NativeStringValue).value,
              )
              as List<Object?>;
      if (platform == 2) {
        expect(declaration.last, {
          'version': capability,
          'labels': 'alwaysHide',
          'tooltips': ['', null],
          if (capability >= 2)
            'androidAppearance': {
              'indicatorShape': [6.0, 2.0, 0.0, 0.0],
              'ripple': [
                0xff008844,
                null,
                null,
                null,
                0xff008844,
                null,
                null,
                null,
              ],
              'activeLabel': 'large',
              if (capability >= 3) ...{
                'indicatorWidth': 52.2,
                'indicatorHeight': 39.4,
                'indicatorHorizontalMargin': 12.6,
                'itemPaddingTop': 13.25,
                'itemPaddingBottom': 11.75,
                'labelMaxLines': 2,
              },
              if (capability >= 4) ...{
                'expandedIndicatorWidth': 'matchAvailable',
                'expandedIndicatorHeight': 36.5,
                'expandedIndicatorHorizontalMargin': 8.25,
              },
              if (capability >= 5) ...{
                'activeIndicatorEnabled': false,
                'labelFontScalingEnabled': false,
                'activeIndicatorLabelPadding': 0.0,
                'iconLabelHorizontalSpacing': 14.25,
              },
            },
        });
      } else {
        expect(declaration, hasLength(4));
      }
      final intent = NativeEventDescriptor(
        nodeId: node.id,
        eventType: 'tabIntent',
      );
      root.dispatchEvent(intent, Uint8List.fromList([1]));
      root.dispatchEvent(intent, Uint8List.fromList([0]));
      expect(selected, [0]);

      root.update(
        NativeControlRoot(
          measurementService: service,

          child: Directionality(
            textDirection: TextDirection.rtl,

            child: NavigationBarTheme(
              data: const NavigationBarThemeData(),

              child: NavigationBar(
                selectedIndex: 1,

                destinations: const [
                  NavigationDestination(icon: ordinary, label: 'Home'),

                  NavigationDestination(icon: ordinary, label: 'Other'),
                ],
              ),
            ),
          ),
        ),
      );
      root.layoutNode.layout(constraints);
      owner.flushLayout();
      final after = root.materialise(root)[node.id]!;
      final cleared =
          jsonDecode(
                (after.properties['navigationBar']! as NativeStringValue).value,
              )
              as List<Object?>;
      expect(cleared, hasLength(4));
      expect(cleared.first, 1);
      expect(selected, [0]);
      root.deactivate();
      root.unmount();
    });
  }

  test('iOS badge metadata leaves existing navigation tiers independent', () {
    Map<String, Object?> options({
      required int os,
      required int tier,
      required int badgeCapability,
      IOSNavigationBarBadgeAppearance? paint,
      IOSNavigationBarAppearance? standard,
      IOSNavigationBarAppearance? edge,
      int barCapability = 0,
      bool accessory = false,
      bool customize = false,
      bool sidebarOnly = false,
    }) {
      final root =
          NativeControlRoot(
              measurementService: _BarMeasurement(),

              child: Scaffold(
                body: const SizedBox.expand(),

                bottomNavigationBar: NavigationBar(
                  ios: IOSNavigationBarOptions(
                    badgeAppearance: paint,
                    standardAppearance: standard,
                    scrollEdgeAppearance: edge,
                    bottomAccessory: accessory
                        ? (_, _) => const Text('Accessory')
                        : null,
                    mode: customize ? .tabSidebar : null,
                    customization: customize
                        ? IOSNavigationBarCustomization(
                            id: 'test.badge.v1',
                            destinations: [
                              const IOSTabCustomization(
                                id: 'home',
                                placement: .fixed,
                              ),

                              IOSTabCustomization(
                                id: 'saved',
                                placement: sidebarOnly
                                    ? .sidebarOnly
                                    : .automatic,
                              ),
                            ],
                          )
                        : null,
                  ),
                  destinations: const [
                    NavigationDestination(
                      icon: ordinary,
                      label: 'Home',
                      badge: '8',
                    ),

                    NavigationDestination(
                      icon: ordinary,
                      label: 'Saved',
                      badge: '',
                    ),
                  ],
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..updateMeasurementContext(
              ConfiguredButtonMeasurementContext(
                platform: 1,
                mappingVersion: 9,
                metricContextSerial: 1,
                density: 1,
                locale: 'en',
                resourceIdentity: 'test',
                navigationBarOptionsVersion: tier,
                iosNavigationBarBadgeAppearanceVersion: badgeCapability,
                iosNavigationBarAppearanceVersion: barCapability,
                osMajorVersion: os,
                osMinorVersion: 0,
                osPatchVersion: 0,
              ),
            )
            ..mount(null, null);
      try {
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(
          const BoxConstraints(maxWidth: 400, maxHeight: 800),
        );
        final item = root
            .materialise(root)
            .nodes
            .values
            .singleWhere((node) => node.viewType.value == 'NavigationBar');
        final wire = item.properties['navigationBar']! as NativeStringValue;
        return ((jsonDecode(wire.value) as List).last as Map)
            .cast<String, Object?>();
      } finally {
        root.deactivate();
        root.unmount();
      }
    }

    const paint = IOSNavigationBarBadgeAppearance(
      foregroundColor: Color(0xff123456),
    );
    final baseline = options(os: 26, tier: 12, badgeCapability: 0);
    expect(
      options(os: 26, tier: 12, badgeCapability: 0, paint: paint),
      baseline,
    );
    expect(
      options(
        os: 26,
        tier: 12,
        badgeCapability: 1,
        paint: const IOSNavigationBarBadgeAppearance(),
      ),
      baseline,
    );
    expect(options(os: 26, tier: 12, badgeCapability: 1, paint: paint), {
      'version': 15,
      'badges': ['8', ''],
      'iosBadgeAppearance': {'foregroundColor': 0xff123456},
    });
    final legacy = options(
      os: 18,
      tier: 13,
      badgeCapability: 0,
      accessory: true,
    );
    final legacyWithBadge = options(
      os: 18,
      tier: 13,
      badgeCapability: 1,
      paint: paint,
      accessory: true,
    );
    expect(legacy['version'], 13);
    expect(legacyWithBadge['version'], 15);
    expect(legacyWithBadge['iosBottomAccessoryRoot'], isA<int>());
    const standard = IOSNavigationBarAppearance(
      backgroundColor: Color(0xffabcdef),
    );
    const edge = IOSNavigationBarAppearance(separatorColor: Color(0xff234567));
    final styled = options(
      os: 18,
      tier: 13,
      badgeCapability: 1,
      paint: paint,
      barCapability: 1,
      standard: standard,
      edge: edge,
      accessory: true,
    );
    expect(styled['version'], 17);
    expect(styled['iosBottomAccessoryRoot'], isA<int>());
    expect(styled['iosBadgeAppearance'], legacyWithBadge['iosBadgeAppearance']);
    expect(styled['iosBarAppearance'], {
      'standard': {'backgroundColor': 0xffabcdef},
    });
    for (final (os, tier, capability) in [
      (18, 13, 0),
      (18, 13, 2),
      (18, 12, 1),
      (17, 13, 1),
      (26, 13, 1),
    ]) {
      final omitted = options(os: os, tier: tier, badgeCapability: 0);
      expect(
        options(
          os: os,
          tier: tier,
          badgeCapability: 0,
          barCapability: capability,
          standard: standard,
          edge: edge,
        ),
        omitted,
      );
    }
    expect(
      options(
        os: 18,
        tier: 13,
        badgeCapability: 0,
        barCapability: 1,
        standard: const IOSNavigationBarAppearance(),
        edge: edge,
      ),
      options(os: 18, tier: 13, badgeCapability: 0),
    );
    expect(
      options(
        os: 27,
        tier: 12,
        badgeCapability: 1,
        paint: paint,
        customize: true,
      ).containsKey('iosCustomization'),
      isFalse,
    );
    final ipad = options(
      os: 27,
      tier: 14,
      badgeCapability: 1,
      paint: paint,
      customize: true,
    );
    expect(ipad['version'], 15);
    expect(ipad['iosCustomization'], isA<Map<String, dynamic>>());
    for (final tier in [14, 16]) {
      final extended = options(
        os: 27,
        tier: tier,
        badgeCapability: 1,
        paint: paint,
        customize: true,
        sidebarOnly: true,
      );
      expect(extended['version'], tier == 16 ? 16 : 15);
      expect(extended['iosBadgeAppearance'], ipad['iosBadgeAppearance']);
      expect(extended['iosCustomization'], {
        'id': 'test.badge.v1',
        'destinations': [
          ['home', 'fixed', false, false],
          ['saved', tier == 16 ? 'sidebarOnly' : 'automatic', false, false],
        ],
      });
    }
  });

  for (final capability in [12, 14]) {
    test('iOS customization keeps authored slots on host $capability', () {
      final root =
          NativeControlRoot(
              measurementService: _BarMeasurement(),

              child: Scaffold(
                body: const SizedBox.expand(),

                bottomNavigationBar: NavigationBar(
                  selectedIndex: 1,
                  onDestinationSelected: (_) {},
                  ios: IOSNavigationBarOptions(
                    mode: IOSTabPresentation.tabSidebar,
                    customization: IOSNavigationBarCustomization(
                      id: 'test.navigation.v1',
                      destinations: const [
                        IOSTabCustomization(
                          id: 'home',
                          placement: IOSTabCustomizationPlacement.fixed,
                        ),
                        IOSTabCustomization(id: 'saved', allowsHiding: true),
                      ],
                    ),
                  ),

                  destinations: const [
                    NavigationDestination(icon: ordinary, label: 'Home'),

                    NavigationDestination(icon: ordinary, label: 'Saved'),
                  ],
                ),
              ),
            ).createElement()
            ..assignScheduler(DeterministicScheduler())
            ..updateMeasurementContext(
              ConfiguredButtonMeasurementContext(
                platform: 1,
                osMajorVersion: 27,
                osMinorVersion: 0,
                osPatchVersion: 0,
                mappingVersion: 9,
                metricContextSerial: 1,
                density: 1,
                locale: 'en',
                resourceIdentity: 'test',
                navigationBarOptionsVersion: capability,
              ),
            )
            ..mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(
        const BoxConstraints(maxWidth: 300, maxHeight: 300),
      );
      final bar = root
          .materialise(root)
          .nodes
          .values
          .singleWhere((node) => node.viewType.value == 'NavigationBar');
      final packet =
          jsonDecode(
                (bar.properties['navigationBar']! as NativeStringValue).value,
              )
              as List<Object?>;
      expect(packet.first, 1);
      expect(packet.last, {
        'version': capability == 14 ? 14 : 4,
        'iosMode': 'tabSidebar',
        if (capability == 14)
          'iosCustomization': {
            'id': 'test.navigation.v1',
            'destinations': [
              ['home', 'fixed', false, false],
              ['saved', 'automatic', true, false],
            ],
          },
      });
      root.deactivate();
      root.unmount();
    });
  }

  test('Android bar reserves and paints the effective bottom inset', () {
    final service = _BarMeasurement();
    final scheduler = DeterministicScheduler();
    final bar = NavigationBar(
      destinations: const [
        NavigationDestination(icon: ordinary, label: 'Home'),

        NavigationDestination(icon: ordinary, label: 'Other'),
      ],
    );
    final root =
        NativeControlRoot(
            measurementService: service,

            child: MediaQuery(
              data: const MediaQueryData(
                size: Size(300, 200),
                padding: EdgeInsets.only(bottom: 24),
              ),

              child: bar,
            ),
          ).createElement()
          ..assignScheduler(scheduler)
          ..updateMeasurementContext(
            const ConfiguredButtonMeasurementContext(
              platform: 2,
              mappingVersion: 9,
              metricContextSerial: 1,
              density: 1,
              locale: 'en',
              resourceIdentity: 'test',
            ),
          )
          ..mount(null, null);
    final owner = LayoutOwner();
    const constraints = BoxConstraints(maxWidth: 300, maxHeight: 200);
    root.layoutNode.attach(owner);
    root.layoutNode.layout(constraints);

    final snapshot = root.materialise(root);
    final node = snapshot.nodes.values.singleWhere(
      (node) => node.viewType.value == 'NavigationBar',
    );
    expect(node.frame.height, 80);
    expect(
      node.properties['navigationBarBottomInset'],
      const NativeValue.double(24),
    );

    root.update(
      NativeControlRoot(
        measurementService: service,

        child: MediaQuery(
          data: const MediaQueryData(size: Size(300, 200)),

          child: bar,
        ),
      ),
    );
    scheduler.flush();
    root.layoutNode.layout(constraints);
    owner.flushLayout();
    final after = root.materialise(root)[node.id]!;
    expect(after.frame.height, 56);
    expect(after.properties['navigationBarBottomInset'], isNull);

    root.deactivate();
    root.unmount();
  });

  for (final platform in [1, 2]) {
    test(
      'selected asset and removal retain native destination on platform $platform',
      () {
        final service = _BarMeasurement();
        final context = ConfiguredButtonMeasurementContext(
          platform: platform,
          mappingVersion: 9,
          metricContextSerial: 1,
          density: 1,
          locale: 'en',
          resourceIdentity: 'test',
          nativeThemeVersion: 1,
        );
        final first = NavigationBar(
          destinations: const [
            NavigationDestination(
              icon: ordinary,
              selectedIcon: selected,
              label: 'Home',
            ),

            NavigationDestination(icon: ordinary, label: 'Other'),
          ],
        );
        final root =
            NativeControlRoot(
                measurementService: service,
                child: first,
              ).createElement()
              ..updateMeasurementContext(context)
              ..mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(
          const BoxConstraints.tightFor(width: 300, height: 56),
        );
        final snapshot = root.materialise(root);
        final node = snapshot.nodes.values.singleWhere(
          (n) => n.viewType.value == 'NavigationBar',
        );
        final encoded =
            (node.properties['navigationBar'] as NativeStringValue).value;
        final values = jsonDecode(encoded) as List<Object?>;
        final items = values[3] as List<Object?>;
        final row = items.first as List<Object?>;
        expect(row, hasLength(6));
        expect(row[platform == 1 ? 4 : 5], isNotNull);
        expect(row[platform == 1 ? 5 : 4], isNull);
        expect(items[1] as List<Object?>, hasLength(4));

        root.update(
          NativeControlRoot(
            measurementService: service,
            child: NavigationBar(
              destinations: const [
                NavigationDestination(icon: ordinary, label: 'Home'),

                NavigationDestination(icon: ordinary, label: 'Other'),
              ],
            ),
          ),
        );
        root.layoutNode.layout(
          const BoxConstraints.tightFor(width: 300, height: 56),
        );
        owner.flushLayout();
        final updated = root.materialise(root);
        final retained = updated.nodes[node.id]!;
        final cleared =
            jsonDecode(
                  (retained.properties['navigationBar'] as NativeStringValue)
                      .value,
                )
                as List<Object?>;
        expect(
          (cleared[3] as List<Object?>).first as List<Object?>,
          hasLength(4),
        );
        root.deactivate();
        root.unmount();
      },
    );
  }
}
