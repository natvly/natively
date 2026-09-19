import 'dart:math' as math;

import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('Transform Widget and Matrix4', () {
    test('Matrix4 serialization to 16-element comma-separated string', () {
      final m = Matrix4.identity()
        ..translate(10.0, 20.0, 0.0)
        ..scale(2.0, 3.0, 1.0);

      final wire = m.toWireString();
      final parts = wire.split(',').map(double.parse).toList();
      expect(parts.length, 16);
      expect(parts[0], 2.0); // m00 (scale x)
      expect(parts[5], 3.0); // m11 (scale y)
      expect(parts[12], 10.0); // m03 (trans x)
      expect(parts[13], 20.0); // m13 (trans y)
    });

    test(
      'Transform.rotate mounts NativeControl with rotation matrix and alignment',
      () {
        final root = NativeControlRoot(
          child: Transform.rotate(
            angle: math.pi / 2,
            alignment: Alignment.center,
            child: const SizedBox(width: 100, height: 100),
          ),
        ).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 200)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        expect(snapshot.nodeCount, 2);
        final node = snapshot[const NativeNodeId(1)];
        expect(node, isNotNull);
        expect(node!.viewType.value, 'UIView');
        expect(node.properties.containsKey('transform'), isTrue);
        expect(node.properties.containsKey('transformAlignment'), isTrue);
        expect(
          (node.properties['transformAlignment'] as NativeStringValue).value,
          '0.0,0.0', // center is (0, 0)
        );
      },
    );

    test(
      'Transform with AlignmentDirectional resolves according to ambient Directionality',
      () {
        final ltrRoot = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Transform.rotate(
              angle: math.pi / 4,
              alignment: AlignmentDirectional.centerStart,
              child: const SizedBox(width: 50, height: 50),
            ),
          ),
        ).createElement();
        ltrRoot.mount(null, null);
        final owner1 = LayoutOwner();
        ltrRoot.layoutNode.attach(owner1);
        ltrRoot.layoutNode.layout(BoxConstraints.tight(const Size(100, 100)));
        final ltrSnapshot = ltrRoot.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final ltrNode = ltrSnapshot[const NativeNodeId(1)];
        expect(ltrNode, isNotNull);
        expect(
          (ltrNode!.properties['transformAlignment'] as NativeStringValue)
              .value,
          '-1.0,0.0',
        );

        final rtlRoot = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Transform.rotate(
              angle: math.pi / 4,
              alignment: AlignmentDirectional.centerStart,
              child: const SizedBox(width: 50, height: 50),
            ),
          ),
        ).createElement();
        rtlRoot.mount(null, null);
        final owner2 = LayoutOwner();
        rtlRoot.layoutNode.attach(owner2);
        rtlRoot.layoutNode.layout(BoxConstraints.tight(const Size(100, 100)));
        final rtlSnapshot = rtlRoot.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final rtlNode = rtlSnapshot[const NativeNodeId(1)];
        expect(rtlNode, isNotNull);
        expect(
          (rtlNode!.properties['transformAlignment'] as NativeStringValue)
              .value,
          '1.0,0.0',
        );
      },
    );

    test('Transform.translate creates correct translation matrix', () {
      final root = NativeControlRoot(
        child: Transform.translate(
          offset: const Offset(25, -15),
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

      final node = snapshot[const NativeNodeId(1)];
      expect(node, isNotNull);
      final transformString =
          (node!.properties['transform'] as NativeStringValue).value;
      final parts = transformString.split(',').map(double.parse).toList();
      expect(parts[12], 25.0);
      expect(parts[13], -15.0);
    });

    test('Transform.scale creates correct scaling matrix', () {
      final root = NativeControlRoot(
        child: Transform.scale(
          scale: 1.5,
          child: const SizedBox(width: 60, height: 60),
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(100, 100)));

      final snapshot = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );

      final node = snapshot[const NativeNodeId(1)];
      expect(node, isNotNull);
      final transformString =
          (node!.properties['transform'] as NativeStringValue).value;
      final parts = transformString.split(',').map(double.parse).toList();
      expect(parts[0], 1.5);
      expect(parts[5], 1.5);
    });

    test('Transform layout node proxies child layout without altering size', () {
      final root = NativeControlRoot(
        child: Transform.scale(
          scale: 2.0,
          child: const SizedBox(width: 50, height: 40),
        ),
      ).createElement();
      root.mount(null, null);
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(const BoxConstraints());

      // Layout size remains child layout size (50, 40), transform is purely visual
      expect(root.layoutNode.size, const Size(50, 40));
    });

    test(
      'unsupported shear and transformHitTests false fail at materialisation',
      () {
        final shear = Matrix4.identity()..setEntry(0, 1, 0.25);
        final shearRoot = NativeControlRoot(
          child: Transform(transform: shear, child: const SizedBox()),
        ).createElement();
        shearRoot.mount(null, null);
        shearRoot.layoutNode.attach(LayoutOwner());
        shearRoot.layoutNode.layout(const BoxConstraints());
        expect(
          () => shearRoot.materialiseIncremental(
            const NativeTreeSnapshot.empty(),
          ),
          throwsUnsupportedError,
        );

        final hitTestRoot = NativeControlRoot(
          child: Transform(
            transform: Matrix4.identity(),
            transformHitTests: false,
            child: const SizedBox(),
          ),
        ).createElement();
        hitTestRoot.mount(null, null);
        hitTestRoot.layoutNode.attach(LayoutOwner());
        hitTestRoot.layoutNode.layout(const BoxConstraints());
        expect(
          () => hitTestRoot.materialiseIncremental(
            const NativeTreeSnapshot.empty(),
          ),
          throwsUnsupportedError,
        );
      },
    );
  });
}
