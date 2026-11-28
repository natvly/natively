import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  test('initial, fractional and centered pages use the viewport extent', () {
    final controller = PageController(initialPage: 2);
    final changes = <int>[];
    final built = <int>{};
    final root = _mount(
      PageView.builder(
        controller: controller,
        itemCount: 100,
        onPageChanged: changes.add,

        itemBuilder: (_, index) {
          built.add(index);
          return Container(
            key: ValueKey(index),
            color: const Color(0xff123456),
          );
        },
      ),
    );
    expect(controller.page, isNull);
    _layout(root, const Size(400, 300));
    final snapshot = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    final scroll = snapshot.nodes.values.singleWhere(_isScroll);
    expect(
      scroll.properties['scrollPageSnapping'],
      const NativeValue.bool(true),
    );
    expect(scroll.properties['contentWidth'], const NativeValue.double(40000));
    expect(controller.page, 2);
    expect(built, {1, 2, 3});
    expect(changes, isEmpty);
    for (final index in built) {
      expect(
        snapshot.nodes.values.any(
          (node) => node.frame == Rect.fromLTWH(index * 400, 0, 400, 300),
        ),
        isTrue,
      );
    }
    expect(
      root.takePendingMutations().whereType<ScrollToMutation>().single.offset,
      800,
    );
    root.acknowledgePendingMutations(snapshot: snapshot);

    for (final offset in [920.0, 1060.0, 880.0, 800.0]) {
      _scrollEvent(root, scroll, offset);
    }
    expect(controller.page, 2);
    expect(changes, [3, 2]);

    _layout(root, const Size(600, 300));
    expect(controller.page, 2);
    expect(controller.offset, 1200);
    expect(root.takePendingMutations().whereType<ScrollToMutation>(), isEmpty);
    expect(changes, [3, 2]);
  });

  test(
    'a pre-layout page request prepares only the destination range',
    () async {
      final controller = PageController(initialPage: 1);
      final built = <int>{};
      final root = _mount(
        PageView.builder(
          controller: controller,
          itemCount: 200,

          itemBuilder: (_, index) {
            built.add(index);
            return const SizedBox();
          },
        ),
      );
      await controller.animateToPage(
        194,
        duration: const Duration(milliseconds: 200),
        curve: Curves.linear,
      );
      _layout(root, const Size(400, 300));
      expect(controller.page, 194);
      expect(built, {193, 194, 195});
      expect(
        root.takePendingMutations().whereType<ScrollToMutation>().single.offset,
        77600,
      );
    },
  );

  test('keyed builder changes preserve the mounted page at its new index', () {
    final controller = PageController(initialPage: 1);
    const first = [10, 20, 30, 40];
    final root = _mount(_KeyedPager(controller: controller, order: first));
    _layout(root, const Size(400, 300));
    final previous = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.takePendingMutations();
    root.acknowledgePendingMutations(snapshot: previous);

    NativeNode pageTwenty(NativeTreeSnapshot snapshot) =>
        snapshot.nodes.values.singleWhere(
          (node) => node.properties['text'] == const NativeValue.string('20'),
        );

    final original = pageTwenty(previous);
    root.update(
      NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,

          child: _KeyedPager(
            controller: controller,
            order: const [10, 30, 20, 40],
          ),
        ),
      ),
    );
    _layout(root, const Size(400, 300));
    final next = root.materialiseIncremental(previous);
    final retained = pageTwenty(next);
    expect(retained.id, original.id);
    expect(controller.page, 2);
    expect(
      root
          .takePendingMutations()
          .whereType<CorrectScrollOffsetMutation>()
          .single
          .delta,
      400,
    );
  });

  test('unkeyed pages never recycle a different page’s native scroll', () {
    final controller = PageController();
    final root = _mount(
      PageView.builder(
        controller: controller,
        itemCount: 10,

        itemBuilder: (_, index) {
          return SingleChildScrollView(
            child: Container(height: 900, color: const Color(0xff123456)),
          );
        },
      ),
    );
    _layout(root, const Size(400, 300));
    final first = root.materialiseIncremental(const NativeTreeSnapshot.empty());
    final firstScrolls = first.nodes.values
        .where(_isScroll)
        .map((node) => node.id)
        .toSet();
    expect(firstScrolls, hasLength(3));
    root.takePendingMutations();
    root.acknowledgePendingMutations(snapshot: first);

    controller.jumpToPage(8);
    _layout(root, const Size(400, 300));
    final next = root.materialiseIncremental(first);
    final nextScrolls = next.nodes.values
        .where(_isScroll)
        .map((node) => node.id)
        .toSet();
    expect(nextScrolls, hasLength(4));
    expect(nextScrolls.intersection(firstScrolls), hasLength(1));
  });

  test('capability rejection includes pagers whose snapping is disabled', () {
    final root = _mount(PageView(pageSnapping: false), capability: 0);
    _layout(root, const Size(400, 300));
    expect(
      () => root.materialiseIncremental(const NativeTreeSnapshot.empty()),
      throwsUnsupportedError,
    );
  });

  test('reversed vertical pages retain the native position and frames', () {
    final controller = PageController(initialPage: 1);
    final root = _mount(
      PageView(
        controller: controller,
        scrollDirection: Axis.vertical,
        reverse: true,
        pageSnapping: false,

        children: [
          Container(color: const Color(0xFFFF0000)),

          Container(color: const Color(0xFF00FF00)),

          Container(color: const Color(0xFF0000FF)),
        ],
      ),
    );
    _layout(root, const Size(400, 300));
    final snapshot = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    final scroll = snapshot.nodes.values.singleWhere(_isScroll);
    expect(scroll.properties['contentHeight'], const NativeValue.double(900));
    expect(
      scroll.properties['scrollPageSnapping'],
      const NativeValue.bool(false),
    );
    expect(scroll.properties['reverse'], const NativeValue.bool(true));
    expect(controller.offset, 300);

    controller.jumpToPage(7);
    expect(controller.page, 2);
    expect(controller.offset, 600);
  });
}

