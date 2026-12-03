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
    this.titleSize = AppBarTitleSize.standard,
  });

  final int selectedIndex;
  final bool tabPage;
  final bool wrappedBody;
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
    const edges = EdgeInsets.only(top: 101, bottom: 34);
    return MediaQuery(
      data: const MediaQueryData(
        size: Size(300, 400),
        padding: edges,
        viewPadding: edges,
      ),

      child: NavigationActivity(
        active: true,
        isTabPage: tabPage,

        child: IndexedStack(
          index: selectedIndex,
          alignment: Alignment.topLeft,

          children: [
            const Scaffold(body: Text('Static')),

            Scaffold(
              appBar: AppBar(
                titleSize: titleSize,
                title: const Text('Account'),
              ),

              body: wrappedBody
                  ? Padding(padding: const EdgeInsets.all(4), child: list)
                  : list,
            ),
          ],
        ),
      ),
    );
  }
}

class _Fixture {
  _Fixture(Widget child, {this.capability = true, int os = 27}) {
    root = _config(child).createElement()
      ..assignScheduler(DeterministicScheduler())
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
  final layout = LayoutOwner();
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

      child: child,
    );
  }

  void update(Widget child) {
    root.update(_config(child));
    layout.flushLayout();
  }

  void dispose() {
    root.deactivate();
    root.unmount();
  }
}

class _Measure extends FakeIntrinsicMeasurementService {
  @override
  MeasurementResult measure(MeasurementRequest request) =>
      const MeasurementResult(size: Size(50, 20), baseline: 15);
}
