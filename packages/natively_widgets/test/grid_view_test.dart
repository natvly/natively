import 'dart:typed_data';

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
  group('GridView - Bounded Materialisation and Laziness', () {
    test(
      'GridView.builder with 100,000 items (3 columns) builds bounded rows only',
      () {
        final builtIndices = <int>{};
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: GridView.builder(
              controller: controller,
              itemCount: 100000,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.0,
              ),
              cacheExtent: 200.0,
              itemBuilder: (context, index) {
                builtIndices.add(index);
                return SizedBox(
                  key: ValueKey('grid_$index'),
                  width: 90,
                  height: 90,
                  child: Text('Grid $index'),
                );
              },
            ),
          ),
        ).createElement();

        root.mount(null, null);
        // Viewport width 300, height 400.
        // 3 columns with cross spacing 10 in 300 width:
        // (300 - 20) / 3 = 280 / 3 = 93.33 tile width and height.
        // 400 height + 2 * 200 cache = 800 vertical extent.
        // 800 / (93.33 + 10) ~= 8 rows.
        // 8 rows * 3 columns = ~24 items.
        root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

        expect(builtIndices.length, lessThanOrEqualTo(35));
        expect(builtIndices.contains(0), isTrue);
        expect(builtIndices.contains(1), isTrue);
        expect(builtIndices.contains(2), isTrue);
        expect(builtIndices.contains(100), isFalse);
        expect(builtIndices.contains(99999), isFalse);

        // Max scroll extent reflects 33,334 rows * ~103.33 px > 3,000,000 px
        expect(controller.position.maxScrollExtent, greaterThan(3000000.0));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        // Native views bounded to active range
        expect(snapshot.nodes.length, lessThanOrEqualTo(40));
      },
    );
  });

  group('GridView.count', () {
    test('constructs and lays out tiles according to crossAxisCount', () {
      final built = <int>[];

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GridView.count(
            crossAxisCount: 2,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            children: List.generate(4, (index) {
              built.add(index);
              return SizedBox(
                key: ValueKey('c_$index'),
                width: 100,
                height: 100,
                child: Text('count-$index'),
              );
            }),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(208, 400)));

      expect(built.length, equals(4));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      // SizedBox is structural-only and does not create a native node. Use the
      // native Text descendants to verify the actual 2-column grid geometry.
      expect(_nodeWithText(snapshot, 'count-0').frame.left, equals(0.0));
      expect(_nodeWithText(snapshot, 'count-0').frame.top, equals(0.0));
      expect(_nodeWithText(snapshot, 'count-1').frame.left, equals(108.0));
      expect(_nodeWithText(snapshot, 'count-1').frame.top, equals(0.0));
      expect(_nodeWithText(snapshot, 'count-2').frame.left, equals(0.0));
      expect(_nodeWithText(snapshot, 'count-2').frame.top, equals(108.0));
      expect(_nodeWithText(snapshot, 'count-3').frame.left, equals(108.0));
      expect(_nodeWithText(snapshot, 'count-3').frame.top, equals(108.0));
    });
  });

  group('GridView.extent', () {
    test('computes column count from maxCrossAxisExtent dynamically', () {
      final built = <int>[];

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GridView.extent(
            maxCrossAxisExtent: 100.0,
            children: List.generate(6, (index) {
              built.add(index);
              return SizedBox(key: ValueKey('e_$index'), width: 90, height: 90);
            }),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      // 300 width with max extent 100 -> exactly 3 columns
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));

      expect(built.length, equals(6));
    });
  });

  group('GridView - In-Cache Scrolling', () {
    test('scroll within cache window does not trigger builder calls', () {
      final builtIndices = <int>{};
      final controller = ScrollController();

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GridView.builder(
            controller: controller,
            itemCount: 1000,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
            ),
            cacheExtent: 250.0,
            itemBuilder: (context, index) {
              builtIndices.add(index);
              return SizedBox(
                key: ValueKey('g_$index'),
                width: 100,
                height: 100,
              );
            },
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 400)));
      root.takePendingMutations();

      final initialCount = builtIndices.length;
      expect(initialCount, greaterThan(0));

      // Small scroll inside safe margin (250 * 0.4 = 100)
      final payload = ByteData(8)..setFloat64(0, 30.0, Endian.little);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        payload.buffer.asUint8List(),
      );

      expect(controller.offset, equals(30.0));
      expect(builtIndices.length, equals(initialCount));
    });
  });

  group('GridView - Boundary Shift', () {
    test('native scrolling schedules relayout and mounts entering rows', () {
      final builtIndices = <int>{};
      final controller = ScrollController();

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GridView.builder(
            controller: controller,
            itemCount: 1000,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
            ),
            cacheExtent: 250.0,
            itemBuilder: (context, index) {
              builtIndices.add(index);
              return SizedBox(
                key: ValueKey('boundary_$index'),
                width: 100,
                height: 100,
              );
            },
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 400)));

      // 400px viewport + 250px forward cache at 100px rows retains rows
      // 0..6 initially, i.e. exactly items 0..13. This is the range that was
      // visible in the manual regression before native scrolling stopped
      // committing new rows.
      expect(builtIndices, contains(13));
      expect(builtIndices, isNot(contains(14)));

      var scheduledLayouts = 0;
      final layoutOwner = LayoutOwner(onNeedsLayout: () => scheduledLayouts++)
        ..rootNode = root.layoutNode;

      final payload = ByteData(8)..setFloat64(0, 300.0, Endian.little);
      root.dispatchEvent(
        const NativeEventDescriptor(
          nodeId: NativeNodeId(1),
          eventType: 'scroll',
        ),
        payload.buffer.asUint8List(),
      );

      expect(controller.offset, equals(300.0));
      expect(scheduledLayouts, greaterThan(0));
      expect(layoutOwner.hasPendingLayout, isTrue);

      layoutOwner.flushLayout();

      expect(builtIndices, contains(14));
      expect(builtIndices, contains(18));
      expect(builtIndices, isNot(contains(100)));
    });
  });

  group('GridView - Scrollbar Random Access', () {
    test('rapid uncovered relocations coalesce to the latest destination', () {
      final builtIndices = <int>{};
      final controller = ScrollController();

      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: GridView.builder(
            controller: controller,
            itemCount: 100000,
            cacheExtent: 250.0,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
            ),
            itemBuilder: (context, index) {
              builtIndices.add(index);
              return SizedBox(
                key: ValueKey('grid_$index'),
                child: Text('Grid $index'),
              );
            },
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(300, 400)));
      root.takePendingMutations();

      final initialBuildCount = builtIndices.length;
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

      dispatchScroll(1200.0);
      dispatchScroll(12000.0);
      dispatchScroll(50000.0);

      expect(controller.offset, equals(50000.0));
      expect(builtIndices.length, equals(initialBuildCount));
      expect(builtIndices, isNot(contains(16)));
      expect(builtIndices, isNot(contains(160)));
      expect(scheduledLayouts, equals(1));
      expect(layoutOwner.hasPendingLayout, isTrue);

      layoutOwner.flushLayout();

      // With two 150px rows, 50,000px lands around row 333 (item 666).
      // Only the final viewport plus base cache should be materialised.
      expect(builtIndices, contains(666));
      expect(builtIndices, isNot(contains(16)));
      expect(builtIndices, isNot(contains(160)));
      expect(builtIndices.length, lessThan(60));
    });
  });

  group('GridView - Directionality', () {
    test('vertical RTL mirrors grid columns across the cross axis', () {
      final root = NativeControlRoot(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: GridView.builder(
            itemCount: 2,
            cacheExtent: 0.0,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
            ),
            itemBuilder: (context, index) =>
                SizedBox(child: Text('grid-$index')),
          ),
        ),
      ).createElement();

      root.mount(null, null);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      expect(_nodeWithText(snapshot, 'grid-0').frame.left, equals(100.0));
      expect(_nodeWithText(snapshot, 'grid-1').frame.left, equals(0.0));
    });
  });

  group('GridView - Validation', () {
    test('rejects crossAxisCount <= 0', () {
      expect(
        () => SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 0),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: -1),
        throwsA(isA<AssertionError>()),
      );
    });

    test('rejects maxCrossAxisExtent <= 0', () {
      expect(
        () => SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 0.0),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () =>
            SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: -5.0),
        throwsA(isA<AssertionError>()),
      );
    });

    test('rejects childAspectRatio <= 0', () {
      expect(
        () => SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.0,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('GridView.custom validates cacheExtent', () {
      expect(
        () => GridView.custom(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
          ),
          childrenDelegate: const SliverChildListDelegate(<Widget>[]),
          cacheExtent: -1.0,
        ),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('rejects negative spacings', () {
      expect(
        () => SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          mainAxisSpacing: -2.0,
        ),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: -2.0,
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
