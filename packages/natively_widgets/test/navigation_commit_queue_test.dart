import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  test('application root rejects changing its native session identity', () {
    final root = const NativeControlRoot(
      navigationSessionEpoch: 7,
      child: SizedBox(),
    ).createElement();
    expect(root.navigationSessionEpoch, 7);
    expect(
      () => root.update(
        const NativeControlRoot(navigationSessionEpoch: 8, child: SizedBox()),
      ),
      throwsStateError,
    );
    expect(root.navigationSessionEpoch, 7);
    expect((root.widget as NativeControlRoot).navigationSessionEpoch, 7);
    expect(
      () => const NativeControlRoot(
        navigationSessionEpoch: 0,
        child: SizedBox(),
      ).createElement(),
      throwsArgumentError,
    );
  });
  const id = NavigationTransactionIdentity(1, 2, 3, 0);
  test('superseded metrics discard readiness and its success callback', () {
    final root = const NativeControlRoot(child: SizedBox()).createElement();
    var generation = 1;
    final successes = <int>[];
    final old = NavigationMutation(
      NativeNavigationCommand.contentReady(id, 4, 1),
    );
    final current = NavigationMutation(
      NativeNavigationCommand.contentReady(id, 4, 2),
    );
    root.queueMutation(
      old,
      isCurrent: () => generation == 1,
      onSuccess: () => successes.add(1),
    );
    generation = 2;
    root.queueMutation(
      current,
      isCurrent: () => generation == 2,
      onSuccess: () => successes.add(2),
    );
    expect(root.stagePendingMutations(), [current]);
    root.acknowledgePendingMutations();
    expect(successes, [2]);
  });

  test(
    'failed batches revalidate on retry without losing retained callbacks',
    () {
      final root = const NativeControlRoot(child: SizedBox()).createElement();
      var current = true;
      var failures = 0, obsoleteSuccess = 0, retainedSuccess = 0;
      final old = NavigationMutation(
        NativeNavigationCommand.contentReady(id, 4, 1),
      );
      final query = NavigationMutation(NativeNavigationCommand.query(id));
      root.queueMutation(
        old,
        isCurrent: () => current,
        onSuccess: () => obsoleteSuccess++,
        onFailure: () => failures++,
      );
      root.queueMutation(query, onSuccess: () => retainedSuccess++);
      expect(root.stagePendingMutations(), [old, query]);
      root.rollbackPendingMutations();
      expect(failures, 1);
      current = false;
      expect(root.stagePendingMutations(), [query]);
      root.acknowledgePendingMutations();
      expect(obsoleteSuccess, 0);
      expect(retainedSuccess, 1);
      expect(root.stagePendingMutations(), isEmpty);
    },
  );

  test('a staged batch remains stable until its outcome is acknowledged', () {
    final root = const NativeControlRoot(child: SizedBox()).createElement();
    var current = true;
    var successes = 0;
    final command = NavigationMutation(
      NativeNavigationCommand.contentReady(id, 4, 1),
    );
    root.queueMutation(
      command,
      isCurrent: () => current,
      onSuccess: () => successes++,
    );
    expect(root.stagePendingMutations(), [command]);
    current = false;
    final next = NavigationMutation(NativeNavigationCommand.query(id));
    root.queueMutation(next);
    expect(root.stagePendingMutations(), [command]);
    root.acknowledgePendingMutations();
    expect(successes, 1);
    expect(root.stagePendingMutations(), [next]);
  });
}
