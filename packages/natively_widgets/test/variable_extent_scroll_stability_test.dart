import 'dart:typed_data';

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  test(
    'no-op retained configuration keeps measurements without a scroll command',
    () {
      final controller = ScrollController();
      final strategy = ListViewportStrategy();
      final scroll = LazyScrollView(
        controller: controller,
        strategy: strategy,
        cacheExtent: 1000,
        childrenDelegate: SliverChildListDelegate(
          List.generate(
            9,
            (index) => SizedBox(key: ValueKey(index), height: 100),
          ),
        ),
      );
      final root = NativeControlRoot(
        child: Directionality(textDirection: TextDirection.ltr, child: scroll),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 600)));
      final owner = LayoutOwner()..rootNode = root.layoutNode;
      owner.flushLayout();
      root.takePendingMutations();
      root.acknowledgePendingMutations();

      final payload = ByteData(8)..setFloat64(0, 200, Endian.little);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        payload.buffer.asUint8List(),
      );
      owner.flushLayout();
      root.takePendingMutations();
      root.acknowledgePendingMutations();

      final element = controller.position as LazyScrollViewElement;
      final nativeId = element.nativeId;
      element.update(scroll);
      owner.flushLayout();

      expect(controller.position, same(element));
      expect(element.nativeId, nativeId);
      expect(controller.offset, 200);
      expect(controller.position.maxScrollExtent, 300);
      expect(
        root.takePendingMutations().whereType<ScrollToMutation>(),
        isEmpty,
      );
      root.deactivate();
      root.unmount();
      controller.dispose();
    },
  );

  test(
    'variable extents preserve native momentum after jump and back-scroll',
    () {
      final controller = ScrollController();
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 20000,
            // Row 0 is 56 high, so the estimate learned from it (ADR-0018,
            // 2026-11-17) stays 56 and every other row differs from it.
            itemBuilder: (context, index) => SizedBox(
              key: ValueKey('item_$index'),
              width: 300,
              height: index == 0 ? 56 : 50,
            ),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
      root.takePendingMutations();
      root.acknowledgePendingMutations();

      final layoutOwner = LayoutOwner()..rootNode = root.layoutNode;

      // A large programmatic jump may issue one explicit ScrollToMutation, but
      // measuring its variable-extent destination must not add another one.
      controller.jumpTo(56000.0);
      layoutOwner.flushLayout();
      final jumpMutations = root.takePendingMutations();
      final jumpCommands = jumpMutations.whereType<ScrollToMutation>().toList();
      expect(jumpCommands, isNotEmpty);
      expect(jumpCommands.last.offset, equals(56000.0));
      expect(controller.offset, equals(56000.0));
      root.acknowledgePendingMutations();

      // Confirm the jump and then model native/user scrolling back into content
      // whose leading cache still contains estimated extents.
      var payload = ByteData(8)..setFloat64(0, 56000.0, Endian.little);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        payload.buffer.asUint8List(),
      );
      root.takePendingMutations();
      root.acknowledgePendingMutations();

      const backScroll = 55100.0;
      payload = ByteData(8)..setFloat64(0, backScroll, Endian.little);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        payload.buffer.asUint8List(),
      );
      expect(layoutOwner.hasPendingLayout, isTrue);
      layoutOwner.flushLayout();

      // User scrolling never gets an absolute SCROLL_TO: it would replace
      // UIKit/Android momentum. Rows measured above the visible anchor are
      // compensated by one relative correction instead (ADR-0018).
      final backMutations = root.takePendingMutations();
      expect(backMutations.whereType<ScrollToMutation>(), isEmpty);
      final corrections = backMutations
          .whereType<CorrectScrollOffsetMutation>()
          .toList();
      expect(corrections, hasLength(1));
      final delta = corrections.single.delta;
      expect(controller.offset, equals(backScroll + delta));
      // Each measured 50 px row replaced a 56 px estimate above the anchor.
      expect(delta, lessThan(0));
      expect(delta % 6, 0);
    },
  );
}
