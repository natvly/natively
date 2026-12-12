// Tests for DeterministicScheduler rebuild order and safety in Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:test/test.dart';

import 'test_fixtures.dart';

class OrderLoggingWidget extends StatefulWidget {
  const OrderLoggingWidget({
    super.key,
    required this.id,
    required this.orderLog,
    this.child,
    this.onBuild,
  });

  final String id;
  final List<String> orderLog;
  final Widget? child;
  final void Function()? onBuild;

  @override
  State<OrderLoggingWidget> createState() => _OrderLoggingState();
}

class _OrderLoggingState extends State<OrderLoggingWidget> {
  void triggerRebuild() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    widget.orderLog.add(widget.id);
    widget.onBuild?.call();
    return widget.child ?? const TestLeafWidget();
  }
}

class _MarkDirtyDuringBuildWidget extends StatefulWidget {
  const _MarkDirtyDuringBuildWidget({required this.buildLog});

  final List<int> buildLog;

  @override
  State<_MarkDirtyDuringBuildWidget> createState() =>
      _MarkDirtyDuringBuildState();
}

class _MarkDirtyDuringBuildState extends State<_MarkDirtyDuringBuildWidget> {
  int buildCount = 0;
  bool markDuringBuild = false;

  void trigger() {
    setState(() {
      markDuringBuild = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    buildCount++;
    widget.buildLog.add(buildCount);
    if (markDuringBuild) {
      (context as Element).markNeedsBuild();
      markDuringBuild = false;
    }
    return const TestLeafWidget();
  }
}

void main() {
  test('layout scope restores guards after configuration failure', () {
    final scheduler = DeterministicScheduler();
    final root =
        const TestSingleChildWidget(child: TestLeafWidget()).createElement()
          ..assignScheduler(scheduler)
          ..mount(null, null);
    final child = root.child!;
    child.rebuild();
    expect(
      () => scheduler.runLayoutConfiguration(root, () {
        child.markNeedsBuild();
        throw StateError('configuration');
      }),
      throwsStateError,
    );
    expect(scheduler.isFlushing, isFalse);
    scheduler.flush();
    scheduler.runLayoutConfiguration(root, () {});
    expect(scheduler.hasScheduledWork, isFalse);
  });

  test('ordinary drain and sequential layout scopes share allowance', () {
    final scheduler = DeterministicScheduler();
    final root =
        const TestSingleChildWidget(child: TestLeafWidget()).createElement()
          ..assignScheduler(scheduler)
          ..mount(null, null);
    final child = root.child!;
    child.rebuild();
    scheduler.beginTransaction(maxRebuilds: 2);
    child.markNeedsBuild();
    scheduler.flush();
    scheduler.runLayoutConfiguration(root, child.markNeedsBuild);
    expect(
      () => scheduler.runLayoutConfiguration(root, child.markNeedsBuild),
      throwsStateError,
    );
    expect(scheduler.scheduledCount, 1);
    scheduler.endTransaction();
    scheduler.flush();
    expect(scheduler.hasScheduledWork, isFalse);
  });
  group('DeterministicScheduler rebuild ordering', () {
    test('shallowest elements rebuild before deeper elements', () {
      final scheduler = DeterministicScheduler();
      final orderLog = <String>[];

      final leaf = OrderLoggingWidget(id: 'leaf', orderLog: orderLog);
      final middle = OrderLoggingWidget(
        id: 'middle',
        orderLog: orderLog,
        child: leaf,
      );
      final root = OrderLoggingWidget(
        id: 'root',
        orderLog: orderLog,
        child: middle,
      );

      final rootElement = root.createElement();
      rootElement.assignScheduler(scheduler);
      rootElement.mount(null, null);

      expect(rootElement.depth, equals(1));
      final middleElement = rootElement.child! as StatefulElement;
      expect(middleElement.depth, equals(2));
      final leafElement = middleElement.child! as StatefulElement;
      expect(leafElement.depth, equals(3));

      orderLog.clear();

      (leafElement.state as _OrderLoggingState).triggerRebuild();
      (middleElement.state as _OrderLoggingState).triggerRebuild();

      scheduler.flush();

      expect(orderLog.first, equals('middle'));
      expect(scheduler.hasScheduledWork, isFalse);
    });

    test('same-depth elements rebuild in first-scheduled order', () {
      final scheduler = DeterministicScheduler();
      final orderLog = <String>[];

      final hostElement =
          TestMultiChildWidget(
                children: [
                  OrderLoggingWidget(id: 'A', orderLog: orderLog),
                  OrderLoggingWidget(id: 'B', orderLog: orderLog),
                ],
              ).createElement()
              as TestMultiChildElement;
      hostElement.assignScheduler(scheduler);
      hostElement.mount(null, null);

      final elementA = hostElement.children[0] as StatefulElement;
      final elementB = hostElement.children[1] as StatefulElement;
      orderLog.clear();

      (elementB.state as _OrderLoggingState).triggerRebuild();
      (elementA.state as _OrderLoggingState).triggerRebuild();

      scheduler.flush();

      expect(orderLog, equals(['B', 'A']));
    });

    test('no duplicate entries when setState is called repeatedly', () {
      final scheduler = DeterministicScheduler();
      final orderLog = <String>[];

      final widget = OrderLoggingWidget(id: 'node', orderLog: orderLog);
      final element = widget.createElement();
      element.assignScheduler(scheduler);
      element.mount(null, null);

      orderLog.clear();
      final state = element.state as _OrderLoggingState;

      for (var i = 0; i < 5; i++) {
        state.triggerRebuild();
      }

      expect(scheduler.scheduledCount, equals(1));
      scheduler.flush();

      expect(orderLog, equals(['node']));
      expect(scheduler.scheduledCount, equals(0));
    });

    test(
      'an element dirtied during another rebuild runs in the same flush',
      () {
        final scheduler = DeterministicScheduler();
        final orderLog = <String>[];
        var triggerSibling = false;
        late _OrderLoggingState stateB;

        final widgetA = OrderLoggingWidget(
          id: 'A',
          orderLog: orderLog,
          onBuild: () {
            if (triggerSibling) {
              stateB.triggerRebuild();
            }
          },
        );
        final widgetB = OrderLoggingWidget(id: 'B', orderLog: orderLog);

        final hostElement =
            TestMultiChildWidget(children: [widgetA, widgetB]).createElement()
                as TestMultiChildElement;
        hostElement.assignScheduler(scheduler);
        hostElement.mount(null, null);

        final elementA = hostElement.children[0] as StatefulElement;
        final elementB = hostElement.children[1] as StatefulElement;
        stateB = elementB.state as _OrderLoggingState;
        orderLog.clear();

        triggerSibling = true;
        (elementA.state as _OrderLoggingState).triggerRebuild();
        scheduler.flush();

        expect(orderLog, equals(['A', 'B']));
        expect(scheduler.hasScheduledWork, isFalse);
      },
    );

    test(
      'markNeedsBuild during build does not schedule a redundant rebuild',
      () {
        final scheduler = DeterministicScheduler();
        final buildLog = <int>[];
        final element = _MarkDirtyDuringBuildWidget(
          buildLog: buildLog,
        ).createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        final state = element.state as _MarkDirtyDuringBuildState;
        expect(buildLog, equals([1]));

        state.trigger();
        expect(scheduler.scheduledCount, equals(1));

        scheduler.flush();

        expect(buildLog, equals([1, 2]));
        expect(element.dirty, isFalse);
        expect(scheduler.hasScheduledWork, isFalse);
      },
    );

    test('elements unmounted during an ancestor rebuild do not rebuild', () {
      final scheduler = DeterministicScheduler();
      final orderLog = <String>[];

      var includeChild = true;
      late void Function(void Function()) parentSetState;

      final childWidget = OrderLoggingWidget(id: 'child', orderLog: orderLog);

      final parentWidget = _DynamicChildWidget(
        onInit: (setStateFn) {
          parentSetState = setStateFn;
        },
        builder: (context) {
          orderLog.add('parent');
          return includeChild ? childWidget : const TestLeafWidget();
        },
      );

      final parentElement = parentWidget.createElement();
      parentElement.assignScheduler(scheduler);
      parentElement.mount(null, null);

      final childElement = parentElement.child! as StatefulElement;
      orderLog.clear();

      (childElement.state as _OrderLoggingState).triggerRebuild();
      parentSetState(() {
        includeChild = false;
      });

      expect(scheduler.scheduledCount, equals(2));
      scheduler.flush();

      expect(orderLog, equals(['parent']));
      expect(childElement.mounted, isFalse);
    });

    test(
      'an element reactivated after its queued work is skipped rebuilds once',
      () {
        final scheduler = DeterministicScheduler();
        final orderLog = <String>[];
        final element = OrderLoggingWidget(
          id: 'node',
          orderLog: orderLog,
        ).createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);
        final state = element.state as _OrderLoggingState;
        orderLog.clear();

        state.triggerRebuild();
        expect(scheduler.scheduledCount, equals(1));

        element.deactivate();
        scheduler.flush();

        expect(element.dirty, isTrue);
        expect(scheduler.hasScheduledWork, isFalse);

        element.activate();

        expect(scheduler.scheduledCount, equals(1));
        scheduler.flush();

        expect(orderLog, equals(['node']));
        expect(element.dirty, isFalse);
        expect(scheduler.hasScheduledWork, isFalse);
      },
    );
  });
}

class _DynamicChildWidget extends StatefulWidget {
  const _DynamicChildWidget({required this.onInit, required this.builder});

  final void Function(void Function(void Function()) setStateFn) onInit;
  final Widget Function(BuildContext context) builder;

  @override
  State<_DynamicChildWidget> createState() => _DynamicChildState();
}

class _DynamicChildState extends State<_DynamicChildWidget> {
  @override
  void initState() {
    super.initState();
    widget.onInit(setState);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
