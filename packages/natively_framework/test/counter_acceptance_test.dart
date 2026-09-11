// Phase 1 Counter Acceptance Test.
//
// Demonstrates that a stateful counter widget can rebuild entirely in memory,
// preserving State identity, handling synchronous mutation with deferred rebuild,
// and operating with zero layout, native rendering, engine flush loops, or FFI.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:test/test.dart';

import 'test_fixtures.dart';

class CounterWidget extends StatefulWidget {
  const CounterWidget({super.key});

  @override
  State<CounterWidget> createState() => CounterState();
}

class CounterState extends State<CounterWidget> {
  int count = 0;
  int buildCount = 0;

  void increment() {
    setState(() {
      count++;
    });
  }

  @override
  Widget build(BuildContext context) {
    buildCount++;
    return TestLeafWidget(value: count);
  }
}

void main() {
  group('Phase 1 Milestone Acceptance: In-Memory Counter', () {
    test(
      'Stateful counter rebuilds entirely in memory with preserved State',
      () {
        final scheduler = DeterministicScheduler();

        const counterWidget = CounterWidget();
        final element = counterWidget.createElement();
        element.assignScheduler(scheduler);
        element.mount(null, null);

        final state = element.state as CounterState;
        expect(state.mounted, isTrue);
        expect(state.count, equals(0));
        expect(state.buildCount, equals(1));
        expect(element.dirty, isFalse);
        expect(element.child, isA<TestLeafElement>());
        expect((element.child as TestLeafElement).value, equals(0));

        final initialCounterState = state;

        state.increment();

        expect(state.count, equals(1));
        expect(state.buildCount, equals(1));
        expect(element.dirty, isTrue);
        expect(scheduler.hasScheduledWork, isTrue);

        state.increment();
        expect(state.count, equals(2));
        expect(scheduler.scheduledCount, equals(1));

        scheduler.flush();

        expect(state.buildCount, equals(2));
        expect(state.count, equals(2));
        expect(element.dirty, isFalse);
        expect(scheduler.hasScheduledWork, isFalse);
        expect((element.child as TestLeafElement).value, equals(2));
        expect(identical(element.state, initialCounterState), isTrue);
        expect(identical(state.context, element), isTrue);
      },
    );
  });
}
