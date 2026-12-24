// ScrollView.keepsEndVisible, Dart side (ADR-0049).
//
// The native hosts move an at-end position (their own tests cover that).
// Dart must publish the declaration, open at the end once, and keep trailing
// rows prepared while following, without issuing scroll commands. Expected
// geometry: fixed 40-point rows (itemExtent, so extents are exact rather than
// lazy estimates) in a 200-point viewport, so end = rows * 40 - 200.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Row extends StatelessWidget {
  const _Row(this.index, this.height, {super.key});

  final int index;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: height, child: Text('item-$index'));
  }
}

class _List extends StatelessWidget {
  const _List({
    required this.count,
    this.controller,
    this.keeps = true,
    this.first = 0,
    this.variable = false,
    this.lastHeight,
  });

  final int count;
  final ScrollController? controller;
  final bool keeps;
  final int first;
  final bool variable;
  final double? lastHeight;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,

      child: ListView.builder(
        controller: controller,
        primary: false,
        keepsEndVisible: keeps,
        padding: variable ? const EdgeInsets.only(top: 84) : EdgeInsets.zero,
        cacheExtent: lastHeight == null ? null : 1000,
        itemExtent: variable ? null : 40,
        itemCount: count,
        findChildIndexCallback: (key) {
          final index = (key as ValueKey<int>).value - first;
          return index >= 0 && index < count ? index : null;
        },
        itemBuilder: (context, index) {
          final item = first + index;
          final regularHeight = variable && item < 0 ? 92.0 : 40.0;
          final height = index == count - 1
              ? lastHeight ?? regularHeight
              : regularHeight;
          return _Row(item, height, key: ValueKey(item));
        },
      ),
    );
  }
}

class _Fixture {
  _Fixture(Widget child)
    : root = NativeControlRoot(child: child).createElement() {
    root.mount(null, null);
    owner.rootNode = root.layoutNode;
  }

  final NativeControlRootElement root;
  final LayoutOwner owner = LayoutOwner();
  NativeTreeSnapshot _previous = const NativeTreeSnapshot.empty();

  NativeTreeSnapshot layout({double height = 200}) {
    root.layoutNode.layout(BoxConstraints.tight(Size(300, height)));
    owner.flushLayout();
    _previous = root.materialiseIncremental(_previous);
    return _previous;
  }

  void update(Widget child) => root.update(NativeControlRoot(child: child));

  /// Takes and acknowledges pending mutations, as the engine does once the
  /// native host has applied a batch.
  List<NativeMutation> takeMutations() {
    final mutations = root.takePendingMutations();
    root.acknowledgePendingMutations();

    return mutations;
  }

  Iterable<ScrollToMutation> scrollCommands() =>
      takeMutations().whereType<ScrollToMutation>();

  LazyScrollViewElement get viewport {
    LazyScrollViewElement? found;
    void visit(Element element) {
      if (element is LazyScrollViewElement) found = element;
      element.visitChildren(visit);
    }

    visit(root);
    return found!;
  }
}

class _SeparatedHistory extends StatelessWidget {
  const _SeparatedHistory({this.controller});

  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,

      child: ListView.separated(
        controller: controller,
        itemCount: 50,
        keepsEndVisible: true,
        padding: const EdgeInsets.all(20),
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, index) => _Row(index, 40),
      ),
    );
  }
}

Iterable<String> _texts(NativeTreeSnapshot snapshot) => snapshot.nodes.values
    .map((node) => node.properties['text'])
    .whereType<NativeStringValue>()
    .map((value) => value.value);