NativeControlRootElement _mount(Widget widget, {int capability = 1}) {
  final root = NativeControlRoot(
    child: Directionality(textDirection: TextDirection.ltr, child: widget),
  ).createElement();
  root.updateMeasurementContext(
    ConfiguredButtonMeasurementContext(
      platform: 1,
      mappingVersion: 1,
      metricContextSerial: 1,
      density: 1,
      locale: 'en',
      resourceIdentity: 'test',
      scrollPagingVersion: capability,
    ),
  );
  root.mount(null, null);
  addTearDown(() {
    root.deactivate();
    root.unmount();
  });
  return root;
}

bool _isScroll(NativeNode node) =>
    node.viewType == const NativeViewType('UIScrollView');

void _layout(NativeControlRootElement root, Size size) {
  final node = root.layoutNode;
  final owner = node.owner ?? (LayoutOwner()..rootNode = node);
  owner.stageRootConstraints(BoxConstraints.tight(size));
  owner.flushLayout();
}

void _scrollEvent(
  NativeControlRootElement root,
  NativeNode scroll,
  double offset,
) {
  root.dispatchEvent(
    NativeEventDescriptor(nodeId: scroll.id, eventType: 'scroll'),
    offset,
  );
}

class _KeyedPager extends StatelessWidget {
  const _KeyedPager({required this.controller, required this.order});

  final PageController controller;
  final List<int> order;

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: controller,
      itemCount: order.length,
      findChildIndexCallback: (key) {
        final index = order.indexOf((key as ValueKey<int>).value);
        return index == -1 ? null : index;
      },

      itemBuilder: (context, index) {
        final value = order[index];
        return Text(value.toString(), key: ValueKey(value));
      },
    );
  }
}
