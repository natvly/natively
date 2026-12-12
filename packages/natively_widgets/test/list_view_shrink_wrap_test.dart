// Reversed-viewport anchoring and ScrollView.shrinkWrap.
//
// Every expected geometry below was recorded independently from the pinned
// Flutter 3.47.2 oracle (revision d3b14c8769), cases A-J in
// docs/tasks/scroll_view_shrink_wrap_2026-11-08/README.md. Child frames are in
// scroll-content space; the scroll host frame is in its parent's space.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

NativeNode _text(NativeTreeSnapshot snapshot, String text) {
  return snapshot.nodes.values.singleWhere(
    (node) => node.properties['text'] == NativeValue.string(text),
  );
}

NativeNode _scroll(NativeTreeSnapshot snapshot) {
  return snapshot.nodes.values.singleWhere(
    (node) => node.viewType == const NativeViewType('UIScrollView'),
  );
}

double _contentHeight(NativeTreeSnapshot snapshot) =>
    (_scroll(snapshot).properties['contentHeight'] as NativeDoubleValue).value;

class _Row extends StatelessWidget {
  const _Row(this.index);

  final int index;

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: 40, child: Text('item-$index'));
  }
}

class _Fixture {
  _Fixture(Widget child, {TextDirection direction = TextDirection.ltr})
    : root = NativeControlRoot(
        child: Directionality(textDirection: direction, child: child),
      ).createElement() {
    root.mount(null, null);
  }

  final NativeControlRootElement root;
  final LayoutOwner owner = LayoutOwner();
  NativeTreeSnapshot _previous = const NativeTreeSnapshot.empty();

  /// Lays out like the engine: root constraints, then any dirty boundaries.
  NativeTreeSnapshot layout(Size size) {
    owner.rootNode = root.layoutNode;
    root.layoutNode.layout(BoxConstraints.tight(size));
    owner.flushLayout();
    _previous = root.materialiseIncremental(_previous);
    return _previous;
  }
}

ListView _reverseList({
  ScrollController? controller,
  bool shrinkWrap = false,
  int count = 3,
  EdgeInsets padding = const EdgeInsets.only(top: 4, bottom: 8),
}) {
  return ListView.builder(
    controller: controller,
    primary: false,
    reverse: true,
    shrinkWrap: shrinkWrap,
    padding: padding,
    itemCount: count,
    itemBuilder: (context, index) => _Row(index),
  );
}

