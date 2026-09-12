// Invariant and property tests for BoxConstraints.
//
// Conforms to docs/LAYOUT.md and docs/TESTING.md.

import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  group('BoxConstraints Invariant and Property Tests', () {
    test('enforces fundamental bounds invariant on construction', () {
      // Valid combinations
      expect(
        () => const BoxConstraints(
          minWidth: 0,
          maxWidth: 100,
          minHeight: 0,
          maxHeight: 100,
        ),
        returnsNormally,
      );

      expect(
        () => const BoxConstraints(
          minWidth: 50,
          maxWidth: 50,
          minHeight: 50,
          maxHeight: 50,
        ),
        returnsNormally,
      );

      // Violations: negative min
      expect(
        () => BoxConstraints(minWidth: -1, maxWidth: 10),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BoxConstraints(minHeight: -1, maxHeight: 10),
        throwsA(isA<AssertionError>()),
      );

      // Violations: min > max
      expect(
        () => BoxConstraints(minWidth: 100, maxWidth: 50),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => BoxConstraints(minHeight: 100, maxHeight: 50),
        throwsA(isA<AssertionError>()),
      );
    });

    test('property: constrain(s) strictly satisfies bounds across test space', () {
      final constraintSamples = [
        const BoxConstraints(),
        const BoxConstraints(
          minWidth: 20,
          maxWidth: 150,
          minHeight: 10,
          maxHeight: 80,
        ),
        BoxConstraints.tight(const Size(100, 100)),
        BoxConstraints.loose(const Size(200, 300)),
        const BoxConstraints.expand(),
        const BoxConstraints(
          minWidth: 50,
          maxWidth: double.infinity,
          minHeight: 0,
          maxHeight: 100,
        ),
      ];

      final sizeSamples = [
        Size.zero,
        const Size(5, 5),
        const Size(20, 10),
        const Size(50, 40),
        const Size(100, 100),
        const Size(150, 80),
        const Size(500, 500),
        const Size(double.infinity, double.infinity),
      ];

      for (final c in constraintSamples) {
        for (final s in sizeSamples) {
          final constrained = c.constrain(s);

          expect(
            constrained.width >= c.minWidth,
            isTrue,
            reason:
                'constrained width ${constrained.width} < minWidth ${c.minWidth} for $s in $c',
          );
          expect(
            constrained.width <= c.maxWidth,
            isTrue,
            reason:
                'constrained width ${constrained.width} > maxWidth ${c.maxWidth} for $s in $c',
          );
          expect(
            constrained.height >= c.minHeight,
            isTrue,
            reason:
                'constrained height ${constrained.height} < minHeight ${c.minHeight} for $s in $c',
          );
          expect(
            constrained.height <= c.maxHeight,
            isTrue,
            reason:
                'constrained height ${constrained.height} > maxHeight ${c.maxHeight} for $s in $c',
          );

          // Invariant: constrain(constrain(s)) == constrain(s) (Idempotence)
          final doubleConstrained = c.constrain(constrained);
          expect(doubleConstrained, equals(constrained));
        }
      }
    });

    test(
      'property: loosen always results in zero minimums with preserved maximums',
      () {
        final samples = [
          const BoxConstraints(
            minWidth: 30,
            maxWidth: 100,
            minHeight: 40,
            maxHeight: 200,
          ),
          BoxConstraints.tight(const Size(80, 80)),
          const BoxConstraints.expand(width: 50),
        ];

        for (final c in samples) {
          final loosened = c.loosen();
          expect(loosened.minWidth, 0.0);
          expect(loosened.minHeight, 0.0);
          expect(loosened.maxWidth, c.maxWidth);
          expect(loosened.maxHeight, c.maxHeight);
          expect(loosened.hasBoundedWidth, c.hasBoundedWidth);
          expect(loosened.hasBoundedHeight, c.hasBoundedHeight);
        }
      },
    );

    test(
      'property: isTight matches hasTightWidth and hasTightHeight conjunction',
      () {
        const tightBoth = BoxConstraints(
          minWidth: 50,
          maxWidth: 50,
          minHeight: 60,
          maxHeight: 60,
        );
        expect(tightBoth.hasTightWidth, isTrue);
        expect(tightBoth.hasTightHeight, isTrue);
        expect(tightBoth.isTight, isTrue);

        const tightWidthOnly = BoxConstraints(
          minWidth: 50,
          maxWidth: 50,
          minHeight: 0,
          maxHeight: 60,
        );
        expect(tightWidthOnly.hasTightWidth, isTrue);
        expect(tightWidthOnly.hasTightHeight, isFalse);
        expect(tightWidthOnly.isTight, isFalse);

        const tightHeightOnly = BoxConstraints(
          minWidth: 0,
          maxWidth: 50,
          minHeight: 60,
          maxHeight: 60,
        );
        expect(tightHeightOnly.hasTightWidth, isFalse);
        expect(tightHeightOnly.hasTightHeight, isTrue);
        expect(tightHeightOnly.isTight, isFalse);
      },
    );

    test(
      'property: deflate produces valid constraints without underflowing below zero',
      () {
        const c = BoxConstraints(
          minWidth: 20,
          maxWidth: 100,
          minHeight: 30,
          maxHeight: 150,
        );

        // Insets smaller than constraints
        final deflated1 = c.deflate(const EdgeInsets.all(5));
        expect(deflated1.minWidth, 10.0);
        expect(deflated1.maxWidth, 90.0);
        expect(deflated1.minHeight, 20.0);
        expect(deflated1.maxHeight, 140.0);

        // Insets larger than minWidth
        final deflated2 = c.deflate(const EdgeInsets.symmetric(horizontal: 15));
        expect(deflated2.minWidth, 0.0);
        expect(deflated2.maxWidth, 70.0);

        // Insets larger than maxWidth
        final deflated3 = c.deflate(const EdgeInsets.all(100));
        expect(deflated3.minWidth, 0.0);
        expect(deflated3.maxWidth, 0.0);
        expect(deflated3.minHeight, 0.0);
        expect(deflated3.maxHeight, 0.0);
        expect(deflated3.isTight, isTrue);
      },
    );
  });
}
