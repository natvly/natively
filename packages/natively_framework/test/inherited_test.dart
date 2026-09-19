// Tests for InheritedWidget and InheritedModel dependency propagation.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:test/test.dart';

import 'test_fixtures.dart';

class NumberInheritedWidget extends InheritedWidget {
  const NumberInheritedWidget({
    super.key,
    required this.number,
    required super.child,
  });

  final int number;

  static NumberInheritedWidget? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<NumberInheritedWidget>();
  }

  @override
  bool updateShouldNotify(NumberInheritedWidget oldWidget) {
    return number != oldWidget.number;
  }
}

enum ModelAspect { size, color }

class TestInheritedModel extends InheritedModel<ModelAspect> {
  const TestInheritedModel({
    super.key,
    required this.width,
    required this.color,
    this.supportedAspects,
    required super.child,
  });

  final double width;
  final String color;
  final Set<ModelAspect>? supportedAspects;

  static TestInheritedModel? of(BuildContext context, [ModelAspect? aspect]) {
    return InheritedModel.inheritFrom<TestInheritedModel>(
      context,
      aspect: aspect,
    );
  }

  @override
  bool isSupportedAspect(Object aspect) =>
      supportedAspects == null || supportedAspects!.contains(aspect);

  @override
  bool updateShouldNotify(TestInheritedModel oldWidget) {
    return width != oldWidget.width || color != oldWidget.color;
  }

  @override
  bool updateShouldNotifyDependent(
    TestInheritedModel oldWidget,
    Set<ModelAspect> dependencies,
  ) {
    return (dependencies.contains(ModelAspect.size) &&
            width != oldWidget.width) ||
        (dependencies.contains(ModelAspect.color) && color != oldWidget.color);
  }
}

class DependentStatelessWidget extends StatelessWidget {
  const DependentStatelessWidget({super.key, required this.onBuild});

  final void Function(int? number) onBuild;

  @override
  Widget build(BuildContext context) {
    final inherited = NumberInheritedWidget.of(context);
    onBuild(inherited?.number);
    return const TestLeafWidget();
  }
}

class DependentStatefulWidget extends StatefulWidget {
  const DependentStatefulWidget({super.key, required this.recorder});

  final LifecycleRecorder recorder;

  @override
  State<DependentStatefulWidget> createState() =>
      _DependentStatefulWidgetState();
}

class _DependentStatefulWidgetState extends State<DependentStatefulWidget> {
  int? observedNumber;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    observedNumber = NumberInheritedWidget.of(context)?.number;
    widget.recorder.record('didChangeDependencies: $observedNumber');
  }

  @override
  Widget build(BuildContext context) {
    widget.recorder.record('build: $observedNumber');
    return const TestLeafWidget();
  }
}

class AspectWatcherWidget extends StatelessWidget {
  const AspectWatcherWidget({super.key, this.aspect, required this.onBuild});

  final ModelAspect? aspect;
  final void Function(TestInheritedModel? model) onBuild;

  @override
  Widget build(BuildContext context) {
    final model = TestInheritedModel.of(context, aspect);
    onBuild(model);
    return const TestLeafWidget();
  }
}

