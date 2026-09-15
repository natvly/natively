import 'package:natively_engine/src/dirty_queue.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:test/test.dart';

class _FakeElement extends Element {
  _FakeElement({int depth = 0, required Widget widget}) : super(widget) {
    _testDepth = depth;
  }

  int _testDepth = 0;

  @override
  int get depth => _testDepth;

  int rebuildCount = 0;
  void Function()? onRebuild;

  void simulateMount() {
    mount(null, null);
    performRebuild();
    rebuildCount = 0;
  }

  void simulateUnmount() {
    deactivate();
    unmount();
  }

  @override
  void performRebuild() {
    super.performRebuild();
    rebuildCount++;
    onRebuild?.call();
  }
}

class _TestWidget extends Widget {
  const _TestWidget();

  @override
  Element createElement() => throw UnimplementedError();
}

void main() {
  group('ProductionDirtyQueue', () {
    test('duplicate scheduling coalesces', () {
      final queue = ProductionDirtyQueue();
      final element = _FakeElement(widget: const _TestWidget());
      element.assignScheduler(queue);
      element.simulateMount();

      element.markNeedsBuild();
      // Directly call scheduler again to test duplicate handling
      queue.scheduleBuildFor(element);
      queue.scheduleBuildFor(element);

      expect(queue.scheduledCount, equals(1));
      queue.flush();
      expect(element.rebuildCount, equals(1));
      expect(queue.scheduledCount, equals(0));
    });

    test('shallower elements rebuild before deeper elements', () {
      final queue = ProductionDirtyQueue();
      final order = <int>[];

      final deep = _FakeElement(depth: 3, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount()
        ..onRebuild = () => order.add(3);

      final shallow = _FakeElement(depth: 1, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount()
        ..onRebuild = () => order.add(1);

      final middle = _FakeElement(depth: 2, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount()
        ..onRebuild = () => order.add(2);

      // Schedule out of order (deep first)
      deep.markNeedsBuild();
      middle.markNeedsBuild();
      shallow.markNeedsBuild();

      queue.flush();
      expect(order, equals([1, 2, 3]));
    });

    test('elements with equal depth preserve first-scheduled FIFO order', () {
      final queue = ProductionDirtyQueue();
      final order = <String>[];

      final first = _FakeElement(depth: 2, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount()
        ..onRebuild = () => order.add('first');

      final second = _FakeElement(depth: 2, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount()
        ..onRebuild = () => order.add('second');

      final third = _FakeElement(depth: 2, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount()
        ..onRebuild = () => order.add('third');

      first.markNeedsBuild();
      second.markNeedsBuild();
      third.markNeedsBuild();

      queue.flush();
      expect(order, equals(['first', 'second', 'third']));
    });

    test('element dirtied during flush is processed deterministically', () {
      final queue = ProductionDirtyQueue();
      final order = <String>[];

      late _FakeElement child;
      final parent = _FakeElement(depth: 1, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount();

      child = _FakeElement(depth: 2, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount()
        ..onRebuild = () => order.add('child');

      parent.onRebuild = () {
        order.add('parent');
        child.markNeedsBuild();
      };

      parent.markNeedsBuild();
      queue.flush();

      expect(order, equals(['parent', 'child']));
      expect(parent.rebuildCount, equals(1));
      expect(child.rebuildCount, equals(1));
    });

    test('elements unmounted before processing are skipped safely', () {
      final queue = ProductionDirtyQueue();
      final element = _FakeElement(widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount();

      element.markNeedsBuild();
      element.simulateUnmount();

      queue.flush();
      expect(element.rebuildCount, equals(0));
      expect(queue.hasScheduledWork, isFalse);
    });

    test('failed rebuild remains dirty and scheduled for retry', () {
      final queue = ProductionDirtyQueue();
      final element = _FakeElement(widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount();

      var shouldThrow = true;
      element.onRebuild = () {
        if (shouldThrow) {
          throw StateError('simulated rebuild failure');
        }
      };

      element.markNeedsBuild();
      expect(() => queue.flush(), throwsStateError);
      expect(element.dirty, isTrue);
      expect(queue.hasScheduledWork, isTrue);
      expect(queue.scheduledCount, 1);

      shouldThrow = false;
      final rebuilt = queue.flush();

      expect(rebuilt, 1);
      expect(element.dirty, isFalse);
      expect(queue.hasScheduledWork, isFalse);
    });

    test('reentrant flush throws StateError', () {
      final queue = ProductionDirtyQueue();
      final element = _FakeElement(widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount();

      element.onRebuild = () {
        queue.flush();
      };

      element.markNeedsBuild();
      expect(() => queue.flush(), throwsA(isA<StateError>()));
    });

    test('circular rebuild exceeding max rebuilds throws StateError', () {
      final queue = ProductionDirtyQueue();

      late _FakeElement elementA;
      late _FakeElement elementB;

      elementA = _FakeElement(depth: 1, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount()
        ..onRebuild = () {
          elementB.markNeedsBuild();
        };

      elementB = _FakeElement(depth: 2, widget: const _TestWidget())
        ..assignScheduler(queue)
        ..simulateMount()
        ..onRebuild = () {
          elementA.markNeedsBuild();
        };

      elementA.markNeedsBuild();
      expect(() => queue.flush(maxRebuilds: 10), throwsA(isA<StateError>()));
    });

    test(
      'large dirty set (1000 elements across varying depths) flushes deterministically',
      () {
        final queue = ProductionDirtyQueue();
        final rebuiltOrder = <int>[];
        final elements = <_FakeElement>[];

        // Create 1000 elements across depths 1 to 20
        for (var i = 0; i < 1000; i++) {
          final depth = (i % 20) + 1;
          final element =
              _FakeElement(depth: depth, widget: const _TestWidget())
                ..assignScheduler(queue)
                ..simulateMount()
                ..onRebuild = () => rebuiltOrder.add(depth);
          elements.add(element);
        }

        // Schedule in reverse/arbitrary order
        for (var i = elements.length - 1; i >= 0; i--) {
          elements[i].markNeedsBuild();
        }

        expect(queue.scheduledCount, equals(1000));
        queue.flush(maxRebuilds: 2000);
        expect(queue.scheduledCount, equals(0));
        expect(rebuiltOrder.length, equals(1000));

        // Invariant: every element at depth d must rebuild <= any element at depth d+1
        for (var i = 1; i < rebuiltOrder.length; i++) {
          expect(
            rebuiltOrder[i],
            greaterThanOrEqualTo(rebuiltOrder[i - 1]),
            reason: 'Shallower depth must rebuild before deeper depth',
          );
        }
      },
    );

    test(
      'large dirty set reparenting during flush preserves depth ordering',
      () {
        final queue = ProductionDirtyQueue();
        final rebuiltDepths = <int>[];

        late _FakeElement deepElement;
        final shallowElement =
            _FakeElement(depth: 1, widget: const _TestWidget())
              ..assignScheduler(queue)
              ..simulateMount();

        deepElement = _FakeElement(depth: 5, widget: const _TestWidget())
          ..assignScheduler(queue)
          ..simulateMount()
          ..onRebuild = () => rebuiltDepths.add(deepElement.depth);

        shallowElement.onRebuild = () {
          rebuiltDepths.add(shallowElement.depth);
          // Simulate framework-owned reparenting to a deeper depth.
          deepElement._testDepth = 10;
          queue.rescheduleForDepthChange(deepElement);
        };

        deepElement.markNeedsBuild();
        shallowElement.markNeedsBuild();

        queue.flush();
        expect(rebuiltDepths, equals([1, 10]));
      },
    );

    test(
      'queued element reparented to a shallower depth is re-bucketed immediately',
      () {
        final queue = ProductionDirtyQueue();
        final order = <String>[];

        final first = _FakeElement(depth: 1, widget: const _TestWidget())
          ..assignScheduler(queue)
          ..simulateMount()
          ..onRebuild = () => order.add('depth-1');

        final moved = _FakeElement(depth: 10, widget: const _TestWidget())
          ..assignScheduler(queue)
          ..simulateMount()
          ..onRebuild = () => order.add('moved-depth-2');

        final existingDepth3 =
            _FakeElement(depth: 3, widget: const _TestWidget())
              ..assignScheduler(queue)
              ..simulateMount()
              ..onRebuild = () => order.add('depth-3');

        first.markNeedsBuild();
        moved.markNeedsBuild();
        existingDepth3.markNeedsBuild();

        moved._testDepth = 2;
        queue.rescheduleForDepthChange(moved);

        queue.flush();
        expect(order, equals(['depth-1', 'moved-depth-2', 'depth-3']));
      },
    );
  });
}
