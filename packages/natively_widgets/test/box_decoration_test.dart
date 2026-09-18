import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  group('BoxDecoration and Supporting Primitives', () {
    test('BorderSide properties, copyWith, and equality', () {
      const side = BorderSide(color: Color(0xFF112233), width: 3.0);
      expect(side.color, const Color(0xFF112233));
      expect(side.width, 3.0);
      expect(side.style, BorderStyle.solid);

      final updated = side.copyWith(width: 5.0, style: BorderStyle.none);
      expect(updated.width, 5.0);
      expect(updated.style, BorderStyle.none);
      expect(updated.color, const Color(0xFF112233));

      expect(BorderSide.none.width, 0.0);
      expect(BorderSide.none.style, BorderStyle.none);

      expect(() => BorderSide(width: -1.0), throwsA(isA<AssertionError>()));
    });

    test('Border uniform and non-uniform dimensions', () {
      final uniform = Border.all(color: const Color(0xFF000000), width: 4.0);
      expect(uniform.isUniform, isTrue);
      expect(uniform.dimensions, const EdgeInsets.all(4.0));

      const nonUniform = Border(
        top: BorderSide(width: 2.0),
        right: BorderSide(width: 4.0),
        bottom: BorderSide(width: 6.0),
        left: BorderSide(width: 8.0),
      );
      expect(nonUniform.isUniform, isFalse);
      expect(
        nonUniform.dimensions,
        const EdgeInsets.fromLTRB(8.0, 2.0, 4.0, 6.0),
      );
    });

    test('BoxShadow properties, toPaintRect, and wire serialization', () {
      const shadow = BoxShadow(
        color: Color(0x80000000),
        offset: Offset(4.0, 6.0),
        blurRadius: 10.0,
        spreadRadius: 2.0,
      );
      expect(shadow.color, const Color(0x80000000));
      expect(shadow.offset, const Offset(4.0, 6.0));
      expect(shadow.blurRadius, 10.0);
      expect(shadow.spreadRadius, 2.0);

      const boxRect = Rect.fromLTWH(0.0, 0.0, 100.0, 100.0);
      final paintRect = shadow.toPaintRect(boxRect);
      // shifted by (4, 6) -> (4, 6, 104, 106), then inflated by 2 -> (2, 4, 106, 108)
      expect(paintRect.left, 2.0);
      expect(paintRect.top, 4.0);
      expect(paintRect.right, 106.0);
      expect(paintRect.bottom, 108.0);

      expect(
        shadow.toWireString(),
        '${const Color(0x80000000).value},4.0,6.0,10.0,2.0,0',
      );
    });

    test('LinearGradient wire strings and descriptors', () {
      const gradient = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFF0000), Color(0xFF0000FF)],
        stops: [0.0, 1.0],
      );
      expect(gradient.colorsWireString, '${0xFFFF0000},${0xFF0000FF}');
      expect(gradient.stopsWireString, '0.0,1.0');
      expect(gradient.wireDescriptor, 'linear,-1.0,-1.0,1.0,1.0,0');
    });

    test('RadialGradient wire strings and descriptors', () {
      const radial = RadialGradient(
        center: Alignment.center,
        radius: 0.8,
        colors: [Color(0xFFFFFFFF), Color(0xFF000000)],
      );
      expect(radial.colorsWireString, '${0xFFFFFFFF},${0xFF000000}');
      expect(radial.stopsWireString, '');
      expect(radial.wireDescriptor, 'radial,0.0,0.0,0.8,0.0,0.0,0.0,0');
    });

    test('SweepGradient wire strings and descriptors', () {
      const sweep = SweepGradient(
        center: Alignment.center,
        startAngle: 0.0,
        endAngle: math.pi * 2,
        colors: [Color(0xFF00FF00), Color(0xFFFF0000)],
      );
      expect(sweep.wireDescriptor, 'sweep,0.0,0.0,0.0,${math.pi * 2},0');
    });

    test('ImageProvider and DecorationImage', () {
      const net = NetworkImage('https://example.com/logo.png');
      expect(net.wireUri, 'https://example.com/logo.png');

      const asset = AssetImage('icons/star.png', package: 'my_pkg');
      expect(asset.wireUri, 'asset://my_pkg/icons/star.png');

      const file = FileImage('/data/cache/img.png');
      expect(file.wireUri, 'file:///data/cache/img.png');

      final mem = MemoryImage([1, 2, 3]);
      expect(mem.wireUri, startsWith('memory:'));

      final decImg = DecorationImage(
        image: net,
        fit: BoxFit.cover,
        repeat: ImageRepeat.repeatX,
        opacity: 0.8,
      );
      expect(decImg.image, net);
      expect(decImg.fit, BoxFit.cover);
      expect(decImg.repeat, ImageRepeat.repeatX);
      expect(decImg.opacity, 0.8);
    });

    test('DecorationImage uses Flutter scaleDown default on the wire', () {
      final root = NativeControlRoot(
        child: DecoratedBox(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: const NetworkImage('https://example.com/a.png'),
            ),
          ),
          child: const SizedBox(width: 20, height: 20),
        ),
      ).createElement();
      root.mount(null, null);
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(const BoxConstraints());

      final node = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      )[const NativeNodeId(1)]!;
      expect(
        (node.properties['imageFit'] as NativeIntValue).value,
        BoxFit.scaleDown.index,
      );
    });

    test(
      'deferred image and decoration settings fail outside debug mode too',
      () {
        expect(
          () => DecorationImage(
            image: const NetworkImage('https://example.com/a.png'),
            matchTextDirection: true,
          ).validateSupported(),
          throwsUnsupportedError,
        );
        for (final mode in BlendMode.values) {
          expect(
            () => validateBackgroundBlendMode(mode),
            throwsUnsupportedError,
          );
        }
        expect(() => validateBackgroundBlendMode(null), returnsNormally);
      },
    );

    test('MemoryImage equality and hash contract', () {
      final img1 = MemoryImage([1, 2, 3, 4], scale: 1.0);
      final img1Same = img1;
      final img1Equal = MemoryImage([1, 2, 3, 4], scale: 1.0);
      final imgDiffBytesSameLen = MemoryImage([1, 2, 3, 5], scale: 1.0);
      final imgDiffBytesDiffLen = MemoryImage([1, 2, 3], scale: 1.0);
      final imgDiffScale = MemoryImage([1, 2, 3, 4], scale: 2.0);

      // Same object:
      expect(img1 == img1Same, isTrue);
      expect(img1.hashCode, equals(img1Same.hashCode));

      // Equal bytes, same scale (different list instances):
      expect(img1 == img1Equal, isTrue);
      expect(img1.hashCode, equals(img1Equal.hashCode));

      // Different bytes with same length:
      expect(img1 == imgDiffBytesSameLen, isFalse);

      // Different bytes with different length:
      expect(img1 == imgDiffBytesDiffLen, isFalse);

      // Different scale:
      expect(img1 == imgDiffScale, isFalse);
    });

    test('GradientRotation and gradient transform', () {
      const rot = GradientRotation(math.pi / 2);
      expect(rot.radians, math.pi / 2);
      expect(rot, equals(const GradientRotation(math.pi / 2)));
      expect(
        rot.hashCode,
        equals(const GradientRotation(math.pi / 2).hashCode),
      );
      expect(rot == const GradientRotation(math.pi), isFalse);

      final matrix = rot.transform(const Rect.fromLTWH(0, 0, 100, 100));
      expect(matrix, isNotNull);

      // LinearGradient with transform includes rotation in wireDescriptor:
      const linearWithRot = LinearGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFF000000)],
        transform: GradientRotation(math.pi / 4),
      );
      expect(linearWithRot.wireDescriptor, contains('${math.pi / 4}'));

      // RadialGradient with transform:
      const radialWithRot = RadialGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFF000000)],
        transform: GradientRotation(math.pi / 3),
      );
      expect(radialWithRot.wireDescriptor, contains('${math.pi / 3}'));

      // SweepGradient with transform:
      const sweepWithRot = SweepGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFF000000)],
        transform: GradientRotation(math.pi / 6),
      );
      expect(sweepWithRot.wireDescriptor, contains('${math.pi / 6}'));

      // Equality checks transform:
      const linearNoRot = LinearGradient(
        colors: [Color(0xFFFFFFFF), Color(0xFF000000)],
      );
      expect(linearWithRot == linearNoRot, isFalse);
    });

    test('only cross-platform gradient semantics are admitted', () {
      expect(
        () => LinearGradient(
          colors: const [Color(0xFFFFFFFF), Color(0xFF000000)],
          tileMode: TileMode.repeated,
        ).wireDescriptor,
        throwsUnsupportedError,
      );
      expect(
        () => RadialGradient(
          colors: const [Color(0xFFFFFFFF), Color(0xFF000000)],
          focal: Alignment.topLeft,
        ).wireDescriptor,
        throwsUnsupportedError,
      );
      expect(
        () => SweepGradient(
          colors: const [Color(0xFFFFFFFF), Color(0xFF000000)],
          startAngle: 0,
          endAngle: math.pi,
        ).wireDescriptor,
        throwsUnsupportedError,
      );
    });

    test('BoxDecoration properties, padding and assertions', () {
      final border = Border.all(width: 5.0);
      final deco = BoxDecoration(
        color: const Color(0xFF00AAFF),
        border: border,
        borderRadius: BorderRadius.circular(10.0),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 4.0)],
      );

      expect(deco.color, const Color(0xFF00AAFF));
      expect(deco.border, border);
      expect(deco.padding, const EdgeInsets.all(5.0));
      expect(deco.borderRadius, BorderRadius.circular(10.0));
      expect(deco.boxShadow!.length, 1);
      expect(deco.shape, BoxShape.rectangle);

      // Circle shape with borderRadius must throw assertion error:
      expect(
        () => BoxDecoration(
          shape: BoxShape.circle,
          borderRadius: BorderRadius.circular(8.0),
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });
}
