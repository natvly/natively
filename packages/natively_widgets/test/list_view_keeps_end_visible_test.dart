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
  const _Row(this.index);

  final int index;

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: 40, child: Text('item-$index'));
  }
}

class _List extends StatelessWidget {
  const _List({required this.count, this.controller, this.keeps = true});

  final int count;
  final ScrollController? controller;
  final bool keeps;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,

      child: ListView.builder(
        controller: controller,
        primary: false,
        keepsEndVisible: keeps,
        padding: EdgeInsets.zero,
        itemExtent: 40,
        itemCount: count,
        itemBuilder: (context, index) => _Row(index),
      ),
    );
  }
}

class _Fixture {
  _Fixture(Widget child) : root = NativeControlRoot(child: child).createElement() {
    root.mount(null, null);
    owner.rootNode = root.layoutNode;
  }

  final NativeControlRootElement root;
  final LayoutOwner owner = LayoutOwner();
  NativeTreeSnapshot _previous = const NativeTreeSnapshot.empty();

  NativeTreeSnapshot layout() {
    root.layoutNode.layout(BoxConstraints.tight(const Size(300, 200)));
    owner.flushLayout();
    _previous = root.materialiseIncremental(_previous);
    return _previous;
  }

  void update(Widget child) => root.update(NativeControlRoot(child: child));

  /// Takes and acknowledges pending mutations, as the engine does once the
  /// native host has applied a batch.
  List<ScrollToMutation> scrollCommands() {
    final mutations = root.takePendingMutations();
    root.acknowledgePendingMutations();

    return mutations.whereType<ScrollToMutation>().toList();
  }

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

  test('a nonzero initial offset keeps its meaning', () {
    final controller = ScrollController(initialScrollOffset: 80);
    final fixture = _Fixture(_List(count: 20, controller: controller));

    fixture.layout();

    expect(controller.offset, 80);
  });

  test('off by default: opens at the start', () {
    final controller = ScrollController();
    final fixture = _Fixture(_List(count: 20, controller: controller, keeps: false));

    fixture.layout();

    expect(controller.offset, 0);
  });
}
