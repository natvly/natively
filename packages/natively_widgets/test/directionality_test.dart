// Tests for Directionality ambient propagation.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class DirectionWatcher extends StatelessWidget {
  const DirectionWatcher({super.key, required this.onBuild});

  final void Function(TextDirection direction) onBuild;

  @override
  Widget build(BuildContext context) {
    final direction = Directionality.of(context);
    onBuild(direction);
    return const SizedBox();
  }
}

class IndependentWidget extends StatelessWidget {
  const IndependentWidget({super.key, required this.onBuild});

  final void Function() onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild();
    return const SizedBox();
  }
}

void main() {
  group('Directionality', () {
    test('provides ambient TextDirection to descendants', () {
      TextDirection? observed;

      final tree = Directionality(
        textDirection: TextDirection.rtl,
        child: DirectionWatcher(onBuild: (d) => observed = d),
      );

      final element = tree.createElement();
      element.mount(null, null);

      expect(observed, equals(TextDirection.rtl));
    });

    test('missing Directionality throws descriptive assertion error', () {
      final tree = DirectionWatcher(onBuild: (_) {});
      final element = tree.createElement();

      expect(() => element.mount(null, null), throwsA(isA<AssertionError>()));
    });

    test('dynamic update rebuilds dependent consumers', () {
      final scheduler = DeterministicScheduler();
      var directionBuilds = 0;
      var independentBuilds = 0;
      TextDirection? latestDirection;

      final child = Column(
        children: [
          DirectionWatcher(
            onBuild: (d) {
              directionBuilds++;
              latestDirection = d;
            },
          ),
          IndependentWidget(onBuild: () => independentBuilds++),
        ],
      );

      final tree1 = Directionality(
        textDirection: TextDirection.ltr,
        child: child,
      );

      final element = tree1.createElement();
      element.assignScheduler(scheduler);
      element.mount(null, null);

      expect(directionBuilds, equals(1));
      expect(independentBuilds, equals(1));
      expect(latestDirection, equals(TextDirection.ltr));

      // Switch to RTL
      final tree2 = Directionality(
        textDirection: TextDirection.rtl,
        child: child,
      );
      element.update(tree2);
      scheduler.flush();

      expect(directionBuilds, equals(2));
      expect(latestDirection, equals(TextDirection.rtl));
      // Independent widget was not rebuilt by inherited dependency
      expect(independentBuilds, equals(1));
    });
  });
}
