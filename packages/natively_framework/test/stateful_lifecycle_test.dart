// Tests for StatefulWidget lifecycle ordering and update semantics in Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 baseline.

import 'package:natively_framework/natively_framework.dart';
import 'package:test/test.dart';

import 'test_fixtures.dart';

class _OtherWidget extends StatefulWidget {
  const _OtherWidget();

  @override
  State<_OtherWidget> createState() => _OtherState();
}

class _OtherState extends State<_OtherWidget> {
  @override
  Widget build(BuildContext context) => const TestLeafWidget();
}

class _WrongStateWidget extends StatefulWidget {
  const _WrongStateWidget();

  @override
  State createState() => _OtherState();
}

class _ReusableStateWidget extends StatefulWidget {
  const _ReusableStateWidget(this.sharedState);

  final _ReusableState sharedState;

  @override
  State<_ReusableStateWidget> createState() => sharedState;
}

class _ReusableState extends State<_ReusableStateWidget> {
  @override
  Widget build(BuildContext context) => const TestLeafWidget();
}

class _MissingSuperDisposeWidget extends StatefulWidget {
  const _MissingSuperDisposeWidget();

  @override
  State<_MissingSuperDisposeWidget> createState() =>
      _MissingSuperDisposeState();
}

class _MissingSuperDisposeState extends State<_MissingSuperDisposeWidget> {
  @override
  Widget build(BuildContext context) => const TestLeafWidget();

  @override
  void dispose() {
    // Deliberately omit super.dispose() to verify the framework invariant.
  }
}

void main() {
  group('StatefulWidget initial lifecycle', () {
    test(
      'lifecycle ordering: createState -> initState -> didChangeDependencies -> build',
      () {
        final recorder = LifecycleRecorder();
        final widget = LifecycleLoggingWidget(recorder: recorder, value: 100);

        final element = widget.createElement();
        expect(element, isA<StatefulElement>());
        expect(recorder.events, equals(['createState']));

        element.mount(null, null);

        expect(
          recorder.events,
          equals([
            'createState',
            'initState',
            'didChangeDependencies',
            'build(count=1, value=100)',
          ]),
        );

        expect(element.state.mounted, isTrue);
        expect(element.state.widget, equals(widget));
        expect(element.state.context, equals(element));
      },
    );

    test('createState must return State compatible with the widget type', () {
      expect(
        () => const _WrongStateWidget().createElement(),
        throwsA(isA<Error>()),
      );
    });

    test('createState must return a fresh State instance', () {
      final sharedState = _ReusableState();
      final first = _ReusableStateWidget(sharedState).createElement();
      expect(first.state, same(sharedState));

      expect(
        () => _ReusableStateWidget(sharedState).createElement(),
        throwsA(isA<Error>()),
      );
    });
  });

  group('StatefulWidget compatible updates', () {
    test(
      'preserves State identity, passes old widget to didUpdateWidget, and updates state.widget before build',
      () {
        final recorder = LifecycleRecorder();
        final widget1 = LifecycleLoggingWidget(recorder: recorder, value: 1);

        final element = widget1.createElement();
        element.mount(null, null);

        final initialState = element.state;
        recorder.clear();

        final widget2 = LifecycleLoggingWidget(recorder: recorder, value: 2);
        expect(Widget.canUpdate(widget1, widget2), isTrue);

        element.update(widget2);

        expect(identical(element.state, initialState), isTrue);
        expect(
          recorder.events,
          equals(['didUpdateWidget(1 -> 2)', 'build(count=2, value=2)']),
        );
        expect(element.state.widget, equals(widget2));
      },
    );

    test('initState is not called again on compatible update', () {
      final recorder = LifecycleRecorder();
      final widget1 = LifecycleLoggingWidget(recorder: recorder, value: 1);

      final element = widget1.createElement();
      element.mount(null, null);

      recorder.clear();
      final widget2 = LifecycleLoggingWidget(recorder: recorder, value: 2);
      element.update(widget2);

      expect(recorder.events.contains('initState'), isFalse);
    });
  });

  group('StatefulWidget deactivation and teardown', () {
    test(
      'BuildContext.mounted remains true while inactive and false after unmount',
      () {
        final recorder = LifecycleRecorder();
        final element = LifecycleLoggingWidget(
          recorder: recorder,
          value: 1,
        ).createElement();
        element.mount(null, null);

        final state = element.state;
        expect(state.mounted, isTrue);
        expect(state.context.mounted, isTrue);

        element.deactivate();

        expect(state.mounted, isTrue);
        expect(state.context.mounted, isTrue);

        element.unmount();

        expect(state.mounted, isFalse);
        expect(element.mounted, isFalse);
      },
    );

    test(
      'incompatible widget replacement disposes old State and creates new State',
      () {
        final recorder = LifecycleRecorder();
        final host = TestSingleChildWidget(
          child: LifecycleLoggingWidget(recorder: recorder, value: 1),
        );

        final hostElement = host.createElement();
        hostElement.mount(null, null);

        final oldStatefulElement = hostElement.child! as StatefulElement;
        final oldState = oldStatefulElement.state;
        expect(oldState.mounted, isTrue);

        recorder.clear();

        const newHost = TestSingleChildWidget(
          child: TestLeafWidget(value: 999),
        );
        hostElement.update(newHost);

        expect(recorder.events, contains('deactivate'));
        expect(recorder.events, contains('dispose'));
        expect(oldState.mounted, isFalse);
        expect(oldStatefulElement.mounted, isFalse);
        expect(() => oldState.context, throwsA(isA<Error>()));
      },
    );

    test('deactivate and dispose ordering on permanent removal', () {
      final recorder = LifecycleRecorder();
      final widget = LifecycleLoggingWidget(recorder: recorder, value: 5);
      final element = widget.createElement();
      element.mount(null, null);

      recorder.clear();
      element.deactivate();
      element.unmount();

      expect(recorder.events, equals(['deactivate', 'dispose']));
      expect(element.mounted, isFalse);
    });

    test('dispose override must call super.dispose()', () {
      final element = const _MissingSuperDisposeWidget().createElement();
      element.mount(null, null);
      element.deactivate();

      expect(() => element.unmount(), throwsA(isA<Error>()));
    });
  });
}
