import 'package:natively/natively.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_widgets/natively_widgets.dart' as widgets;
import 'package:test/test.dart';

void main() {
  test(
    'both public libraries export the constructors and callback typedefs',
    () {
      const LayoutWidgetBuilder layout = _layout;
      const TransitionBuilder transition = _transition;
      const ValueWidgetBuilder<int?> value = _value;
      const source = _ConstantValue();

      expect(
        const LayoutBuilder(builder: layout),
        isA<widgets.LayoutBuilder>(),
      );
      expect(
        const ListenableBuilder(listenable: source, builder: transition),
        isA<widgets.ListenableBuilder>(),
      );
      expect(
        const ValueListenableBuilder(valueListenable: source, builder: value),
        isA<widgets.ValueListenableBuilder<int?>>(),
      );
    },
  );

  test(
    'ListenableBuilder changes subscriptions and retains its supplied child',
    () {
      final first = ChangeNotifier();
      final next = ChangeNotifier();
      final scheduler = DeterministicScheduler();
      var builds = 0;
      var childBuilds = 0;
      final child = _Child(() => childBuilds++);
      Widget builder(BuildContext context, Widget? reusable) {
        builds++;
        expect(reusable, same(child));
        return reusable!;
      }

      final element =
          ListenableBuilder(
              listenable: first,
              builder: builder,

              child: child,
            ).createElement()
            ..assignScheduler(scheduler)
            ..mount(null, null);

      expect(first.hasListeners, isTrue);
      expect(builds, 1);
      first.notifyListeners();
      first.notifyListeners();
      scheduler.flush();
      expect(builds, 2);
      expect(childBuilds, 1);

      element.update(
        ListenableBuilder(listenable: next, builder: builder, child: child),
      );
      expect(first.hasListeners, isFalse);
      expect(next.hasListeners, isTrue);
      first.notifyListeners();
      scheduler.flush();
      expect(builds, 3);

      next.notifyListeners();
      scheduler.flush();
      expect(builds, 4);
      expect(childBuilds, 1);

      element.deactivate();
      element.unmount();
      expect(next.hasListeners, isFalse);
      next.notifyListeners();
      expect(scheduler.hasScheduledWork, isFalse);
    },
  );

  test(
    'ValueListenableBuilder uses nullable, changed and replacement values',
    () {
      final first = ValueNotifier<int?>(null);
      final next = ValueNotifier<int?>(8);
      final scheduler = DeterministicScheduler();
      final values = <int?>[];
      var childBuilds = 0;
      final child = _Child(() => childBuilds++);
      Widget builder(BuildContext context, int? value, Widget? reusable) {
        values.add(value);
        expect(reusable, same(child));
        return reusable!;
      }

      final element =
          ValueListenableBuilder(
              valueListenable: first,
              builder: builder,

              child: child,
            ).createElement()
            ..assignScheduler(scheduler)
            ..mount(null, null);

      expect(values, [null]);
      first.value = 2;
      first.value = 5;
      scheduler.flush();
      expect(values, [null, 5]);

      element.update(
        ValueListenableBuilder(
          valueListenable: next,
          builder: builder,

          child: child,
        ),
      );
      expect(first.hasListeners, isFalse);
      expect(next.hasListeners, isTrue);
      expect(values, [null, 5, 8]);

      first.value = 12;
      next.value = null;
      scheduler.flush();
      expect(values, [null, 5, 8, null]);
      expect(childBuilds, 1);

      element.deactivate();
      element.unmount();
      expect(next.hasListeners, isFalse);
      next.value = 20;
      expect(scheduler.hasScheduledWork, isFalse);
    },
  );
}

class _ConstantValue implements ValueListenable<int?> {
  const _ConstantValue();

  @override
  int? get value => null;

  @override
  void addListener(void Function() listener) {}

  @override
  void removeListener(void Function() listener) {}
}

class _Child extends StatelessWidget {
  const _Child(this.onBuild);

  final void Function() onBuild;

  @override
  Widget build(BuildContext context) {
    onBuild();
    return const SizedBox.shrink();
  }
}

Widget _layout(BuildContext context, BoxConstraints constraints) =>
    const SizedBox.shrink();

Widget _transition(BuildContext context, Widget? child) =>
    child ?? const SizedBox.shrink();

Widget _value(BuildContext context, int? value, Widget? child) =>
    child ?? const SizedBox.shrink();
