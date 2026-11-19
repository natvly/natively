import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Container Widget Composition and Sizing', () {
    test('Unadorned Container produces 0 native control nodes', () {
      final root = NativeControlRoot(
        child: Container(child: const SizedBox(width: 40, height: 40)),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(const BoxConstraints());

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      // Unadorned Container is 100% virtual layout widgets, producing 0 native nodes
      // (only root node 0 exists)
      expect(snapshot.nodeCount, 1);
      expect(root.layoutNode.size, const Size(40, 40));
    });

    test(
      'Container with color mounts DecoratedBox and passes color property',
      () {
        final root = NativeControlRoot(
          child: Container(
            color: const Color(0xFF112233),
            child: const SizedBox(width: 50, height: 50),
          ),
        ).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(const BoxConstraints());

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        // Root + DecoratedBox
        expect(snapshot.nodeCount, 2);
        final decoNode = snapshot[const NativeNodeId(1)];
        expect(decoNode, isNotNull);
        expect(decoNode!.viewType.value, 'UIView');
        expect(
          (decoNode.properties['backgroundColor'] as NativeColorValue).argb,
          const Color(0xFF112233).value,
        );
        expect(root.layoutNode.size, const Size(50, 50));
      },
    );

    test('Container with width, height tightens layout constraints', () {
      final root = NativeControlRoot(
        child: Container(
          width: 120,
          height: 80,
          color: const Color(0xFFFF0000),
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(const BoxConstraints());

      expect(root.layoutNode.size, const Size(120, 80));
    });

    test('Container with margin wraps outer space', () {
      final root = NativeControlRoot(
        child: Container(
          margin: const EdgeInsets.all(15),
          width: 50,
          height: 50,
          color: const Color(0xFF00FF00),
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(const BoxConstraints());

      // Total size includes margin (15*2 + 50 = 80)
      expect(root.layoutNode.size, const Size(80, 80));
    });

    test('Container with padding offsets child inside', () {
      final root = NativeControlRoot(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          color: const Color(0xFF0000FF),
          child: const SizedBox(width: 30, height: 20),
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(const BoxConstraints());

      // Total size = 30 + 20 = 50 width, 20 + 10 = 30 height
      expect(root.layoutNode.size, const Size(50, 30));
    });

    test('Container with decoration passes border and borderRadius', () {
      final root = NativeControlRoot(
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            border: Border.all(color: const Color(0xFF000000), width: 2.0),
            borderRadius: BorderRadius.circular(8.0),
          ),
          child: const SizedBox(width: 60, height: 60),
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(const BoxConstraints());

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      final decoNode = snapshot[const NativeNodeId(1)];
      expect(decoNode, isNotNull);
      expect(
        (decoNode!.properties['borderWidth'] as NativeDoubleValue).value,
        2.0,
      );
      expect(
        (decoNode.properties['borderRadius'] as NativeDoubleValue).value,
        8.0,
      );
    });

    test('Container throws when both color and decoration are provided', () {
      expect(
        () => Container(
          color: const Color(0xFFFF0000),
          decoration: const BoxDecoration(color: Color(0xFF0000FF)),
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test(
      'Container throws when clipBehavior is non-none without decoration',
      () {
        expect(
          () => Container(clipBehavior: Clip.hardEdge),
          throwsA(isA<AssertionError>()),
        );
      },
    );

    test(
      'Container with clipBehavior derives ClipRRect from rounded BoxDecoration',
      () {
        final container = Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12.0)),
          child: const SizedBox(width: 40, height: 40),
        );

        // Build container and inspect widget tree composition:
        final root = NativeControlRoot(child: container).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(const BoxConstraints());

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        // Should have root + clip node + decorated node
        final nodes = snapshot.nodes.values
            .where((n) => n.id != snapshot.rootId)
            .toList();
        expect(
          nodes.any((n) => n.properties.containsKey('borderRadius')),
          isTrue,
        );
        expect(
          nodes.any((n) => n.properties.containsKey('clipBehavior')),
          isTrue,
        );
      },
    );

    test(
      'Container with clipBehavior derives ClipOval from circle BoxDecoration',
      () {
        final container = Container(
          clipBehavior: Clip.antiAlias,
          decoration: const BoxDecoration(shape: BoxShape.circle),
          child: const SizedBox(width: 40, height: 40),
        );

        final root = NativeControlRoot(child: container).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(const BoxConstraints());

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        final nodes = snapshot.nodes.values
            .where((n) => n.id != snapshot.rootId)
            .toList();
        expect(
          nodes.any((n) => n.properties['shape'] == const NativeIntValue(1)),
          isTrue,
        );
        expect(
          nodes.any(
            (n) => n.properties['clipBehavior'] == const NativeIntValue(1),
          ),
          isTrue,
        );
      },
    );

    group('Container -> Padding -> Text Layout Regression', () {
      test('Container with padding produces exact relative child frames', () {
        final container = Container(
          padding: const EdgeInsets.only(left: 16, top: 55, right: 16),
          child: const Text('Hello World'),
        );

        final root = NativeControlRoot(child: container).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        // Native node 1 is the native paragraph for Text
        final textNode = snapshot[const NativeNodeId(1)];
        expect(textNode, isNotNull);
        expect(textNode!.viewType.value, 'NativeParagraph');
        expect(textNode.frame.left, 16.0);
        expect(textNode.frame.top, 55.0);
      });

      test('Container with EdgeInsets.zero', () {
        final container = Container(
          padding: EdgeInsets.zero,
          child: const Text('Hello'),
        );
        final root = NativeControlRoot(child: container).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textNode = snapshot[const NativeNodeId(1)];
        expect(textNode, isNotNull);
        expect(textNode!.frame.left, 0.0);
        expect(textNode.frame.top, 0.0);
      });

      test('Container with top padding 55', () {
        final container = Container(
          padding: const EdgeInsets.only(top: 55),
          child: const Text('Hello'),
        );
        final root = NativeControlRoot(child: container).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textNode = snapshot[const NativeNodeId(1)];
        expect(textNode, isNotNull);
        expect(textNode!.frame.left, 0.0);
        expect(textNode.frame.top, 55.0);
      });

      test('Padding widget with top padding 55', () {
        final widget = const Padding(
          padding: EdgeInsets.only(top: 55),
          child: Text('Hello'),
        );
        final root = NativeControlRoot(child: widget).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textNode = snapshot[const NativeNodeId(1)];
        expect(textNode, isNotNull);
        expect(textNode!.frame.left, 0.0);
        expect(textNode.frame.top, 55.0);
      });

      test('Nested Container with cumulative padding', () {
        final widget = Container(
          padding: const EdgeInsets.all(20),
          child: Container(
            padding: const EdgeInsets.only(top: 30),
            child: const Text('Hello'),
          ),
        );
        final root = NativeControlRoot(child: widget).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final textNode = snapshot[const NativeNodeId(1)];
        expect(textNode, isNotNull);
        expect(textNode!.frame.left, 20.0);
        expect(textNode.frame.top, 50.0);
      });
    });
  });
}
