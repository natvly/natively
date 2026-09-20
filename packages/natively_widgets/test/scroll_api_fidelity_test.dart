import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Flutter 3.47.2 scroll API fidelity', () {
    test('ListView and GridView expose the ScrollView hierarchy', () {
      final list = ListView(children: const <Widget>[]);
      final grid = GridView(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
        ),
        children: const <Widget>[],
      );

      expect(list, isA<BoxScrollView>());
      expect(list, isA<ScrollView>());
      expect(grid, isA<BoxScrollView>());
      expect(grid, isA<ScrollView>());
      expect(list.dragStartBehavior, DragStartBehavior.start);
      expect(list.hitTestBehavior, HitTestBehavior.opaque);
      expect(list.cacheExtent, isNull);
      expect(list.semanticChildCount, 0);
      expect(list.scrollCacheExtent, isNull);
    });

    test('modern pixel ScrollCacheExtent is accepted', () {
      final list = ListView.builder(
        itemCount: 10,
        itemExtent: 40.0,
        scrollCacheExtent: const ScrollCacheExtent.pixels(320.0),
        itemBuilder: (_, index) => Text('Item $index'),
      );

      expect(
        list.scrollCacheExtent,
        equals(const ScrollCacheExtent.pixels(320.0)),
      );
    });

    test('unsupported common options fail loudly instead of being ignored', () {
      expect(
        () => ListView.builder(
          itemCount: 10,
          physics: const ScrollPhysics(),
          itemBuilder: (_, index) => Text('Item $index'),
        ),
        throwsA(isA<UnsupportedError>()),
      );
      expect(
        () => GridView.builder(
          itemCount: 10,
          shrinkWrap: true,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
          ),
          itemBuilder: (_, index) => Text('Tile $index'),
        ),
        throwsA(isA<UnsupportedError>()),
      );
      expect(
        () => ListView.builder(
          itemCount: 10,
          scrollCacheExtent: const ScrollCacheExtent.viewport(1.0),
          itemBuilder: (_, index) => Text('Item $index'),
        ),
        throwsA(isA<UnsupportedError>()),
      );
    });

    test('SingleChildScrollView exposes Flutter common scrolling fields', () {
      const view = SingleChildScrollView(
        primary: false,
        dragStartBehavior: DragStartBehavior.start,
        clipBehavior: Clip.hardEdge,
        hitTestBehavior: HitTestBehavior.opaque,
        child: SizedBox(width: 10, height: 20),
      );

      expect(view, isA<StatelessWidget>());
      expect(view.primary, isFalse);
      expect(view.physics, isNull);
      expect(view.dragStartBehavior, DragStartBehavior.start);
      expect(view.clipBehavior, Clip.hardEdge);
      expect(view.hitTestBehavior, HitTestBehavior.opaque);
      expect(view.restorationId, isNull);
      expect(view.keyboardDismissBehavior, isNull);
    });

    test('Scrollbar exposes Flutter Material constructor fields', () {
      final controller = ScrollController();
      final scrollbar = Scrollbar(
        controller: controller,
        thumbVisibility: false,
        trackVisibility: false,
        child: const SizedBox(width: 10, height: 20),
      );

      expect(scrollbar.controller, same(controller));
      expect(scrollbar.thumbVisibility, isFalse);
      expect(scrollbar.trackVisibility, isFalse);
      expect(scrollbar.thickness, isNull);
      expect(scrollbar.radius, isNull);
      expect(scrollbar.notificationPredicate, isNull);
      expect(scrollbar.interactive, isNull);
      expect(scrollbar, isA<StatelessWidget>());
      expect(scrollbar.scrollbarOrientation, isNull);
      expect(
        ScrollbarOrientation.values,
        equals(const <ScrollbarOrientation>[
          ScrollbarOrientation.left,
          ScrollbarOrientation.right,
          ScrollbarOrientation.top,
          ScrollbarOrientation.bottom,
        ]),
      );
      expect(const Radius.circular(8), equals(const Radius.circular(8)));
    });
  });
}
