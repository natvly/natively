import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

NativeNode _nodeWithText(NativeTreeSnapshot snapshot, String text) {
  return snapshot.nodes.values.singleWhere(
    (node) => node.properties['text'] == NativeValue.string(text),
  );
}

void main() {
  group('ListView - Bounded Materialisation and Laziness', () {
    test('native end-range samples do not replay the base content offset', () {
      final controller = ScrollController();
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 8,
            itemExtent: 40,
            cacheExtent: 400,
            itemBuilder: (_, index) =>
                SizedBox(key: ValueKey(index), height: 40),
          ),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 200)));
      final owner = LayoutOwner()..rootNode = root.layoutNode;
      owner.flushLayout();
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final scroll = snapshot.nodes.values.singleWhere(
        (node) => node.viewType == const NativeViewType('UIScrollView'),
      );
      root.takePendingMutations();
      root.acknowledgePendingMutations(snapshot: snapshot);
      expect(controller.position.maxScrollExtent, 120);

      // UIKit owns this temporary legal range. The content remains 320 high;
      // neither virtualisation nor an ordinary offset sample changes geometry.
      for (final offset in [220.0, 0.0, 220.0]) {
        final payload = ByteData(8)..setFloat64(0, offset, Endian.little);
        root.dispatchEvent(
          NativeEventDescriptor(nodeId: scroll.id, eventType: 'scroll'),
          payload.buffer.asUint8List(),
        );
        owner.flushLayout();
        expect(controller.offset, offset);
        final mutations = root.takePendingMutations();
        expect(mutations.whereType<ScrollToMutation>(), isEmpty);
        expect(mutations.whereType<EnsureVisibleMutation>(), isEmpty);
        root.acknowledgePendingMutations();
      }
    });

    test('overflowing TextFields materialise inside the native viewport', () {
      final controller = ScrollController();
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 20,
            itemExtent: 70,
            cacheExtent: 140,
            itemBuilder: (context, index) => index < 3
                ? TextField(
                    key: ValueKey('field-$index'),
                    textInputAction: index == 2
                        ? TextInputAction.done
                        : TextInputAction.next,
                  )
                : SizedBox(key: ValueKey('spacer-$index'), height: 70),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 200)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final scrollNode = snapshot.nodes.values.singleWhere(
        (node) => node.viewType == const NativeViewType('UIScrollView'),
      );
      final editors = snapshot.nodes.values.where(
        (node) => node.viewType == const NativeViewType('UITextField'),
      );

      expect(scrollNode.frame, const Rect.fromLTWH(0, 0, 300, 200));
      expect(controller.position.maxScrollExtent, 1200);
      expect(editors, hasLength(3));
      expect(
        (scrollNode.properties['contentHeight'] as NativeDoubleValue).value,
        greaterThan(scrollNode.frame.height),
      );
    });

    test(
      'ListView.builder with 100,000 items builds only visible + cache range',
      () {
        final builtIndices = <int>{};
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              itemCount: 100000,
              itemExtent: 50.0,
              cacheExtent: 200.0,
              itemBuilder: (context, index) {
                builtIndices.add(index);
                return SizedBox(
                  key: ValueKey('item_$index'),
                  width: 300,
                  height: 50,
                  child: Text('Item $index'),
                );
              },
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

        // Viewport: 400, Cache: 200 -> coverage: [-200 .. 600]
        // With itemExtent: 50, retained indices are approximately 0 .. 11
        expect(builtIndices.length, lessThanOrEqualTo(20));
        expect(builtIndices.contains(0), isTrue);
        expect(builtIndices.contains(5), isTrue);
        expect(builtIndices.contains(100), isFalse);
        expect(builtIndices.contains(99999), isFalse);

        // Max scroll extent should reflect full 100,000 item content: 100000 * 50 - 400 = 4,999,600
        expect(controller.position.maxScrollExtent, equals(4999600.0));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        // Native views should be bounded to viewport + cache views plus root/scrollview containers
        expect(snapshot.nodes.length, lessThanOrEqualTo(25));
      },
    );

    test('ListView.builder lays out component-composed Container children', () {
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            itemCount: 1000,
            itemExtent: 60.0,
            itemBuilder: (context, index) {
              return Container(
                key: ValueKey('container_item_$index'),
                margin: const EdgeInsets.symmetric(
                  horizontal: 10.0,
                  vertical: 2.0,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF336699),
                  borderRadius: BorderRadius.circular(8.0),
                ),
                child: const SizedBox(width: 100.0, height: 56.0),
              );
            },
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(320, 400)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      expect(
        snapshot.nodes.values.where(
          (node) => node.properties.containsKey('backgroundColor'),
        ),
        isNotEmpty,
      );
    });

    test('itemCount = 0 creates 0 items without error', () {
      var builderCalls = 0;
      final controller = ScrollController();

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 0,
            itemExtent: 50.0,
            itemBuilder: (context, index) {
              builderCalls++;
              return const SizedBox(width: 100, height: 50);
            },
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

      expect(builderCalls, equals(0));
      expect(controller.position.maxScrollExtent, equals(0.0));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      expect(snapshot.nodes.length, lessThanOrEqualTo(3));
    });
  });

  group('ListView - In-Cache Scrolling Invariant', () {
    test(
      'small native scroll inside cache window causes 0 new builder calls',
      () {
        final builtIndices = <int>{};
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              itemCount: 10000,
              itemExtent: 50.0,
              cacheExtent: 250.0,
              itemBuilder: (context, index) {
                builtIndices.add(index);
                return SizedBox(
                  key: ValueKey('item_$index'),
                  width: 300,
                  height: 50,
                );
              },
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
        root.takePendingMutations();

        final initialCount = builtIndices.length;
        expect(initialCount, greaterThan(0));

        // Scroll slightly inside the safe window (safe margin = 250 * 0.4 = 100)
        // Moving by 30px should remain comfortably inside safe window
        final payload = ByteData(8)..setFloat64(0, 30.0, Endian.little);
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'scroll',
          ),
          payload.buffer.asUint8List(),
        );

        expect(controller.offset, equals(30.0));
        // Invariant: NO new builder calls while scrolling inside cache!
        expect(builtIndices.length, equals(initialCount));

        // No structural mutations generated
        final mutations = root.takePendingMutations();
        expect(mutations.where((m) => m is! ScrollToMutation).isEmpty, isTrue);
      },
    );
  });

  group('ListView - Boundary Shift and Retained Identity', () {
    test(
      'crossing cache boundary mounts entering children and disposes exiting children',
      () {
        final builtIndices = <int>{};
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              itemCount: 10000,
              itemExtent: 50.0,
              cacheExtent: 200.0,
              itemBuilder: (context, index) {
                builtIndices.add(index);
                return SizedBox(
                  key: ValueKey('item_$index'),
                  width: 300,
                  height: 50,
                );
              },
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
        root.takePendingMutations();

        var scheduledLayouts = 0;
        final layoutOwner = LayoutOwner(onNeedsLayout: () => scheduledLayouts++)
          ..rootNode = root.layoutNode;

        // Viewport: 0..400. Cache: 200 -> covers -200..600 (indices 0..12)
        expect(builtIndices.contains(0), isTrue);
        expect(builtIndices.contains(20), isFalse);

        // Now scroll to 500.0 (crosses safe window)
        final payload = ByteData(8)..setFloat64(0, 500.0, Endian.little);
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'scroll',
          ),
          payload.buffer.asUint8List(),
        );

        expect(controller.offset, equals(500.0));
        // Native scrolling dirties the lazy relayout boundary immediately.
        // The production RuntimeSession coalesces this into a deferred flush;
        // flush it explicitly in this unit test.
        expect(scheduledLayouts, equals(1));
        expect(layoutOwner.hasPendingLayout, isTrue);
        layoutOwner.flushLayout();

        // At offset 500: viewport/cache coverage is 300..1100 (roughly indices 6..21)
        expect(builtIndices.contains(20), isTrue);
        expect(builtIndices.contains(100), isFalse);
      },
    );
  });

  group('ListView - Large Jumps O(1)', () {
    test(
      'jumpTo(4500000) directly targets item 90,000 without walking intermediate items',
      () {
        final builtIndices = <int>{};
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              itemCount: 100000,
              itemExtent: 50.0,
              cacheExtent: 200.0,
              itemBuilder: (context, index) {
                builtIndices.add(index);
                return SizedBox(
                  key: ValueKey('item_$index'),
                  width: 300,
                  height: 50,
                );
              },
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
        root.takePendingMutations();

        final initialBuildCount = builtIndices.length;
        expect(initialBuildCount, lessThanOrEqualTo(20));

        // Jump directly to 4,500,000 (item index 90,000)
        controller.jumpTo(4500000.0);
        expect(controller.offset, equals(4500000.0));

        // Simulate native host confirming the scroll to 4,500,000
        final payload = ByteData(8)..setFloat64(0, 4500000.0, Endian.little);
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'scroll',
          ),
          payload.buffer.asUint8List(),
        );

        // Total built items should still be bounded (< 50)!
        // Crucially, items 100 .. 89900 were NEVER built!
        expect(builtIndices.length, lessThanOrEqualTo(50));
        expect(builtIndices.contains(90000), isTrue);
        expect(builtIndices.contains(500), isFalse);
        expect(builtIndices.contains(50000), isFalse);
      },
    );
  });

  group('ListView.separated', () {
    test('interleaves items and separators lazily', () {
      final builtItems = <int>[];
      final builtSeparators = <int>[];

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.separated(
            itemCount: 5,
            itemBuilder: (context, index) {
              builtItems.add(index);
              return SizedBox(
                key: ValueKey('item_$index'),
                width: 300,
                height: 40,
              );
            },
            separatorBuilder: (context, index) {
              builtSeparators.add(index);
              return SizedBox(
                key: ValueKey('sep_$index'),
                width: 300,
                height: 10,
              );
            },
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

      // 5 items, 4 separators
      expect(builtItems, equals([0, 1, 2, 3, 4]));
      expect(builtSeparators, equals([0, 1, 2, 3]));
    });
  });

  group('ListView - Variable Extents', () {
    test('measured child extents replace the initial estimate', () {
      final controller = ScrollController();

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.separated(
            controller: controller,
            itemCount: 5,
            itemBuilder: (context, index) =>
                SizedBox(key: ValueKey('item_$index'), width: 300, height: 40),
            separatorBuilder: (context, index) => SizedBox(
              key: ValueKey('separator_$index'),
              width: 300,
              height: 10,
            ),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 100)));

      // 5 * 40 + 4 * 10 = 240 content pixels; viewport = 100.
      expect(controller.position.maxScrollExtent, equals(140.0));
    });

    test(
      'a list opened at its start estimates unmeasured rows from the first row',
      () {
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              itemCount: 10000,
              itemBuilder: (context, index) =>
                  SizedBox(key: ValueKey(index), width: 300, height: 112),
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 600)));

        // Every row is 112 high, measured or not: 10000 * 112 - 600.
        expect(controller.position.maxScrollExtent, equals(1119400.0));
      },
    );

    test('a list opened away from its start keeps the fixed estimate', () {
      final controller = ScrollController(initialScrollOffset: 280000);

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 10000,
            itemBuilder: (context, index) =>
                SizedBox(key: ValueKey(index), width: 300, height: 112),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 600)));
      final opened = controller.position.maxScrollExtent;

      // Only the rows around 280000 are measured; the rest stay at 56.
      expect(opened, lessThan(10000 * 80.0));

      // Reaching row 0 later measures it, but no unmeasured row moves: the
      // extent grows only by the newly measured rows (56 more each).
      controller.jumpTo(0);
      (LayoutOwner()..rootNode = root.layoutNode).flushLayout();
      expect(controller.position.maxScrollExtent, greaterThan(opened));
      expect(controller.position.maxScrollExtent, lessThan(opened + 40 * 56.0));
    });

    test('a rebuilt list keeps its estimate once later rows are measured', () {
      // Each ListView build creates a new strategy that adopts the previous
      // extent model. Its estimate must stay fixed through that adoption, so a
      // leading row resized by a parent rebuild moves no unmeasured row.
      final controller = ScrollController();

      NativeControlRoot list(double firstRowHeight) => NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 10000,
            itemBuilder: (context, index) => SizedBox(
              key: ValueKey(index),
              width: 300,
              height: index == 0 ? firstRowHeight : 112,
            ),
          ),
        ),
      );

      final root = list(112).createElement();
      root.mount(null, null);
      final owner = LayoutOwner()..rootNode = root.layoutNode;
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 600)));
      expect(controller.position.maxScrollExtent, equals(1119400.0));

      root.update(list(200));
      owner.flushLayout();

      // Only row 0 changed: 200 + 9999 * 112 - 600.
      expect(controller.position.maxScrollExtent, equals(1119488.0));
    });
  });

  group('ListView.custom', () {
    test('uses custom SliverChildBuilderDelegate', () {
      final built = <int>[];

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.custom(
            itemExtent: 50.0,
            childrenDelegate: SliverChildBuilderDelegate((context, index) {
              built.add(index);
              return const SizedBox(width: 200, height: 50);
            }, childCount: 10),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 300)));

      expect(built.length, greaterThan(0));
      expect(built.length, lessThanOrEqualTo(10));
    });
  });

  group('ListView - Child Lifecycle', () {
    test('children leaving the retained range dispose their State', () {
      final disposed = <int>[];
      final controller = ScrollController();
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 100,
            itemExtent: 50.0,
            cacheExtent: 0.0,
            itemBuilder: (context, index) => _DisposeTrackingItem(
              key: ValueKey('state-$index'),
              index: index,
              onDispose: disposed.add,
            ),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 100)));
      final layoutOwner = LayoutOwner()..rootNode = root.layoutNode;
      expect(disposed, isEmpty);

      final payload = ByteData(8)..setFloat64(0, 500.0, Endian.little);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        payload.buffer.asUint8List(),
      );
      expect(layoutOwner.hasPendingLayout, isTrue);
      layoutOwner.flushLayout();

      expect(disposed, containsAll(<int>[0, 1]));
    });

    test('unkeyed rows holding State are disposed, never reused', () {
      final disposed = <int>[];
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            itemCount: 100,
            itemExtent: 50.0,
            cacheExtent: 0.0,
            itemBuilder: (context, index) => SizedBox(
              height: 50,
              child: _DisposeTrackingItem(
                index: index,
                onDispose: disposed.add,
              ),
            ),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 100)));
      final layoutOwner = LayoutOwner()..rootNode = root.layoutNode;

      final payload = ByteData(8)..setFloat64(0, 100.0, Endian.little);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        payload.buffer.asUint8List(),
      );
      layoutOwner.flushLayout();

      expect(disposed, containsAll(<int>[0, 1]));
    });

    test('a stateless row leaving the range is reused for an entering row', () {
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            itemCount: 100,
            itemExtent: 50.0,
            cacheExtent: 0.0,
            itemBuilder: (context, index) => Text('Item $index'),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 100)));
      final layoutOwner = LayoutOwner()..rootNode = root.layoutNode;
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.takePendingMutations();
      root.acknowledgePendingMutations(snapshot: before);
      final exitingIds = {
        _nodeWithText(before, 'Item 0').id,
        _nodeWithText(before, 'Item 1').id,
      };

      final payload = ByteData(8)..setFloat64(0, 100.0, Endian.little);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        payload.buffer.asUint8List(),
      );
      layoutOwner.flushLayout();
      final after = root.materialiseIncremental(before);

      // Items 2 and 3 enter in the native views items 0 and 1 left.
      final enteringIds = {
        _nodeWithText(after, 'Item 2').id,
        _nodeWithText(after, 'Item 3').id,
      };
      expect(enteringIds, equals(exitingIds));
      expect(
        after.nodes.values.where(
          (n) => n.properties['text'] == const NativeValue.string('Item 0'),
        ),
        isEmpty,
      );
    });

    test('reusing a row for an empty slot uses ordinary reconciliation', () {
      final root = NativeControlRoot(
        navigationSessionEpoch: 33,

        child: Directionality(
          textDirection: TextDirection.ltr,

          child: ListView.builder(
            itemCount: 20,
            itemExtent: 50,
            cacheExtent: 0,
            itemBuilder: (_, index) => SizedBox(
              height: 50,

              child: index == 0 ? null : Text('Item $index'),
            ),
          ),
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner()..rootNode = root.layoutNode;
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 100)));
      var snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.acknowledgePendingMutations(snapshot: snapshot);
      final scroll = snapshot.nodes.values.singleWhere(
        (node) => node.viewType == const NativeViewType('UIScrollView'),
      );

      NativeTreeSnapshot scrollTo(double offset) {
        root.dispatchEvent(
          NativeEventDescriptor(nodeId: scroll.id, eventType: 'scroll'),
          offset,
        );
        owner.flushLayout();
        return root.materialiseIncremental(snapshot);
      }

      snapshot = scrollTo(200);
      root.acknowledgePendingMutations(snapshot: snapshot);
      final leavingIds = snapshot[scroll.id]!.children.toSet();
      final returned = scrollTo(0);

      expect(root.resolvePublicationBoundaries(snapshot, returned), isNull);
      final first = returned[scroll.id]!.children.first;
      expect(first, _nodeWithText(returned, 'Item 1').id);
      expect(leavingIds, contains(first));
      expect(leavingIds.where((id) => !returned.contains(id)), isNotEmpty);
    });

    test(
      'full subtree replacement unmounts retained children exactly once',
      () {
        final built = <int>[];
        final disposed = <int>[];
        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              itemCount: 100,
              itemExtent: 50.0,
              cacheExtent: 0.0,
              itemBuilder: (context, index) {
                built.add(index);
                return SizedBox(
                  key: ValueKey('teardown-$index'),
                  height: 50,
                  child: _DisposeTrackingItem(
                    index: index,
                    onDispose: disposed.add,
                  ),
                );
              },
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 100)));
        expect(built, isNotEmpty);

        expect(
          () => root.update(const NativeControlRoot(child: SizedBox.shrink())),
          returnsNormally,
        );
        expect(disposed, unorderedEquals(built));
      },
    );
  });

  group('ListView - Reverse, RTL, and Geometry Updates', () {
    test('vertical reverse mirrors logical item geometry in content space', () {
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            reverse: true,
            itemCount: 3,
            itemExtent: 50.0,
            cacheExtent: 0.0,
            itemBuilder: (context, index) =>
                SizedBox(width: 100, height: 50, child: Text('item-$index')),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 100)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      expect(_nodeWithText(snapshot, 'item-0').frame.top, equals(100.0));
      expect(_nodeWithText(snapshot, 'item-1').frame.top, equals(50.0));
    });

    test('horizontal RTL mirrors logical item geometry in content space', () {
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: 3,
            itemExtent: 50.0,
            cacheExtent: 0.0,
            itemBuilder: (context, index) =>
                SizedBox(width: 50, height: 60, child: Text('item-$index')),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 60)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      expect(_nodeWithText(snapshot, 'item-0').frame.left, equals(100.0));
      expect(_nodeWithText(snapshot, 'item-1').frame.left, equals(50.0));
    });

    test(
      'viewport resize recomputes maxScrollExtent without rebuilding all items',
      () {
        final built = <int>[];
        final controller = ScrollController();
        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              itemCount: 100,
              itemExtent: 50.0,
              cacheExtent: 100.0,
              itemBuilder: (context, index) {
                built.add(index);
                return SizedBox(height: 50, child: Text('item-$index'));
              },
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 200)));
        final initialBuildCount = built.length;
        expect(controller.position.maxScrollExtent, equals(4800.0));

        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
        expect(controller.position.maxScrollExtent, equals(4600.0));
        expect(built.length, lessThan(100));
        expect(built.length, greaterThanOrEqualTo(initialBuildCount));
      },
    );
  });

  group('ListView - Keyed Reconciliation', () {
    test('extent clamping still reconciles shifted keyed children', () {
      final controller = ScrollController();
      final items = List.generate(10, (index) => 'row-$index');

      final root = NativeControlRoot(
        child: _KeyedClampingList(
          items: items,
          extent: 50,
          controller: controller,
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 150)));
      final owner = LayoutOwner()..rootNode = root.layoutNode;
      controller.jumpTo(350);
      owner.flushLayout();
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final lastId = _nodeWithText(before, 'row-9').id;

      root.update(
        NativeControlRoot(
          child: _KeyedClampingList(
            items: ['new', ...items],
            extent: 30,
            controller: controller,
          ),
        ),
      );
      owner.flushLayout();
      final after = root.materialiseIncremental(before);

      expect(controller.offset, 180);
      expect(_nodeWithText(after, 'row-9').id, lastId);
      final visibleTexts = after.nodes.values
          .map((node) => node.properties['text'])
          .whereType<NativeStringValue>()
          .map((value) => value.value)
          .toList();
      expect(visibleTexts.toSet().length, visibleTexts.length);
    });

    Widget buildList(List<String> items) {
      return Directionality(
        textDirection: TextDirection.ltr,
        child: ListView.builder(
          itemCount: items.length,
          itemExtent: 50.0,
          cacheExtent: 0.0,
          itemBuilder: (context, index) {
            final item = items[index];
            return SizedBox(key: ValueKey(item), height: 50, child: Text(item));
          },
        ),
      );
    }

    test(
      'a retained keyed child keeps native identity when its index changes',
      () {
        final root = NativeControlRoot(
          child: buildList(<String>['A', 'B', 'C']),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 150)));
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final aBefore = _nodeWithText(before, 'A');

        // After the initial direct layout, attach a real LayoutOwner so the
        // lazy viewport's tight-constraint relayout boundary is flushed the
        // same way it is by NativelyEngine. Calling root.layoutNode.layout()
        // again with unchanged constraints would legitimately skip the clean
        // root and leave the independently-dirty lazy boundary unresolved.
        final layoutOwner = LayoutOwner()..rootNode = root.layoutNode;

        root.update(
          NativeControlRoot(child: buildList(<String>['C', 'A', 'B'])),
        );
        layoutOwner.flushLayout();
        final after = root.materialiseIncremental(before);
        final aAfter = _nodeWithText(after, 'A');

        expect(aAfter.id, equals(aBefore.id));
        expect(aAfter.frame.top, equals(50.0));
      },
    );
  });

  group('ListView - Prepared Native Viewport', () {
    test('publishes only the fully materialised scroll runway', () {
      final controller = ScrollController();
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 10000,
            itemExtent: 50.0,
            cacheExtent: 200.0,
            itemBuilder: (context, index) =>
                SizedBox(height: 50, child: Text('gate-$index')),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
      final initial = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final initialScroll = initial.nodes.values.singleWhere(
        (node) => node.viewType.value == 'UIScrollView',
      );
      expect(
        initialScroll.properties['preparedScrollMin'],
        equals(const NativeValue.double(0.0)),
      );
      expect(
        initialScroll.properties['preparedScrollMax'],
        equals(const NativeValue.double(200.0)),
      );

      final owner = LayoutOwner()..rootNode = root.layoutNode;
      final payload = ByteData(8)..setFloat64(0, 500.0, Endian.little);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        payload.buffer.asUint8List(),
      );
      expect(owner.hasPendingLayout, isTrue);
      owner.flushLayout();

      final shifted = root.materialiseIncremental(initial);
      final shiftedScroll = shifted.nodes.values.singleWhere(
        (node) => node.viewType.value == 'UIScrollView',
      );
      expect(
        shiftedScroll.properties['preparedScrollMin'],
        equals(const NativeValue.double(300.0)),
      );
      final preparedMaxValue =
          shiftedScroll.properties['preparedScrollMax'] as NativeDoubleValue;
      // This scroll still overlaps the old retained range, so it is treated as
      // fast continuous motion rather than random-access scrollbar scrubbing.
      // The adaptive predictor may therefore extend the forward runway beyond
      // the base 200px cache, up to six viewports. The native gate must publish
      // exactly that materialised runway rather than assuming base cache only.
      expect(preparedMaxValue.value, greaterThanOrEqualTo(700.0));
      expect(preparedMaxValue.value, lessThanOrEqualTo(3100.0));

      // Every viewport offset advertised as prepared must actually be backed by
      // mounted native children. Verify the last item visible at the published
      // upper bound exists in the committed snapshot.
      final lastBackedIndex = ((preparedMaxValue.value + 400.0 - 0.0001) / 50.0)
          .floor();
      expect(
        shifted.nodes.values.any(
          (node) =>
              node.properties['text'] ==
              NativeValue.string('gate-$lastBackedIndex'),
        ),
        isTrue,
      );
    });

    test('continuous motion grows the runway a step per update', () {
      // A fling start must not prepare its whole predictive runway in one
      // frame: on iPhone that burst of rows was the work before most late
      // frames. Each update moving less than a viewport may grow the runway
      // by at most 15% of the viewport (60 px here).
      final controller = ScrollController();
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 10000,
            itemExtent: 50.0,
            cacheExtent: 200.0,
            itemBuilder: (context, index) =>
                SizedBox(height: 50, child: Text('step-$index')),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
      var snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      final owner = LayoutOwner()..rootNode = root.layoutNode;

      double preparedMaxAfterScroll(double offset) {
        final payload = ByteData(8)..setFloat64(0, offset, Endian.little);
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'scroll',
          ),
          payload.buffer.asUint8List(),
        );
        owner.flushLayout();
        snapshot = root.materialiseIncremental(snapshot);
        final scroll = snapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'UIScrollView',
        );
        return (scroll.properties['preparedScrollMax'] as NativeDoubleValue)
            .value;
      }

      // Updates of 40 px in quick succession: a fast fling. Updates inside
      // the prepared range lay nothing out, but the runway still grows one
      // step each. Without the step limit the third update prepares to 2,120
      // (more than four viewports ahead at once).
      var previous = 200.0;
      for (var update = 1; update <= 5; update++) {
        final preparedMax = preparedMaxAfterScroll(40.0 * update);
        // At most the travel so far plus one 60 px step per update, plus one
        // row of rounding, beyond the initial 200 px.
        expect(
          preparedMax,
          lessThanOrEqualTo(200.0 + update * (40.0 + 60.0) + 50.0),
        );
        expect(preparedMax, greaterThanOrEqualTo(previous));
        previous = preparedMax;
      }
      expect(previous, greaterThan(200.0));

      // A fast coast can fall back to base-cache random access before its
      // next sample re-enters predictive range. The new viewport is backed
      // immediately, and only the speculative runway grows in steps.
      expect(preparedMaxAfterScroll(8000), equals(8200.0));
      final preparedAfterReentry = preparedMaxAfterScroll(9200);
      expect(preparedAfterReentry, greaterThan(9400.0));
      expect(preparedAfterReentry, lessThanOrEqualTo(9460.0));
    });
  });

  group('ListView - Validation', () {
    test('rejects negative itemCount', () {
      expect(
        () => ListView.builder(
          itemCount: -1,
          itemBuilder: (context, index) => const SizedBox(),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects invalid itemExtent', () {
      expect(
        () => ListView.builder(
          itemCount: 10,
          itemExtent: 0.0,
          itemBuilder: (context, index) => const SizedBox(),
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(
        () => ListView.builder(
          itemCount: 10,
          itemExtent: -5.0,
          itemBuilder: (context, index) => const SizedBox(),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects negative cacheExtent', () {
      expect(
        () => ListView.builder(
          itemCount: 10,
          cacheExtent: -10.0,
          itemBuilder: (context, index) => const SizedBox(),
        ),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('ListView - Scrollbar Random Access', () {
    test(
      'slow uncovered thumb movement grows a predictive corridor instead of stepping',
      () {
        final controller = ScrollController();
        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ListView.builder(
              controller: controller,
              itemCount: 100000,
              itemExtent: 50.0,
              cacheExtent: 250.0,
              itemBuilder: (context, index) => SizedBox(
                key: ValueKey('slow-scrub-$index'),
                height: 50,
                child: Text('slow-$index'),
              ),
            ),
          ),
        ).createElement();

        root.mount(null, null);
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
        var snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final layoutOwner = LayoutOwner()..rootNode = root.layoutNode;

        void dispatchScroll(double offset) {
          final payload = ByteData(8)..setFloat64(0, offset, Endian.little);
          root.dispatchEvent(
            const NativeEventDescriptor(
              nodeId: NativeNodeId(1),
              eventType: 'scroll',
            ),
            payload.buffer.asUint8List(),
          );
        }

        // 1,200px is outside the initial retained range but is only three
        // viewports away. A long ListView can produce offsets like this from a
        // very small, slow scrollbar-thumb movement. It should therefore use
        // the bounded predictive corridor rather than latching random access.
        dispatchScroll(1200.0);
        expect(layoutOwner.hasPendingLayout, isTrue);
        layoutOwner.flushLayout();

        snapshot = root.materialiseIncremental(snapshot);
        final scroll = snapshot.nodes.values.singleWhere(
          (node) => node.viewType.value == 'UIScrollView',
        );
        final preparedMax =
            (scroll.properties['preparedScrollMax'] as NativeDoubleValue).value;

        // Base-cache random access would stop at 1,450. The predictive path
        // must prepare substantially farther ahead so the next slow thumb
        // samples can move natively without a gate/hold/release cycle.
        expect(preparedMax, greaterThan(1450.0));

        // The next 500px thumb sample sits well inside that prepared corridor
        // and must remain a zero-layout native movement.
        dispatchScroll(1700.0);
        expect(controller.offset, equals(1700.0));
        expect(layoutOwner.hasPendingLayout, isFalse);

        // More importantly, prefetch must restart *before* the native viewport
        // reaches the hard prepared edge. A long ListView scrollbar can advance
        // by well over one logical viewport between adjacent platform frames,
        // even while the finger is moving the thumb slowly. Leaving only the
        // old ~0.35-viewport guard lets UIKit cross the hard gate first, which
        // forces a backward clamp followed by a forward release (visible shake).
        // Probe a point 2.5 viewports before the published hard edge: it is still
        // fully backed native content, but must already schedule the next runway.
        final prefetchProbe = preparedMax - (400.0 * 2.5);
        expect(prefetchProbe, greaterThan(1700.0));
        expect(prefetchProbe, lessThan(preparedMax));
        dispatchScroll(prefetchProbe);
        expect(controller.offset, equals(prefetchProbe));
        expect(layoutOwner.hasPendingLayout, isTrue);

        layoutOwner.flushLayout();
        final advanced = root.materialiseIncremental(snapshot);
        final advancedScroll = advanced.nodes.values.singleWhere(
          (node) => node.viewType.value == 'UIScrollView',
        );
        final advancedPreparedMax =
            (advancedScroll.properties['preparedScrollMax']
                    as NativeDoubleValue)
                .value;
        expect(advancedPreparedMax, greaterThan(preparedMax));
      },
    );

    test('rapid uncovered relocations coalesce to the latest destination', () {
      final builtIndices = <int>{};
      final controller = ScrollController();

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: ListView.builder(
            controller: controller,
            itemCount: 100000,
            itemExtent: 50.0,
            cacheExtent: 250.0,
            itemBuilder: (context, index) {
              builtIndices.add(index);
              return SizedBox(
                key: ValueKey('fast_$index'),
                width: 300,
                height: 50,
              );
            },
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
      root.takePendingMutations();

      final initialBuildCount = builtIndices.length;
      expect(builtIndices, contains(0));

      var scheduledLayouts = 0;
      final layoutOwner = LayoutOwner(onNeedsLayout: () => scheduledLayouts++)
        ..rootNode = root.layoutNode;

      void dispatchScroll(double offset) {
        final payload = ByteData(8)..setFloat64(0, offset, Endian.little);
        root.dispatchEvent(
          const NativeEventDescriptor(
            nodeId: NativeNodeId(1),
            eventType: 'scroll',
          ),
          payload.buffer.asUint8List(),
        );
      }

      // Model a scrollbar thumb crossing several distant positions before the
      // deferred runtime layout has a chance to flush. Intermediate
      // destinations must not synchronously build/dispose child subtrees.
      dispatchScroll(1200.0);
      dispatchScroll(12000.0);
      dispatchScroll(50000.0);

      expect(controller.offset, equals(50000.0));
      expect(builtIndices.length, equals(initialBuildCount));
      expect(builtIndices, isNot(contains(24)));
      expect(builtIndices, isNot(contains(240)));
      expect(scheduledLayouts, equals(1));
      expect(layoutOwner.hasPendingLayout, isTrue);

      layoutOwner.flushLayout();

      // 50,000px / 50px = item 1,000. Only the final viewport plus the base
      // cache is materialised; obsolete scrollbar positions were skipped.
      expect(builtIndices, contains(1000));
      expect(builtIndices, isNot(contains(24)));
      expect(builtIndices, isNot(contains(240)));
      expect(builtIndices.length, lessThan(50));
    });
  });

  group('ListViewportStrategy - Sparse Variable Extents', () {
    test('adopting the same strategy preserves measured extents', () {
      final strategy = ListViewportStrategy();
      const constraints = BoxConstraints.tightFor(width: 300, height: 400);

      strategy.computeContentSize(
        constraints: constraints,
        itemCount: 9,
        padding: EdgeInsets.zero,
        scrollDirection: Axis.vertical,
      );
      for (var index = 0; index < 9; index++) {
        strategy.recordMeasuredChildExtent(index, 100);
      }

      strategy.adoptStateFrom(strategy);

      expect(
        strategy
            .computeContentSize(
              constraints: constraints,
              itemCount: 9,
              padding: EdgeInsets.zero,
              scrollDirection: Axis.vertical,
            )
            .height,
        900,
      );
      expect(strategy.logicalOffsetForIndex(3), 300);
    });

    test('million-item sparse measurements support direct offset lookup', () {
      final strategy = ListViewportStrategy();
      const constraints = BoxConstraints.tightFor(width: 300, height: 400);
      const itemCount = 1000000;

      strategy.computeContentSize(
        constraints: constraints,
        itemCount: itemCount,
        padding: EdgeInsets.zero,
        scrollDirection: Axis.vertical,
      );
      expect(strategy.recordMeasuredChildExtent(0, 200.0), isTrue);
      expect(strategy.recordMeasuredChildExtent(500000, 400.0), isTrue);
      expect(strategy.recordMeasuredChildExtent(999999, 100.0), isTrue);

      final contentSize = strategy.computeContentSize(
        constraints: constraints,
        itemCount: itemCount,
        padding: EdgeInsets.zero,
        scrollDirection: Axis.vertical,
      );
      expect(contentSize.height, equals(56000532.0));

      // Item 500,000 starts at 500,000 * 56 plus the +144px correction from
      // item 0. Sparse prefix indexing finds it directly without visiting the
      // half-million intermediate items.
      final range = strategy.computeRetainedRange(
        scrollOffset: 28000144.0,
        viewportExtent: 100.0,
        cacheExtentBefore: 0.0,
        cacheExtentAfter: 0.0,
        itemCount: itemCount,
        padding: EdgeInsets.zero,
        scrollDirection: Axis.vertical,
        constraints: constraints,
        mainAxisReversed: false,
      );

      expect(range.$1, equals(500000));
      expect(range.$2, equals(500000));
    });
  });
}

class _KeyedClampingList extends StatelessWidget {
  const _KeyedClampingList({
    required this.items,
    required this.extent,
    required this.controller,
  });

  final List<String> items;
  final double extent;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,

      child: ListView.builder(
        controller: controller,
        itemCount: items.length,
        itemExtent: extent,
        cacheExtent: 0,
        findChildIndexCallback: (key) => switch (key) {
          ValueKey<String>(:final value) => items.indexOf(value),
          _ => null,
        },

        itemBuilder: (context, index) => SizedBox(
          key: ValueKey(items[index]),
          height: extent,

          child: Text(items[index]),
        ),
      ),
    );
  }
}

class _DisposeTrackingItem extends StatefulWidget {
  const _DisposeTrackingItem({
    super.key,
    required this.index,
    required this.onDispose,
  });

  final int index;
  final void Function(int index) onDispose;

  @override
  State<_DisposeTrackingItem> createState() => _DisposeTrackingItemState();
}

class _DisposeTrackingItemState extends State<_DisposeTrackingItem> {
  @override
  Widget build(BuildContext context) =>
      SizedBox(height: 50, child: Text('state-${widget.index}'));

  @override
  void dispose() {
    widget.onDispose(widget.index);
    super.dispose();
  }
}
