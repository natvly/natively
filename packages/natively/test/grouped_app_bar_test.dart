import 'package:natively/natively.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart'
    show NativeControlRoot, NativeControlRootElement;
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:test/test.dart';

void main() {
  test('standard grouped AppBar nominates and clears the retained table', () {
    const initiallyHidden = _Page(selectedIndex: 0);
    final fixture = _Fixture(initiallyHidden);
    addTearDown(fixture.dispose);

    final table = fixture.table;
    expect(table.properties['contentScrollView'], isNull);
    expect(table.properties['groupedListAutomaticInsets'], isNull);

    fixture.update(const _Page());
    final selected = fixture.table;
    expect(selected.id, table.id);
    expect(selected.frame.height, 400);
    expect(
      selected.properties['contentScrollView'],
      const NativeValue.bool(true),
    );
    expect(
      selected.properties['groupedListAutomaticInsets'],
      const NativeValue.bool(true),
    );
    expect(
      selected.properties['contentPaddingTop'],
      const NativeValue.double(5),
    );
    expect(
      selected.properties['contentPaddingBottom'],
      const NativeValue.double(20),
    );

    fixture.update(initiallyHidden);
    expect(fixture.table.id, table.id);
    expect(fixture.table.properties['contentScrollView'], isNull);
    expect(fixture.table.properties['groupedListAutomaticInsets'], isNull);
    fixture.update(const _Page());
    expect(fixture.table.id, table.id);
    expect(fixture.table.properties, selected.properties);
  });

  test(
    'inactive grouped body keeps its own top viewport until the window changes',
    () {
      final fixture = _Fixture(const _Page(sharedFooter: true));
      addTearDown(fixture.dispose);
      final table = fixture.table;
      const route = 'contentScrollView';
      const automatic = 'groupedListAutomaticInsets';
      const bottom = 'contentPaddingBottom';
      expect(table.frame.height, 400);
      expect(table.properties[route], const NativeValue.bool(true));
      expect(table.properties[bottom], const NativeValue.double(42));

      fixture.update(
        const _Page(sharedFooter: true, selectedIndex: 0, measuredTop: 155),
      );
      final inactive = fixture.table;
      expect(inactive.id, table.id);
      expect(inactive.frame.height, 400);
      expect(inactive.properties[route], isNull);
      expect(inactive.properties[automatic], const NativeValue.bool(true));
      expect(inactive.properties[bottom], const NativeValue.double(42));

      fixture.update(
        const _Page(
          sharedFooter: true,
          selectedIndex: 0,
          measuredTop: 155,
          size: Size(320, 400),
        ),
        size: const Size(320, 400),
      );
      final resized = fixture.table;
      expect(resized.id, table.id);
      expect(resized.frame.height, lessThan(400));
      expect(resized.properties[route], isNull);
      expect(resized.properties[bottom], const NativeValue.double(20));

      fixture.update(
        const _Page(sharedFooter: true, size: Size(320, 400)),
        size: const Size(320, 400),
      );
      final restored = fixture.table;
      expect(restored.id, table.id);
      expect(restored.frame.height, 400);
      expect(restored.properties[route], const NativeValue.bool(true));
      expect(restored.properties[bottom], const NativeValue.double(42));
    },
  );

  for (final indicatorSupported in [true, false]) {
    test(
      'grouped indicator uses only negotiated footer clearance: $indicatorSupported',
      () {
        final fixture = _Fixture(
          const _FooterPage(),
          indicatorSupported: indicatorSupported,
        );
        addTearDown(fixture.dispose);

        final table = fixture.table;
        const indicator = 'groupedListIndicatorBottomInset';
        const content = 'contentPaddingBottom';
        final expected = indicatorSupported
            ? const NativeValue.double(22)
            : null;
        expect(table.properties[indicator], expected);
        expect(table.properties[content], const NativeValue.double(42));

        fixture.update(const _FooterPage(authoredPadding: 40));
        expect(fixture.table.id, table.id);
        expect(fixture.table.properties[indicator], expected);
        expect(fixture.table.properties[content], const NativeValue.double(62));

        fixture.update(const _FooterPage(authoredPadding: 40, keyboard: true));
        expect(fixture.table.id, table.id);
        expect(fixture.table.properties[indicator], isNull);
        expect(fixture.table.properties[content], const NativeValue.double(40));

        fixture.update(const _FooterPage(authoredPadding: 40, footer: false));
        expect(fixture.table.id, table.id);
        expect(fixture.table.properties[indicator], isNull);

        fixture.update(const _FooterPage());
        expect(fixture.table.id, table.id);
        expect(fixture.table.properties[indicator], expected);
      },
    );
  }

  for (final (label, page, supported, os) in [
    ('older host', const _Page(), false, 27),
    ('older UIKit', const _Page(), true, 18),
    ('paired pane', const _Page(tabPage: true), true, 27),
    (
      'large-title bar',
      const _Page(titleSize: AppBarTitleSize.large),
      true,
      27,
    ),
    ('authored wrapper', const _Page(wrappedBody: true), true, 27),
  ]) {
    test('$label keeps ordinary grouped table policy', () {
      final fixture = _Fixture(page, capability: supported, os: os);
      addTearDown(fixture.dispose);
      final table = fixture.table;
      expect(table.properties['contentScrollView'], isNull);
      expect(table.properties['groupedListAutomaticInsets'], isNull);
      expect(table.frame.height, lessThan(400));
    });
  }
}

