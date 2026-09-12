// Tests for multi-child keyed reconciliation and identity preservation in Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:test/test.dart';

import 'test_fixtures.dart';

void main() {
  group('Keyed child movement & reconciliation', () {
    test(
      'reordering keyed StatefulElements preserves Element and State identities without calling dispose',
      () {
        final recorderA = LifecycleRecorder();
        final recorderB = LifecycleRecorder();

        final childA = LifecycleLoggingWidget(
          key: const ValueKey<int>(1),
          recorder: recorderA,
          value: 10,
        );
        final childB = LifecycleLoggingWidget(
          key: const ValueKey<int>(2),
          recorder: recorderB,
          value: 20,
        );

        final host = TestMultiChildWidget(children: [childA, childB]);
        final hostElement = host.createElement() as TestMultiChildElement;
        hostElement.mount(null, null);

        final elementA = hostElement.children[0] as StatefulElement;
        final elementB = hostElement.children[1] as StatefulElement;
        final stateA = elementA.state;
        final stateB = elementB.state;

        recorderA.clear();
        recorderB.clear();

        final updatedChildA = LifecycleLoggingWidget(
          key: const ValueKey<int>(1),
          recorder: recorderA,
          value: 11,
        );
        final updatedChildB = LifecycleLoggingWidget(
          key: const ValueKey<int>(2),
          recorder: recorderB,
          value: 21,
        );

        hostElement.update(
          TestMultiChildWidget(children: [updatedChildB, updatedChildA]),
        );

        final newElementB = hostElement.children[0] as StatefulElement;
        final newElementA = hostElement.children[1] as StatefulElement;

        expect(identical(newElementA, elementA), isTrue);
        expect(identical(newElementB, elementB), isTrue);
        expect(identical(newElementA.state, stateA), isTrue);
        expect(identical(newElementB.state, stateB), isTrue);
        expect(recorderA.events.contains('dispose'), isFalse);
        expect(recorderB.events.contains('dispose'), isFalse);
        expect(recorderA.events, contains('didUpdateWidget(10 -> 11)'));
        expect(recorderB.events, contains('didUpdateWidget(20 -> 21)'));
      },
    );

    test('removing a keyed child preserves the surviving keyed child', () {
      final recorderA = LifecycleRecorder();
      final recorderB = LifecycleRecorder();

      final childA = LifecycleLoggingWidget(
        key: const ValueKey<int>(1),
        recorder: recorderA,
        value: 1,
      );
      final childB = LifecycleLoggingWidget(
        key: const ValueKey<int>(2),
        recorder: recorderB,
        value: 2,
      );

      final hostElement =
          TestMultiChildWidget(children: [childA, childB]).createElement()
              as TestMultiChildElement;
      hostElement.mount(null, null);

      final elementA = hostElement.children[0];
      final elementB = hostElement.children[1] as StatefulElement;
      final stateB = elementB.state;
      recorderB.clear();

      hostElement.update(TestMultiChildWidget(children: [childA]));

      expect(hostElement.children, hasLength(1));
      expect(identical(hostElement.children[0], elementA), isTrue);
      expect(recorderB.events, contains('deactivate'));
      expect(recorderB.events, contains('dispose'));
      expect(stateB.mounted, isFalse);
      expect(elementB.mounted, isFalse);
    });

    test('introducing a newly keyed child inflates and mounts a new State', () {
      final recorderA = LifecycleRecorder();
      final recorderC = LifecycleRecorder();

      final childA = LifecycleLoggingWidget(
        key: const ValueKey<int>(1),
        recorder: recorderA,
        value: 1,
      );

      final hostElement =
          TestMultiChildWidget(children: [childA]).createElement()
              as TestMultiChildElement;
      hostElement.mount(null, null);

      final childC = LifecycleLoggingWidget(
        key: const ValueKey<int>(3),
        recorder: recorderC,
        value: 3,
      );
      hostElement.update(TestMultiChildWidget(children: [childA, childC]));

      expect(hostElement.children, hasLength(2));
      final elementC = hostElement.children[1] as StatefulElement;
      expect(elementC.state.mounted, isTrue);
      expect(
        recorderC.events,
        equals([
          'createState',
          'initState',
          'didChangeDependencies',
          'build(count=1, value=3)',
        ]),
      );
    });

    test(
      'common suffix is preserved and updated after incompatible prefix',
      () {
        final recorderB = LifecycleRecorder();
        final recorderC = LifecycleRecorder();

        final oldB = LifecycleLoggingWidget(
          key: const ValueKey<String>('b'),
          recorder: recorderB,
          value: 2,
        );
        final oldC = LifecycleLoggingWidget(
          key: const ValueKey<String>('c'),
          recorder: recorderC,
          value: 3,
        );

        final hostElement =
            TestMultiChildWidget(
                  children: [const TestLeafWidget(value: 1), oldB, oldC],
                ).createElement()
                as TestMultiChildElement;
        hostElement.mount(null, null);

        final elementB = hostElement.children[1];
        final elementC = hostElement.children[2];

        final newB = LifecycleLoggingWidget(
          key: const ValueKey<String>('b'),
          recorder: recorderB,
          value: 20,
        );
        final newC = LifecycleLoggingWidget(
          key: const ValueKey<String>('c'),
          recorder: recorderC,
          value: 30,
        );

        hostElement.update(
          TestMultiChildWidget(
            children: [
              const TestSingleChildWidget(child: TestLeafWidget(value: 99)),
              newB,
              newC,
            ],
          ),
        );

        expect(identical(hostElement.children[1], elementB), isTrue);
        expect(identical(hostElement.children[2], elementC), isTrue);
        expect(
          (hostElement.children[1] as StatefulElement).state.widget,
          same(newB),
        );
        expect(
          (hostElement.children[2] as StatefulElement).state.widget,
          same(newC),
        );
      },
    );

    test('common suffix is preserved for [A, B] -> [X, B]', () {
      final recorderB = LifecycleRecorder();
      final oldB = LifecycleLoggingWidget(
        key: const ValueKey<String>('b'),
        recorder: recorderB,
        value: 1,
      );

      final hostElement =
          TestMultiChildWidget(
                children: [const TestLeafWidget(value: 1), oldB],
              ).createElement()
              as TestMultiChildElement;
      hostElement.mount(null, null);

      final elementB = hostElement.children[1];
      final newB = LifecycleLoggingWidget(
        key: const ValueKey<String>('b'),
        recorder: recorderB,
        value: 2,
      );

      hostElement.update(
        TestMultiChildWidget(
          children: [
            const TestSingleChildWidget(child: TestLeafWidget(value: 10)),
            newB,
          ],
        ),
      );

      expect(identical(hostElement.children[1], elementB), isTrue);
      expect(
        (hostElement.children[1] as StatefulElement).state.widget,
        same(newB),
      );
    });

    test(
      'a keyed child with an incompatible widget type is replaced and disposed',
      () {
        final recorderA = LifecycleRecorder();
        final oldChild = LifecycleLoggingWidget(
          key: const ValueKey<String>('shared-key'),
          recorder: recorderA,
          value: 1,
        );
        final preservedChild = const TestLeafWidget(
          key: ValueKey<String>('preserved-key'),
          value: 2,
        );

        final hostElement =
            TestMultiChildWidget(
                  children: [oldChild, preservedChild],
                ).createElement()
                as TestMultiChildElement;
        hostElement.mount(null, null);

        final oldElement = hostElement.children[0] as StatefulElement;
        final oldState = oldElement.state;
        final preservedElement = hostElement.children[1];
        recorderA.clear();

        const replacement = TestLeafWidget(
          key: ValueKey<String>('shared-key'),
          value: 3,
        );
        hostElement.update(
          const TestMultiChildWidget(
            children: [
              replacement,
              TestLeafWidget(key: ValueKey<String>('preserved-key'), value: 4),
            ],
          ),
        );

        final replacementElement = hostElement.children[0];

        expect(replacementElement, isNot(same(oldElement)));
        expect(replacementElement, isA<TestLeafElement>());
        expect(replacementElement.widget, isA<TestLeafWidget>());
        expect(
          replacementElement.widget.key,
          equals(const ValueKey<String>('shared-key')),
        );
        expect((replacementElement.widget as TestLeafWidget).value, equals(3));

        expect(oldState.mounted, isFalse);
        expect(oldElement.mounted, isFalse);
        expect(recorderA.events, equals(['deactivate', 'dispose']));
        expect(identical(hostElement.children[1], preservedElement), isTrue);
        expect(
          (hostElement.children[1].widget as TestLeafWidget).value,
          equals(4),
        );
      },
    );

    test('duplicate sibling keys are rejected on initial mount', () {
      final recorder = LifecycleRecorder();
      final duplicateA = LifecycleLoggingWidget(
        key: const ValueKey<int>(1),
        recorder: recorder,
      );
      final duplicateB = LifecycleLoggingWidget(
        key: const ValueKey<int>(1),
        recorder: recorder,
      );

      final element = TestMultiChildWidget(
        children: [duplicateA, duplicateB],
      ).createElement();

      expect(() => element.mount(null, null), throwsA(isA<Error>()));
    });

    test('duplicate sibling keys are rejected on update', () {
      final recorder = LifecycleRecorder();
      final first = LifecycleLoggingWidget(
        key: const ValueKey<int>(1),
        recorder: recorder,
      );
      final second = LifecycleLoggingWidget(
        key: const ValueKey<int>(2),
        recorder: recorder,
      );

      final hostElement =
          TestMultiChildWidget(children: [first, second]).createElement()
              as TestMultiChildElement;
      hostElement.mount(null, null);

      final duplicate = LifecycleLoggingWidget(
        key: const ValueKey<int>(1),
        recorder: recorder,
      );

      expect(
        () => hostElement.update(
          TestMultiChildWidget(children: [first, duplicate]),
        ),
        throwsA(isA<Error>()),
      );
    });
  });
}
