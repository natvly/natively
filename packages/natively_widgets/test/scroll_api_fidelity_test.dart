import 'package:natively_foundation/natively_foundation.dart'
    show FrameworkErrorDetails, setFrameworkErrorObserver;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Natively scrolling public API', () {
    test('a failing scroll listener does not interrupt notification', () {
      final controller = ScrollController();
      final error = StateError('scroll listener rejected an update');
      final stack = StackTrace.current;
      final reports = <FrameworkErrorDetails>[];
      var laterNotifications = 0;
      setFrameworkErrorObserver(reports.add);
      addTearDown(() => setFrameworkErrorObserver(null));
      controller.addListener(() => Error.throwWithStackTrace(error, stack));
      controller.addListener(() => laterNotifications++);

      controller.notifyListeners();

      expect(laterNotifications, 1);
      expect(reports.single.exception, same(error));
      expect(reports.single.stack, same(stack));
      expect(reports.single.context, contains('ScrollController'));
    });

    test('ListView and GridView preserve the ScrollView hierarchy', () {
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
      expect(list.scrollDirection, Axis.vertical);
      expect(list.reverse, isFalse);
      expect(list.controller, isNull);
      expect(list.padding, isNull);
      expect(list.cacheExtent, isNull);
      expect(list.keyboardDismissBehavior, isNull);
    });

    test('primary is nullable and forwarded by every scroll constructor', () {
      const delegate = SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
      );
      const children = SliverChildListDelegate([]);
      final views = <ScrollView>[
        ListView(primary: false),
        ListView.builder(
          primary: false,
          itemCount: 0,
          itemBuilder: (_, _) => null,
        ),
        ListView.separated(
          primary: false,
          itemCount: 0,
          itemBuilder: (_, _) => null,
          separatorBuilder: (_, _) => const SizedBox(),
        ),
        ListView.custom(primary: false, childrenDelegate: children),
        GridView(primary: false, gridDelegate: delegate),
        GridView.builder(
          primary: false,
          gridDelegate: delegate,
          itemCount: 0,
          itemBuilder: (_, _) => null,
        ),
        GridView.custom(
          primary: false,
          gridDelegate: delegate,
          childrenDelegate: children,
        ),
        GridView.count(primary: false, crossAxisCount: 2),
        GridView.extent(primary: false, maxCrossAxisExtent: 100),
      ];

      expect(views.map((view) => view.primary), everyElement(isFalse));
      expect(ListView().primary, isNull);
      expect(GridView.count(crossAxisCount: 2).primary, isNull);
      expect(const SingleChildScrollView().primary, isNull);
      expect(const SingleChildScrollView(primary: true).primary, isTrue);
    });

    test('supported ListView scrolling options remain public', () {
      final controller = ScrollController();
      final list = ListView.builder(
        scrollDirection: Axis.horizontal,
        reverse: true,
        controller: controller,
        padding: const EdgeInsets.all(8),
        itemExtent: 40,
        cacheExtent: 320,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: 10,
        itemBuilder: (_, index) => Text('Item $index'),
      );

      expect(list.scrollDirection, Axis.horizontal);
      expect(list.reverse, isTrue);
      expect(list.controller, same(controller));
      expect(list.padding, const EdgeInsets.all(8));
      expect(list.itemExtent, 40);
      expect(list.cacheExtent, 320);
      expect(
        list.keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
    });

    test('SingleChildScrollView exposes only supported native options', () {
      final controller = ScrollController();
      final view = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        padding: const EdgeInsets.all(4),
        controller: controller,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: const SizedBox(width: 10, height: 20),
      );

      expect(view, isA<StatelessWidget>());
      expect(view.scrollDirection, Axis.horizontal);
      expect(view.reverse, isTrue);
      expect(view.padding, const EdgeInsets.all(4));
      expect(view.controller, same(controller));
      expect(
        view.keyboardDismissBehavior,
        ScrollViewKeyboardDismissBehavior.onDrag,
      );
    });

    test('Scrollbar exposes only supported native configuration', () {
      final controller = ScrollController();
      const child = SizedBox(width: 10, height: 20);
      final scrollbar = Scrollbar(controller: controller, child: child);

      expect(scrollbar.controller, same(controller));
      expect(scrollbar.child, same(child));
      expect(scrollbar, isA<StatelessWidget>());
    });
  });
}
