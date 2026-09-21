import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/clip_widgets.dart' show ClipPath;
import 'package:test/test.dart';

void main() {
  group('Clipping Widgets', () {
    test(
      'ClipRect mounts NativeControl with clipBehavior and layout proxy',
      () {
        final root = const NativeControlRoot(
          child: ClipRect(
            clipBehavior: Clip.hardEdge,
            child: SizedBox(width: 100, height: 100),
          ),
        ).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 200)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        // Root (id 0) and ClipRect (id 1)
        expect(snapshot.nodeCount, 2);
        final clipNode = snapshot[const NativeNodeId(1)];
        expect(clipNode, isNotNull);
        expect(clipNode!.viewType.value, 'UIView');
        expect(
          (clipNode.properties['clipBehavior'] as NativeIntValue).value,
          Clip.hardEdge.index,
        );
      },
    );

    test('ClipRRect passes borderRadius to native node', () {
      final root = NativeControlRoot(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12.0),
          clipBehavior: Clip.antiAlias,
          child: const SizedBox(width: 80, height: 80),
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 200)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      final clipNode = snapshot[const NativeNodeId(1)];
      expect(clipNode, isNotNull);
      expect(clipNode!.viewType.value, 'UIView');
      expect(
        (clipNode.properties['borderRadius'] as NativeDoubleValue).value,
        12.0,
      );
      expect(
        (clipNode.properties['clipBehavior'] as NativeIntValue).value,
        1, // Phase 9 normalises hardEdge/antiAlias to one geometry clip ABI value,
      );
    });

    test(
      'ClipRRect preserves elliptical radii without collapsing to scalar',
      () {
        final root = const NativeControlRoot(
          child: ClipRRect(
            borderRadius: BorderRadius.all(Radius.elliptical(10.0, 20.0)),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(width: 80, height: 80),
          ),
        ).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 200)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        final clipNode = snapshot[const NativeNodeId(1)];
        expect(clipNode, isNotNull);
        expect(
          (clipNode!.properties['borderRadiusCorners'] as NativeStringValue)
              .value,
          '10.0,20.0,10.0,20.0,10.0,20.0,10.0,20.0',
        );
      },
    );

    test(
      'ClipOval passes admitted clipBehavior, oval shape, and clipOval flag',
      () {
        final root = const NativeControlRoot(
          child: ClipOval(
            clipBehavior: Clip.antiAlias,
            child: SizedBox(width: 50, height: 50),
          ),
        ).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 100)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        final clipNode = snapshot[const NativeNodeId(1)];
        expect(clipNode, isNotNull);
        expect(clipNode!.viewType.value, 'UIView');
        expect(
          (clipNode.properties['clipBehavior'] as NativeIntValue).value,
          1, // Phase 9 normalises hardEdge/antiAlias to one geometry clip ABI value,
        );
        expect(
          (clipNode.properties['shape'] as NativeIntValue).value,
          2, // 2 = oval
        );
        expect(
          (clipNode.properties['clipOval'] as NativeBoolValue).value,
          isTrue,
        );
      },
    );

    test('Clip.antiAliasWithSaveLayer is rejected at materialisation', () {
      final root = const NativeControlRoot(
        child: ClipOval(
          clipBehavior: Clip.antiAliasWithSaveLayer,
          child: SizedBox(width: 50, height: 50),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(const BoxConstraints());
      expect(
        () => root.materialiseIncremental(const NativeTreeSnapshot.empty()),
        throwsUnsupportedError,
      );
    });

    test(
      'ClipPath throws UnsupportedError in Phase 9 (explicitly deferred)',
      () {
        expect(
          () => ClipPath(
            clipBehavior: Clip.antiAlias,
            child: const SizedBox(width: 60, height: 40),
          ),
          throwsUnsupportedError,
        );
      },
    );

    test(
      'Stack clipBehavior defaults to Clip.none (0 native nodes) and materializes native node when clipped',
      () {
        // 1. Unclipped Stack: 0 extra native control nodes (only root node)
        final rootUnclipped = const NativeControlRoot(
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [SizedBox(width: 50, height: 50)],
          ),
        ).createElement();
        rootUnclipped.mount(null, null);
        final owner1 = LayoutOwner();
        rootUnclipped.layoutNode.attach(owner1);
        rootUnclipped.layoutNode.layout(
          BoxConstraints.tight(const Size(100, 100)),
        );

        final snapshotUnclipped = rootUnclipped.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        expect(snapshotUnclipped.nodeCount, 1);

        // 2. Clipped Stack: materializes native clipping boundary (root + 1 node)
        final rootClipped = const NativeControlRoot(
          child: Stack(
            textDirection: TextDirection.ltr,
            clipBehavior: Clip.hardEdge,
            children: [SizedBox(width: 50, height: 50)],
          ),
        ).createElement();
        rootClipped.mount(null, null);
        final owner2 = LayoutOwner();
        rootClipped.layoutNode.attach(owner2);
        rootClipped.layoutNode.layout(
          BoxConstraints.tight(const Size(100, 100)),
        );

        final snapshotClipped = rootClipped.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        expect(snapshotClipped.nodeCount, 2);
        final stackNode = snapshotClipped.nodes.values.firstWhere(
          (n) => n.id != snapshotClipped.rootId,
        );
        expect(stackNode.properties['clipBehavior'], const NativeIntValue(1));
      },
    );
  });
}
