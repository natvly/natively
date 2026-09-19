// Tests for MediaQuery and MediaQueryData granular invalidation.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_widgets/natively_widgets.dart';

import 'package:test/test.dart';

class SizeWatcher extends StatelessWidget {
  const SizeWatcher({super.key, required this.onBuild});

  final void Function(Size size) onBuild;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    onBuild(size);
    return const SizedBox();
  }
}

class PaddingWatcher extends StatelessWidget {
  const PaddingWatcher({super.key, required this.onBuild});

  final void Function(EdgeInsets padding) onBuild;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    onBuild(padding);
    return const SizedBox();
  }
}

class DPRWatcher extends StatelessWidget {
  const DPRWatcher({super.key, required this.onBuild});

  final void Function(double dpr) onBuild;

  @override
  Widget build(BuildContext context) {
    final dpr = MediaQuery.devicePixelRatioOf(context);
    onBuild(dpr);
    return const SizedBox();
  }
}

class TextScaleWatcher extends StatelessWidget {
  const TextScaleWatcher({super.key, required this.onBuild});

  final void Function(double scale) onBuild;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScaleFactorOf(context);
    onBuild(scale);
    return const SizedBox();
  }
}

class SystemGestureInsetsWatcher extends StatelessWidget {
  const SystemGestureInsetsWatcher({super.key, required this.onBuild});

  final void Function(EdgeInsets insets) onBuild;

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.systemGestureInsetsOf(context);
    onBuild(insets);
    return const SizedBox();
  }
}

class OrientationWatcher extends StatelessWidget {
  const OrientationWatcher({super.key, required this.onBuild});

  final void Function(Orientation orientation) onBuild;

  @override
  Widget build(BuildContext context) {
    final orientation = MediaQuery.orientationOf(context);
    onBuild(orientation);
    return const SizedBox();
  }
}

class UntargetedWatcher extends StatelessWidget {
  const UntargetedWatcher({super.key, required this.onBuild});

  final void Function(MediaQueryData data) onBuild;

  @override
  Widget build(BuildContext context) {
    final data = MediaQuery.of(context);
    onBuild(data);
    return const SizedBox();
  }
}

