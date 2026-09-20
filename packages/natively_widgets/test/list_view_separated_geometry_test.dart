import 'dart:typed_data';

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  test(
    'ListView.separated keeps item and separator geometry stable after random access',
    () {
      final controller = ScrollController();
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Scrollbar(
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
              separatorBuilder: (context, index) =>
                  const SizedBox(height: 20.0),
            ),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300.0, 400.0)));

      // The first item/separator pair seeds the internal repeating estimate:
      // 10,000 * 64 + 9,999 * 20 = 839,980 total content pixels.
      expect(controller.position.maxScrollExtent, closeTo(839580.0, 0.001));

      root.takePendingMutations();
      root.acknowledgePendingMutations();

      final layoutOwner = LayoutOwner()..rootNode = root.layoutNode;

      void expectVisibleItemStride(double offset) {
        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final visibleItems = snapshot.nodes.values.where((node) {
          final text = node.properties['text'];
          return text is NativeStringValue &&
              text.value.startsWith('item-') &&
              node.frame.bottom > offset &&
              node.frame.top < offset + 400.0;
        }).toList()..sort((a, b) => a.frame.top.compareTo(b.frame.top));

        expect(visibleItems.length, greaterThanOrEqualTo(4));
        for (var i = 0; i < visibleItems.length - 1; i++) {
          final currentText =
              (visibleItems[i].properties['text'] as NativeStringValue).value;
          final nextText =
              (visibleItems[i + 1].properties['text'] as NativeStringValue)
                  .value;
          final currentIndex = int.parse(currentText.substring(5));
          final nextIndex = int.parse(nextText.substring(5));

          expect(nextIndex, currentIndex + 1);
          expect(
            visibleItems[i + 1].frame.top - visibleItems[i].frame.top,
            closeTo(84.0, 0.001),
          );
        }
      }

      void dispatchNativeScroll(double offset) {
        final payload = ByteData(8)..setFloat64(0, offset, Endian.little);
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'scroll',
          ),
          payload.buffer.asUint8List(),
        );
        if (layoutOwner.hasPendingLayout) {
          layoutOwner.flushLayout();
        }

        expect(controller.offset, equals(offset));
        final mutations = root.takePendingMutations();
        expect(mutations.whereType<ScrollToMutation>(), isEmpty);
        root.acknowledgePendingMutations();
        expectVisibleItemStride(offset);
      }

      controller.jumpTo(320000.0);
      if (layoutOwner.hasPendingLayout) {
        layoutOwner.flushLayout();
      }
      final jumpMutations = root.takePendingMutations();
      expect(
        jumpMutations.whereType<ScrollToMutation>().last.offset,
        equals(320000.0),
      );
      root.acknowledgePendingMutations();
      expectVisibleItemStride(320000.0);

      // Slow back-scroll reproduces the expand/shrink spacing seen on-device.
      for (var step = 1; step <= 8; step++) {
        dispatchNativeScroll(320000.0 - step * 30.0);
      }

      // A native scrollbar/indicator drag can move the viewport much farther
      // between two platform events. It must use the exact same stable model.
      dispatchNativeScroll(500000.0);
      dispatchNativeScroll(499940.0);
    },
  );
}