void main() {
  test('publishes the declaration to the native scroll host', () {
    final fixture = _Fixture(const _List(count: 3));
    final snapshot = fixture.layout();

    final scroll = snapshot.nodes.values.singleWhere(
      (node) => node.viewType == const NativeViewType('UIScrollView'),
    );
    expect(scroll.properties['keepsEndVisible'], const NativeValue.bool(true));
  });

  test('opens at the end with one initial scroll command', () {
    final controller = ScrollController();
    final fixture = _Fixture(_List(count: 20, controller: controller));

    final snapshot = fixture.layout();

    expect(controller.offset, 600);
    expect(_texts(snapshot), contains('item-19'));
    expect(fixture.scrollCommands().map((command) => command.offset), [600]);
  });

  test('first publication opens at the measured end of a variable list', () {
    final controller = ScrollController();
    final fixture = _Fixture(
      _List(count: 12, controller: controller, variable: true, lastHeight: 156),
    );

    final snapshot = fixture.layout();
    final scroll = snapshot.nodes.values.singleWhere(
      (node) => node.viewType == const NativeViewType('UIScrollView'),
    );
    // Eleven 40-point rows, a 156-point final row and 84 points of top padding
    // in a 200-point viewport. All twelve rows fit in the initial cache.
    const measuredEnd = 11 * 40.0 + 156 + 84 - 200;
    expect(_texts(snapshot), contains('item-11'));
    expect(fixture.viewport.maxScrollExtent, measuredEnd);
    expect(
      scroll.properties['preparedScrollMax'],
      const NativeValue.double(measuredEnd),
    );
    final mutations = fixture.takeMutations();
    expect(mutations.whereType<ScrollToMutation>().map((m) => m.offset), [
      measuredEnd,
    ]);
    expect(mutations.whereType<CorrectScrollOffsetMutation>(), isEmpty);
    expect(controller.offset, measuredEnd);

    fixture.layout();
    expect(fixture.scrollCommands(), isEmpty);
  });

  test('opening uses the final viewport before the first native commit', () {
    final fixture = _Fixture(const _SeparatedHistory());
    fixture.layout(height: 800);
    final snapshot = fixture.layout(height: 720);

    final destinations = fixture.scrollCommands().map((m) => m.offset);
    expect(destinations, [fixture.viewport.maxScrollExtent]);
    expect(_texts(snapshot), contains('item-49'));

    fixture.layout(height: 720);
    expect(fixture.scrollCommands(), isEmpty);
  });

  test('an explicit jump supersedes the uncommitted opening destination', () {
    final controller = ScrollController();
    final fixture = _Fixture(_SeparatedHistory(controller: controller));
    fixture.layout(height: 800);

    controller.jumpTo(60);
    fixture.layout(height: 720);

    expect(fixture.scrollCommands().map((m) => m.offset), [60]);
    expect(controller.offset, 60);
  });

  test('appending at the end prepares the new row without a command', () {
    final controller = ScrollController();
    final fixture = _Fixture(_List(count: 20, controller: controller));
    fixture.layout();
    fixture.scrollCommands();

    fixture.update(_List(count: 21, controller: controller));
    final snapshot = fixture.layout();

    expect(controller.offset, 640);
    expect(fixture.viewport.maxScrollExtent, 640);
    expect(_texts(snapshot), contains('item-20'));
    expect(fixture.scrollCommands(), isEmpty);
  });

  test('a reader away from the end is not moved by appends', () {
    final controller = ScrollController();
    final fixture = _Fixture(_List(count: 20, controller: controller));
    fixture.layout();
    controller.jumpTo(100);
    fixture.layout();
    fixture.scrollCommands();

    fixture.update(_List(count: 21, controller: controller));
    fixture.layout();

    expect(controller.offset, 100);
    expect(fixture.scrollCommands(), isEmpty);
  });

  test('prepending preserves the reader at the start of a long history', () {
    final controller = ScrollController();
    final fixture = _Fixture(_List(count: 20, controller: controller));
    fixture.layout();
    controller.jumpTo(0);
    fixture.layout();
    fixture.scrollCommands();

    fixture.update(_List(count: 22, first: -2, controller: controller));
    fixture.layout();

    expect(controller.offset, 80);
    final mutations = fixture.takeMutations();
    expect(
      mutations.whereType<CorrectScrollOffsetMutation>().map((m) => m.delta),
      [80],
    );
    expect(mutations.whereType<ScrollToMutation>(), isEmpty);
  });

  test('a fitting history follows its new end when prepended', () {
    final controller = ScrollController();
    final fixture = _Fixture(_List(count: 3, controller: controller));
    fixture.layout();
    fixture.scrollCommands();

    fixture.update(_List(count: 6, first: -3, controller: controller));
    fixture.layout();

    expect(controller.offset, 40);
    expect(fixture.scrollCommands(), isEmpty);
  });

  test('measuring a prepend keeps the same keyed anchor below top padding', () {
    final controller = ScrollController();
    final fixture = _Fixture(
      _List(count: 20, controller: controller, variable: true),
    );
    fixture.layout();
    controller.jumpTo(0);
    fixture.layout();
    fixture.scrollCommands();

    fixture.update(
      _List(count: 24, first: -4, controller: controller, variable: true),
    );
    fixture.layout();

    expect(controller.offset, 4 * 92);
    final mutations = fixture.takeMutations();
    expect(
      mutations.whereType<CorrectScrollOffsetMutation>().map((m) => m.delta),
      [4 * 92],
    );
    expect(mutations.whereType<ScrollToMutation>(), isEmpty);
  });

  test('with end following off, prepending keeps a list at its start', () {
    final controller = ScrollController();
    final fixture = _Fixture(
      _List(count: 20, controller: controller, keeps: false),
    );
    fixture.layout();
    fixture.scrollCommands();

    fixture.update(
      _List(count: 22, first: -2, controller: controller, keeps: false),
    );
    fixture.layout();

    expect(controller.offset, 0);
    expect(fixture.scrollCommands(), isEmpty);
  });

  test('a nonzero initial offset keeps its meaning', () {
    final controller = ScrollController(initialScrollOffset: 80);
    final fixture = _Fixture(_List(count: 20, controller: controller));

    fixture.layout();

    expect(controller.offset, 80);
  });

  test('off by default: opens at the start', () {
    final controller = ScrollController();
    final fixture = _Fixture(
      _List(count: 20, controller: controller, keeps: false),
    );

    fixture.layout();

    expect(controller.offset, 0);
  });
}
