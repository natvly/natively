// Tests for State.setState invalidation and error semantics in Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:test/test.dart';

import 'test_fixtures.dart';

class SetStateTestWidget extends StatefulWidget {
  const SetStateTestWidget({super.key});

  @override
  State<SetStateTestWidget> createState() => SetStateTestState();
}

class SetStateTestState extends State<SetStateTestWidget> {
  int counter = 0;
  int buildCount = 0;

  void increment() {
    setState(() {
      counter++;
    });
  }

  @override
  Widget build(BuildContext context) {
    buildCount++;
    return TestLeafWidget(value: counter);
  }
}

class ConstructorSetStateWidget extends StatefulWidget {
  const ConstructorSetStateWidget({super.key});

  @override
  State<ConstructorSetStateWidget> createState() => _ConstructorSetStateState();
}

class _ConstructorSetStateState extends State<ConstructorSetStateWidget> {
  _ConstructorSetStateState() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => const TestLeafWidget();
}

void main() {
  group('State.setState semantics', () {
    test('callback executes synchronously before scheduling rebuild', () {
      final scheduler = DeterministicScheduler();
      const widget = SetStateTestWidget();
      final element = widget.createElement();
      element.assignScheduler(scheduler);
      element.mount(null, null);

      final state = element.state as SetStateTestState;
      expect(state.counter, equals(0));
      expect(state.buildCount, equals(1));
      expect(element.dirty, isFalse);

      state.increment();
      expect(state.counter, equals(1));
      expect(state.buildCount, equals(1));
      expect(element.dirty, isTrue);
      expect(scheduler.hasScheduledWork, isTrue);

      scheduler.flush();
      expect(state.buildCount, equals(2));
      expect(element.dirty, isFalse);
      expect(scheduler.hasScheduledWork, isFalse);
    });

    test('multiple setState calls coalesce into a single rebuild pass', () {
      final scheduler = DeterministicScheduler();
      const widget = SetStateTestWidget();
      final element = widget.createElement();
      element.assignScheduler(scheduler);
      element.mount(null, null);

      final state = element.state as SetStateTestState;
      state.increment();
      state.increment();
      state.increment();

      expect(state.counter, equals(3));
      expect(state.buildCount, equals(1));
      expect(scheduler.scheduledCount, equals(1));

      scheduler.flush();
      expect(state.buildCount, equals(2));
      expect(state.counter, equals(3));
      expect(scheduler.hasScheduledWork, isFalse);
    });

    test('setState called after dispose throws an error', () {
      const widget = SetStateTestWidget();
      final element = widget.createElement();
      element.mount(null, null);

      final state = element.state as SetStateTestState;
      element.deactivate();
      element.unmount();

      expect(state.mounted, isFalse);
      expect(() => state.setState(() {}), throwsA(isA<Error>()));
    });

    test('setState called in State constructor throws an error', () {
      expect(
        () => const ConstructorSetStateWidget().createState(),
        throwsA(isA<Error>()),
      );
    });

    test('setState callback returning a Future throws an error', () {
      const widget = SetStateTestWidget();
      final element = widget.createElement();
      element.mount(null, null);

      final state = element.state as SetStateTestState;
      expect(() => state.setState(() async {}), throwsA(isA<Error>()));
    });
  });
}