void main() {
  group('InheritedWidget', () {
    test(
      'dependOnInheritedWidgetOfExactType obtains ancestor and registers dependency',
      () {
        final scheduler = DeterministicScheduler();
        int? readNumber;
        final tree = NumberInheritedWidget(
          number: 42,
          child: DependentStatelessWidget(
            onBuild: (n) {
              readNumber = n;
            },
          ),
        );

        final element = tree.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        expect(readNumber, equals(42));
      },
    );

    test('updateShouldNotify: true marks dependent dirty and rebuilds', () {
      final scheduler = DeterministicScheduler();
      final builtValues = <int?>[];
      final childWidget = DependentStatelessWidget(onBuild: builtValues.add);

      final tree1 = NumberInheritedWidget(number: 1, child: childWidget);
      final element = tree1.createElement();
      element.assignScheduler(scheduler);
      element.mount(null, null);

      expect(builtValues, equals([1]));

      final tree2 = NumberInheritedWidget(number: 2, child: childWidget);
      element.update(tree2);
      scheduler.flush();

      expect(builtValues, equals([1, 2]));
    });

    test(
      'updateShouldNotify: false does not rebuild dependent if child widget identity matches',
      () {
        final scheduler = DeterministicScheduler();
        final builtValues = <int?>[];
        final childWidget = DependentStatelessWidget(onBuild: builtValues.add);

        final tree1 = NumberInheritedWidget(number: 10, child: childWidget);
        final element = tree1.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        expect(builtValues, equals([10]));

        final tree2 = NumberInheritedWidget(
          number: 10, // Unchanged
          child: childWidget,
        );
        element.update(tree2);
        scheduler.flush();

        // Child should NOT have rebuilt
        expect(builtValues, equals([10]));
      },
    );

    test(
      'StatefulWidget didChangeDependencies is called before build on update',
      () {
        final scheduler = DeterministicScheduler();
        final recorder = LifecycleRecorder();
        final realChild = DependentStatefulWidget(recorder: recorder);

        final tree1 = NumberInheritedWidget(number: 100, child: realChild);
        final element = tree1.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        expect(recorder.events, contains('didChangeDependencies: 100'));
        expect(recorder.events, contains('build: 100'));

        recorder.clear();

        final tree2 = NumberInheritedWidget(number: 200, child: realChild);
        element.update(tree2);
        scheduler.flush();

        expect(
          recorder.events,
          equals(['didChangeDependencies: 200', 'build: 200']),
        );
      },
    );

    test('deactivated element is removed from ancestor dependencies', () {
      final scheduler = DeterministicScheduler();
      final builtValues = <int?>[];
      final childWidget = DependentStatelessWidget(onBuild: builtValues.add);

      final tree1 = NumberInheritedWidget(
        number: 1,
        child: TestSingleChildWidget(child: childWidget),
      );
      final element = tree1.createElement();
      element.assignScheduler(scheduler);
      element.mount(null, null);

      expect(builtValues, equals([1]));

      // Replace child with leaf, deactivating the dependent
      const tree2 = NumberInheritedWidget(
        number: 2,
        child: TestSingleChildWidget(child: TestLeafWidget()),
      );
      element.update(tree2);
      scheduler.flush();

      // Dependent should not have been rebuilt when tree2 was mounted/updated
      expect(builtValues, equals([1]));
    });
  });

  group('InheritedModel aspect dependencies', () {
    test('notifies only dependents subscribed to the changed aspect', () {
      final scheduler = DeterministicScheduler();
      var sizeBuilds = 0;
      var colorBuilds = 0;
      var allBuilds = 0;

      final child = TestMultiChildWidget(
        children: [
          AspectWatcherWidget(
            aspect: ModelAspect.size,
            onBuild: (_) => sizeBuilds++,
          ),
          AspectWatcherWidget(
            aspect: ModelAspect.color,
            onBuild: (_) => colorBuilds++,
          ),
          AspectWatcherWidget(
            aspect: null, // watches all
            onBuild: (_) => allBuilds++,
          ),
        ],
      );

      final model1 = TestInheritedModel(width: 100, color: 'red', child: child);
      final element = model1.createElement();
      element.assignScheduler(scheduler);
      element.mount(null, null);

      expect(sizeBuilds, equals(1));
      expect(colorBuilds, equals(1));
      expect(allBuilds, equals(1));

      // 1. Update ONLY width (size)
      final model2 = TestInheritedModel(
        width: 200,
        color: 'red', // Unchanged
        child: child,
      );
      element.update(model2);
      scheduler.flush();

      // sizeBuilds and allBuilds increment; colorBuilds does NOT!
      expect(sizeBuilds, equals(2));
      expect(colorBuilds, equals(1));
      expect(allBuilds, equals(2));

      // 2. Update ONLY color
      final model3 = TestInheritedModel(
        width: 200, // Unchanged
        color: 'blue',
        child: child,
      );
      element.update(model3);
      scheduler.flush();

      // colorBuilds and allBuilds increment; sizeBuilds does NOT!
      expect(sizeBuilds, equals(2));
      expect(colorBuilds, equals(2));
      expect(allBuilds, equals(3));
    });

    test(
      'walks past a nearer model that does not support the requested aspect',
      () {
        final scheduler = DeterministicScheduler();
        final observedWidths = <double?>[];
        final watcher = AspectWatcherWidget(
          aspect: ModelAspect.size,
          onBuild: (model) => observedWidths.add(model?.width),
        );

        TestInheritedModel tree(double outerWidth) => TestInheritedModel(
          width: outerWidth,
          color: 'outer',
          child: TestInheritedModel(
            width: 999,
            color: 'inner',
            supportedAspects: const {ModelAspect.color},
            child: watcher,
          ),
        );

        final element = tree(100).createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        // The nearer model deliberately does not provide the size aspect, so the
        // lookup must resolve to the outer model and register a dependency there.
        expect(observedWidths, equals([100]));

        element.update(tree(150));
        scheduler.flush();
        expect(observedWidths, equals([100, 150]));
      },
    );
  });
}
