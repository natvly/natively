import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  test(
    'ListView.separated preserves learned geometry and trailing position across rebuild',
    () {
      final controller = ScrollController();

      Widget buildList() => Directionality(
        textDirection: TextDirection.ltr,
        child: ListView.separated(
          controller: controller,
          itemCount: 10000,
          cacheExtent: 250.0,
          itemBuilder: (context, index) => SizedBox(
            key: ValueKey('item_$index'),
            width: 300.0,
            height: 64.0,
            child: Text('item-$index'),
          ),
          separatorBuilder: (context, index) => const SizedBox(height: 20.0),
        ),
      );

      final root = NativeControlRoot(child: buildList()).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300.0, 400.0)));

      final owner = LayoutOwner()..rootNode = root.layoutNode;
      final beforeMax = controller.position.maxScrollExtent;
      expect(beforeMax, closeTo(839580.0, 0.001));

      controller.jumpTo(beforeMax);
      owner.flushLayout();
      expect(controller.offset, closeTo(beforeMax, 0.001));

      // Recreate the ListView and its builder delegate exactly as a parent
      // rebuild/hot reload does. The compatible lazy viewport strategy must
      // retain its learned item/separator extent model.
      root.update(NativeControlRoot(child: buildList()));
      owner.flushLayout();

      expect(controller.position.maxScrollExtent, closeTo(beforeMax, 0.001));
      expect(controller.offset, closeTo(beforeMax, 0.001));
      expect(
        controller.offset,
        closeTo(controller.position.maxScrollExtent, 0.001),
      );
    },
  );
}