class _Page extends StatelessWidget {
  const _Page({
    this.selectedIndex = 1,
    this.tabPage = false,
    this.wrappedBody = false,
    this.sharedFooter = false,
    this.measuredTop = 101,
    this.size = const Size(300, 400),
    this.titleSize = AppBarTitleSize.standard,
  });

  final int selectedIndex;
  final bool tabPage;
  final bool wrappedBody;
  final bool sharedFooter;
  final double measuredTop;
  final Size size;
  final AppBarTitleSize titleSize;

  @override
  Widget build(BuildContext context) {
    final list = ListView(
      padding: const EdgeInsets.only(top: 5, bottom: 20),

      children: const [
        SizedBox(height: 40),

        Section(children: [ListTile(title: Text('Account details'))]),
      ],
    );
    final stack = IndexedStack(
      index: selectedIndex,
      alignment: Alignment.topLeft,

      children: [
        if (sharedFooter)
          Scaffold(
            appBar: const AppBar(
              titleSize: AppBarTitleSize.large,
              title: Text('Other'),
            ),

            body: ListView(
              itemExtent: 50,

              children: const [SizedBox(), SizedBox(), SizedBox()],
            ),
          )
        else
          const Scaffold(body: Text('Static')),

        Scaffold(
          appBar: AppBar(titleSize: titleSize, title: const Text('Account')),

          body: wrappedBody
              ? Padding(padding: const EdgeInsets.all(4), child: list)
              : list,
        ),
      ],
    );
    final edges = EdgeInsets.only(top: measuredTop, bottom: 34);
    return MediaQuery(
      data: MediaQueryData(size: size, padding: edges, viewPadding: edges),

      child: NavigationActivity(
        active: true,
        isTabPage: tabPage,

        child: sharedFooter
            ? Scaffold(
                body: stack,

                bottomNavigationBar: NavigationBar(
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
                      label: 'Profile',
                    ),
                  ],
                ),
              )
            : stack,
      ),
    );
  }
}

class _FooterPage extends StatelessWidget {
  const _FooterPage({
    this.authoredPadding = 20,
    this.footer = true,
    this.keyboard = false,
  });

  final double authoredPadding;
  final bool footer;
  final bool keyboard;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQueryData(
        size: const Size(300, 400),
        padding: EdgeInsets.only(top: 47, bottom: keyboard ? 0 : 34),
        viewPadding: const EdgeInsets.only(top: 47, bottom: 34),
        viewInsets: EdgeInsets.only(bottom: keyboard ? 150 : 0),
      ),

      child: Scaffold(
        body: ListView(
          padding: EdgeInsets.only(bottom: authoredPadding),

          children: const [
            SizedBox(height: 40),

            Section(children: [ListTile(title: Text('Profile'))]),
          ],
        ),

        bottomNavigationBar: footer
            ? NavigationBar(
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
                    label: 'Profile',
                  ),
                ],
              )
            : null,
      ),
    );
  }
}

class _Fixture {
  _Fixture(
    Widget child, {
    this.capability = true,
    this.indicatorSupported = false,
    int os = 27,
  }) {
    root = _config(child).createElement()
      ..assignScheduler(scheduler)
      ..updateMeasurementContext(
        ConfiguredButtonMeasurementContext(
          platform: 1,
          osMajorVersion: os,
          osMinorVersion: 0,
          osPatchVersion: 0,
          mappingVersion: 9,
          metricContextSerial: 1,
          density: 1,
          locale: 'en',
          resourceIdentity: 'Grouped AppBar fixture',
        ),
      )
      ..mount(null, null);
    layout.rootNode = root.layoutNode;
    layout.stageRootConstraints(
      const BoxConstraints.tightFor(width: 300, height: 400),
    );
    layout.flushLayout();
  }

  final bool capability;
  final bool indicatorSupported;
  final layout = LayoutOwner();
  final scheduler = DeterministicScheduler();
  late final NativeControlRootElement root;

  NativeNode get table => root
      .materialise(root)
      .nodes
      .values
      .singleWhere((node) => node.viewType.value == 'NativeGroupedList');

  NativeControlRoot _config(Widget child) {
    return NativeControlRoot(
      measurementService: _Measure(),
      listTileVersion: 10,
      supportsGroupedListAppBar: capability,
      supportsGroupedListScrollIndicator: indicatorSupported,

      child: child,
    );
  }

  void update(Widget child, {Size? size}) {
    root.update(_config(child));
    scheduler.flush();
    if (size != null) {
      layout.stageRootConstraints(
        BoxConstraints.tightFor(width: size.width, height: size.height),
      );
    }
    layout.flushLayout();
  }

  void dispose() {
    root.deactivate();
    root.unmount();
  }
}

class _Measure extends FakeIntrinsicMeasurementService {
  @override
  double measureNavigationBar({
    required double width,
    required double maxHeight,
    required String configuration,
  }) => 56;
  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(50, 20), baseline: 15);
}