void main() {
  group('MediaQueryData', () {
    test('orientation is derived correctly from size', () {
      const portrait = MediaQueryData(size: Size(390, 844));
      expect(portrait.orientation, equals(Orientation.portrait));

      const landscape = MediaQueryData(size: Size(844, 390));
      expect(landscape.orientation, equals(Orientation.landscape));

      const square = MediaQueryData(size: Size(500, 500));
      expect(square.orientation, equals(Orientation.portrait));
    });

    test('copyWith updates specified fields', () {
      const initial = MediaQueryData(
        size: Size(100, 200),
        devicePixelRatio: 2.0,
        textScaleFactor: 1.1,
        padding: EdgeInsets.all(10),
        systemGestureInsets: EdgeInsets.only(left: 12, right: 12),
      );

      final updated = initial.copyWith(
        size: const Size(300, 400),
        devicePixelRatio: 3.0,
        textScaleFactor: 1.4,
      );

      expect(updated.size, equals(const Size(300, 400)));
      expect(updated.devicePixelRatio, equals(3.0));
      expect(updated.textScaleFactor, equals(1.4));
      expect(updated.padding, equals(const EdgeInsets.all(10)));
      expect(
        updated.systemGestureInsets,
        equals(const EdgeInsets.only(left: 12, right: 12)),
      );
    });

    test('removePadding clears padding and adjusts viewPadding', () {
      const data = MediaQueryData(
        padding: EdgeInsets.fromLTRB(10, 20, 30, 40),
        viewPadding: EdgeInsets.fromLTRB(15, 25, 35, 45),
      );

      final removed = data.removePadding(
        removeLeft: true,
        removeTop: true,
        removeRight: true,
        removeBottom: true,
      );

      expect(removed.padding, equals(EdgeInsets.zero));
      // viewPadding is adjusted by subtracting consumed padding
      expect(removed.viewPadding.left, equals(5)); // 15 - 10
      expect(removed.viewPadding.top, equals(5)); // 25 - 20
      expect(removed.viewPadding.right, equals(5)); // 35 - 30
      expect(removed.viewPadding.bottom, equals(5)); // 45 - 40

      // No-op case
      expect(identical(data.removePadding(), data), isTrue);
    });

    test('removeViewInsets clears viewInsets and adjusts viewPadding', () {
      const data = MediaQueryData(
        viewPadding: EdgeInsets.fromLTRB(10, 20, 30, 120),
        viewInsets: EdgeInsets.fromLTRB(0, 0, 0, 100),
      );

      final removed = data.removeViewInsets(removeBottom: true);

      expect(removed.viewInsets.bottom, equals(0));
      expect(removed.viewPadding.bottom, equals(20)); // 120 - 100
      expect(removed.viewPadding.top, equals(20)); // unchanged
    });

    test('removeViewPadding clears both viewPadding and padding', () {
      const data = MediaQueryData(
        padding: EdgeInsets.fromLTRB(10, 20, 30, 40),
        viewPadding: EdgeInsets.fromLTRB(15, 25, 35, 45),
      );

      final removed = data.removeViewPadding(
        removeTop: true,
        removeBottom: true,
      );

      expect(removed.viewPadding.top, equals(0));
      expect(removed.viewPadding.bottom, equals(0));
      expect(removed.padding.top, equals(0));
      expect(removed.padding.bottom, equals(0));
      expect(removed.viewPadding.left, equals(15));
      expect(removed.padding.left, equals(10));
    });

    test('equality and hashCode', () {
      const a = MediaQueryData(
        size: Size(100, 200),
        devicePixelRatio: 2.0,
        padding: EdgeInsets.all(8),
      );
      const b = MediaQueryData(
        size: Size(100, 200),
        devicePixelRatio: 2.0,
        padding: EdgeInsets.all(8),
      );
      const c = MediaQueryData(size: Size(100, 200), devicePixelRatio: 3.0);

      expect(a, equals(b));
      expect(a.hashCode, equals(b.hashCode));
      expect(a, isNot(equals(c)));
    });
  });

  group('MediaQuery granular dependency tracking', () {
    test(
      'changing padding rebuilds padding watcher but NOT size or dpr watcher',
      () {
        final scheduler = DeterministicScheduler();

        var sizeBuilds = 0;
        var paddingBuilds = 0;
        var dprBuilds = 0;
        var untargetedBuilds = 0;

        final child = Column(
          children: [
            SizeWatcher(onBuild: (_) => sizeBuilds++),
            PaddingWatcher(onBuild: (_) => paddingBuilds++),
            DPRWatcher(onBuild: (_) => dprBuilds++),
            UntargetedWatcher(onBuild: (_) => untargetedBuilds++),
          ],
        );

        const initialData = MediaQueryData(
          size: Size(400, 800),
          devicePixelRatio: 3.0,
          padding: EdgeInsets.only(top: 47),
        );

        final tree1 = MediaQuery(data: initialData, child: child);

        final element = tree1.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        expect(sizeBuilds, equals(1));
        expect(paddingBuilds, equals(1));
        expect(dprBuilds, equals(1));
        expect(untargetedBuilds, equals(1));

        // Update ONLY padding (e.g. keyboard appeared or dynamic safe area changed)
        final paddingChangedData = initialData.copyWith(
          padding: const EdgeInsets.only(top: 47, bottom: 34),
        );

        final tree2 = MediaQuery(data: paddingChangedData, child: child);
        element.update(tree2);
        scheduler.flush();

        // Only padding and untargeted watcher rebuilt! Size and DPR did NOT rebuild!
        expect(paddingBuilds, equals(2));
        expect(untargetedBuilds, equals(2));
        expect(sizeBuilds, equals(1));
        expect(dprBuilds, equals(1));
      },
    );

    test(
      'changing viewport size rebuilds size and orientation watcher, but NOT padding or dpr',
      () {
        final scheduler = DeterministicScheduler();

        var sizeBuilds = 0;
        var orientationBuilds = 0;
        var paddingBuilds = 0;
        var dprBuilds = 0;

        final child = Column(
          children: [
            SizeWatcher(onBuild: (_) => sizeBuilds++),
            OrientationWatcher(onBuild: (_) => orientationBuilds++),
            PaddingWatcher(onBuild: (_) => paddingBuilds++),
            DPRWatcher(onBuild: (_) => dprBuilds++),
          ],
        );

        const portraitData = MediaQueryData(
          size: Size(400, 800),
          devicePixelRatio: 2.0,
          padding: EdgeInsets.only(top: 40),
        );

        final tree1 = MediaQuery(data: portraitData, child: child);

        final element = tree1.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        expect(sizeBuilds, equals(1));
        expect(orientationBuilds, equals(1));
        expect(paddingBuilds, equals(1));
        expect(dprBuilds, equals(1));

        // Rotate to landscape: size changes (800, 400), orientation changes
        final landscapeData = portraitData.copyWith(size: const Size(800, 400));

        final tree2 = MediaQuery(data: landscapeData, child: child);
        element.update(tree2);
        scheduler.flush();

        expect(sizeBuilds, equals(2));
        expect(orientationBuilds, equals(2));
        expect(paddingBuilds, equals(1)); // Untouched!
        expect(dprBuilds, equals(1)); // Untouched!
      },
    );

    test(
      'text scale and system gesture changes notify only their subscribed consumers',
      () {
        final scheduler = DeterministicScheduler();

        var textScaleBuilds = 0;
        var gestureBuilds = 0;
        var sizeBuilds = 0;
        final observedScales = <double>[];
        final observedGestures = <EdgeInsets>[];

        final child = Column(
          children: [
            TextScaleWatcher(
              onBuild: (scale) {
                textScaleBuilds++;
                observedScales.add(scale);
              },
            ),
            SystemGestureInsetsWatcher(
              onBuild: (insets) {
                gestureBuilds++;
                observedGestures.add(insets);
              },
            ),
            SizeWatcher(onBuild: (_) => sizeBuilds++),
          ],
        );

        const initial = MediaQueryData(
          size: Size(400, 800),
          textScaleFactor: 1.0,
          systemGestureInsets: EdgeInsets.only(left: 8, right: 8),
        );
        final element = MediaQuery(data: initial, child: child).createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        element.update(
          MediaQuery(
            data: initial.copyWith(textScaleFactor: 1.3),
            child: child,
          ),
        );
        scheduler.flush();

        expect(textScaleBuilds, 2);
        expect(gestureBuilds, 1);
        expect(sizeBuilds, 1);
        expect(observedScales.last, 1.3);

        element.update(
          MediaQuery(
            data: initial.copyWith(
              textScaleFactor: 1.3,
              systemGestureInsets: const EdgeInsets.only(
                left: 16,
                right: 16,
                bottom: 24,
              ),
            ),
            child: child,
          ),
        );
        scheduler.flush();

        expect(textScaleBuilds, 2);
        expect(gestureBuilds, 2);
        expect(sizeBuilds, 1);
        expect(observedGestures.last.bottom, 24);
      },
    );
  });
}