void main() {
  group('reversed viewport anchoring', () {
    test(
      'A: short reverse content sits against the trailing (bottom) edge',
      () {
        final controller = ScrollController();
        final fixture = _Fixture(_reverseList(controller: controller));

        final snapshot = fixture.layout(const Size(300, 200));

        expect(_scroll(snapshot).frame, const Rect.fromLTWH(0, 0, 300, 200));
        expect(_text(snapshot, 'item-0').frame.top, 152);
        expect(_text(snapshot, 'item-2').frame.top, 72);
        expect(controller.position.maxScrollExtent, 0);
        expect(_contentHeight(snapshot), 200);
      },
    );

    test(
      'A: the trailing edge follows a taller viewport, keeping identity',
      () {
        final fixture = _Fixture(_reverseList());

        final first = fixture.layout(const Size(300, 200));
        final second = fixture.layout(const Size(300, 320));

        expect(_text(second, 'item-0').frame.top, 272);
        expect(_text(second, 'item-0').id, _text(first, 'item-0').id);
      },
    );

    test('H: short horizontal RTL content anchors to the right edge', () {
      final fixture = _Fixture(
        ListView.builder(
          scrollDirection: Axis.horizontal,
          itemExtent: 50,
          itemCount: 2,
          itemBuilder: (context, index) =>
              SizedBox(width: 50, child: Text('item-$index')),
        ),
        direction: TextDirection.rtl,
      );

      final snapshot = fixture.layout(const Size(300, 60));

      expect(_text(snapshot, 'item-0').frame.left, 250);
      expect(_text(snapshot, 'item-1').frame.left, 200);
    });

    test('short forward content still starts at the leading edge', () {
      final fixture = _Fixture(
        ListView.builder(
          primary: false,
          itemCount: 2,
          itemBuilder: (context, index) => _Row(index),
        ),
      );

      final snapshot = fixture.layout(const Size(300, 200));

      expect(_text(snapshot, 'item-0').frame.top, 0);
      expect(_text(snapshot, 'item-1').frame.top, 40);
    });
  });

  group('ScrollView.shrinkWrap', () {
    test('B: reverse + shrinkWrap in Align(topCenter) reads top to bottom', () {
      final controller = ScrollController();
      final fixture = _Fixture(
        Align(
          alignment: Alignment.topCenter,
          child: _reverseList(controller: controller, shrinkWrap: true),
        ),
      );

      final snapshot = fixture.layout(const Size(300, 200));

      expect(_scroll(snapshot).frame, const Rect.fromLTWH(0, 0, 300, 132));
      expect(_text(snapshot, 'item-0').frame.top, 84);
      expect(_text(snapshot, 'item-2').frame.top, 4);
      expect(controller.position.maxScrollExtent, 0);
    });

    test('C: tight constraints keep reversed rows on the trailing edge', () {
      final controller = ScrollController();
      final fixture = _Fixture(
        _reverseList(
          controller: controller,
          shrinkWrap: true,
          padding: EdgeInsets.zero,
        ),
      );

      final snapshot = fixture.layout(const Size(300, 200));

      expect(_scroll(snapshot).frame, const Rect.fromLTWH(0, 0, 300, 200));
      expect(_text(snapshot, 'item-0').frame.top, 160);
      expect(_text(snapshot, 'item-2').frame.top, 80);
      expect(controller.position.maxScrollExtent, 0);
    });

    test('D: forward shrinkWrap is placed by Align(bottomCenter)', () {
      final fixture = _Fixture(
        Align(
          alignment: Alignment.bottomCenter,
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: 3,
            itemBuilder: (context, index) => _Row(index),
          ),
        ),
      );

      final snapshot = fixture.layout(const Size(300, 200));

      expect(_scroll(snapshot).frame, const Rect.fromLTWH(0, 80, 300, 120));
      expect(_text(snapshot, 'item-0').frame.top, 0);
    });

    test('E: longer content fills the maximum and scrolls normally', () {
      final controller = ScrollController();
      final fixture = _Fixture(
        Align(
          alignment: Alignment.topCenter,
          child: _reverseList(
            controller: controller,
            shrinkWrap: true,
            count: 10,
            padding: EdgeInsets.zero,
          ),
        ),
      );

      final snapshot = fixture.layout(const Size(300, 200));

      expect(_scroll(snapshot).frame, const Rect.fromLTWH(0, 0, 300, 200));
      expect(controller.position.maxScrollExtent, 200);
      expect(_text(snapshot, 'item-0').frame.top, 360);
    });

    test('F: an unbounded Column parent sizes the list to its content', () {
      final controller = ScrollController();
      final fixture = _Fixture(
        Column(
          children: [
            const SizedBox(height: 10),

            ListView.builder(
              controller: controller,
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              itemCount: 3,
              itemBuilder: (context, index) => _Row(index),
            ),

            const SizedBox(height: 10),
          ],
        ),
      );

      final snapshot = fixture.layout(const Size(300, 200));

      expect(_scroll(snapshot).frame.height, 120);
      expect(_scroll(snapshot).frame.top, 10);
      expect(controller.position.maxScrollExtent, 0);
    });

    test('I: resizing the space re-wraps and restores the content extent', () {
      final controller = ScrollController();
      final fixture = _Fixture(
        Align(
          alignment: Alignment.topCenter,
          child: _reverseList(
            controller: controller,
            shrinkWrap: true,
            count: 4,
            padding: EdgeInsets.zero,
          ),
        ),
      );

      final first = fixture.layout(const Size(300, 200));
      expect(_scroll(first).frame.height, 160);
      expect(_text(first, 'item-0').frame.top, 120);
      expect(controller.position.maxScrollExtent, 0);

      final shrunk = fixture.layout(const Size(300, 120));
      expect(_scroll(shrunk).frame.height, 120);
      expect(controller.position.maxScrollExtent, 40);
      expect(_scroll(shrunk).id, _scroll(first).id);

      final grown = fixture.layout(const Size(300, 300));
      expect(_scroll(grown).frame.height, 160);
      expect(_text(grown, 'item-0').frame.top, 120);
      expect(controller.position.maxScrollExtent, 0);
      expect(_text(grown, 'item-0').id, _text(first, 'item-0').id);
    });

    test('J: GridView.count shrink-wraps to its rows', () {
      final fixture = _Fixture(
        Align(
          alignment: Alignment.topCenter,
          child: GridView.count(
            crossAxisCount: 3,
            childAspectRatio: 2,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            children: [for (var i = 0; i < 4; i++) Text('item-$i')],
          ),
        ),
      );

      final snapshot = fixture.layout(const Size(300, 200));

      expect(_scroll(snapshot).frame.height, 100);
      expect(_text(snapshot, 'item-3').frame.top, 50);
    });

    test('toggling shrinkWrap keeps the native scroll host and rows', () {
      Widget build(bool wrap) => Align(
        alignment: Alignment.topCenter,
        child: _reverseList(shrinkWrap: wrap, padding: EdgeInsets.zero),
      );

      final fixture = _Fixture(build(false));
      final filled = fixture.layout(const Size(300, 200));
      expect(_scroll(filled).frame.height, 200);

      fixture.root.update(
        NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: build(true),
          ),
        ),
      );
      final wrapped = fixture.layout(const Size(300, 200));

      expect(_scroll(wrapped).frame.height, 120);
      expect(_scroll(wrapped).id, _scroll(filled).id);
      expect(_text(wrapped, 'item-0').id, _text(filled, 'item-0').id);
    });

    test('shrinkWrap is not an automatic route content scroll view', () {
      expect(
        () => _Fixture(
          ListView(primary: true, shrinkWrap: true, children: const []),
        ).layout(const Size(300, 200)),
        throwsArgumentError,
      );
    });
  });
}
