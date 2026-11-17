import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';
import 'package:natively_widgets/src/navigation/transaction_commit.dart';
import 'package:test/test.dart';

void main() {
  late NativeControlRootElement root;
  late NavigationTransactions nav;
  late NavigationTransactionCommit binding;
  final disposed = <int>[];
  setUp(() {
    disposed.clear();
    root = const NativeControlRoot(child: SizedBox()).createElement();
    nav = NavigationTransactions(
      epoch: 7,
      navigatorId: 11,
      prepare: (tx) {
        binding = NavigationTransactionCommit(root, nav, tx);
        binding.prepare((entry) => 100 + entry.presentationId);
      },
      acknowledge: (_) => binding.acknowledge(),
      dispose: (entry) => disposed.add(entry.lifetimeId),
      diagnostic: (_) {},
    );
  });
  Future<void> pump() => Future<void>.delayed(Duration.zero);
  Future<NavigationTransaction> stage() async {
    nav.push(
      const NavigationRouteSpec<void>(
        key: ValueKey('home'),
        compatibility: String,
        presentation: NavigationPresentation.page,
      ),
    );
    await pump();
    return nav.active!;
  }

  List<NativeNavigationCommand> commands() => root
      .stagePendingMutations()
      .cast<NavigationMutation>()
      .map((mutation) => mutation.command)
      .toList();
  void measure(NavigationTransaction tx, int generation) {
    expect(
      nav.measured(
        tx.identity,
        1,
        generation,
        MediaQueryData(size: Size(300 + generation.toDouble(), 480)),
      ),
      isTrue,
    );
  }

  test('iOS provisional geometry cannot publish ready or begin', () async {
    root.updateMeasurementContext(
      const ConfiguredButtonMeasurementContext(
        platform: 1,
        mappingVersion: 3,
        metricContextSerial: 1,
        density: 3,
        locale: 'en',
        resourceIdentity: 'fixture',
      ),
    );
    final tx = await stage();
    expect(commands().single.action, NativeNavigationAction.prepare);
    root.acknowledgePendingMutations();
    measure(tx, 1);
    binding.contentReady(1, 1);
    expect(commands(), isEmpty);
    expect(tx.isContentReady, isFalse);

    measure(tx, 2);
    binding.contentReady(1, 1);
    expect(commands(), isEmpty);
    binding.contentReady(1, 2);
    expect(commands(), [
      NativeNavigationCommand.contentReady(tx.identity, 1, 2),
      NativeNavigationCommand.begin(tx.identity),
    ]);
    root.acknowledgePendingMutations();
    binding.contentReady(1, 2);
    expect(commands(), isEmpty);
  });

  test('content ready precedes begin in the same first-frame batch', () async {
    final tx = await stage();
    expect(commands().single.action, NativeNavigationAction.prepare);
    expect(nav.committed, isEmpty);
    root.acknowledgePendingMutations();
    expect(commands(), isEmpty);
    measure(tx, 1);
    binding.contentReady(1, 1);
    binding.contentReady(1, 1);
    expect(commands(), [
      NativeNavigationCommand.contentReady(tx.identity, 1, 1),
      NativeNavigationCommand.begin(tx.identity),
    ]);
    expect(tx.isContentReady, isFalse);
    root.acknowledgePendingMutations();
    expect(tx.isContentReady, isTrue);
    expect(commands(), isEmpty);
    expect(nav.committed, isEmpty);
    nav.began(tx.identity);
    nav.settle(
      tx.identity,
      NavigationOutcome.committed,
      actualRevision: 1,
      actualPresentations: [1],
    );
    binding.acknowledge();
    expect(commands(), [
      NativeNavigationCommand.acknowledge(
        tx.identity,
        NavigationOutcome.committed,
        1,
      ),
    ]);
    root.acknowledgePendingMutations();
    // Settlement frees the slot; the transaction awaits release proof.
    expect(nav.active, isNull);
    expect(nav.isReleasing(tx), isTrue);
    expect(disposed, isEmpty);
    nav.released(tx.identity, []);
    expect(nav.isReleasing(tx), isFalse);
  });

  test('superseded content and begin never escape after new metrics', () async {
    final tx = await stage();
    commands();
    root.acknowledgePendingMutations();
    measure(tx, 1);
    binding.contentReady(1, 1);
    measure(tx, 2);
    binding.contentReady(1, 2);
    expect(commands(), [
      NativeNavigationCommand.contentReady(tx.identity, 1, 2),
      NativeNavigationCommand.begin(tx.identity),
    ]);
    root.rollbackPendingMutations();
    measure(tx, 3);
    binding.contentReady(1, 3);
    expect(commands(), [
      NativeNavigationCommand.contentReady(tx.identity, 1, 3),
      NativeNavigationCommand.begin(tx.identity),
    ]);
    root.rollbackPendingMutations();
    measure(tx, 4);
    binding.contentReady(1, 4);
    expect(commands(), [
      NativeNavigationCommand.contentReady(tx.identity, 1, 4),
      NativeNavigationCommand.begin(tx.identity),
    ]);
    root.acknowledgePendingMutations();
    expect(commands(), isEmpty);
    // Native has accepted begin but has not yet emitted began. A subsequent
    // pre-frame layout must update content without requesting begin twice.
    measure(tx, 5);
    binding.contentReady(1, 5);
    expect(commands(), [
      NativeNavigationCommand.contentReady(tx.identity, 1, 5),
    ]);
    root.acknowledgePendingMutations();
    expect(commands(), isEmpty);
  });

  test(
    'all incoming roots must commit content; pop needs no new metrics',
    () async {
      final initial = nav.reconcile(const [
        NavigationRouteSpec<void>(
          key: ValueKey('home'),
          compatibility: String,
          presentation: NavigationPresentation.page,
        ),
        NavigationRouteSpec<void>(
          key: ValueKey('next'),
          compatibility: String,
          presentation: NavigationPresentation.page,
        ),
      ]);
      await pump();
      final tx = nav.active!;
      expect(commands().single.edits.length, 2);
      root.acknowledgePendingMutations();
      for (final id in [1, 2]) {
        nav.measured(
          tx.identity,
          id,
          1,
          const MediaQueryData(size: Size(300, 480)),
        );
      }
      binding.contentReady(1, 1);
      commands();
      root.acknowledgePendingMutations();
      expect(commands(), isEmpty);
      binding.contentReady(2, 1);
      expect(commands(), [
        NativeNavigationCommand.contentReady(tx.identity, 2, 1),
        NativeNavigationCommand.begin(tx.identity),
      ]);
      root.acknowledgePendingMutations();
      nav.began(tx.identity);
      nav.settle(
        tx.identity,
        NavigationOutcome.committed,
        actualRevision: 1,
        actualPresentations: [1, 2],
      );
      commands();
      root.acknowledgePendingMutations();
      nav.released(tx.identity, []);
      await initial;

      final pop = nav.pop();
      await pump();
      final exit = nav.active!;
      expect(commands().single.action, NativeNavigationAction.prepare);
      root.acknowledgePendingMutations();
      expect(commands(), [NativeNavigationCommand.begin(exit.identity)]);
      root.acknowledgePendingMutations();
      nav.began(exit.identity);
      nav.settle(
        exit.identity,
        NavigationOutcome.committed,
        actualRevision: 2,
        actualPresentations: [1],
      );
      commands();
      root.acknowledgePendingMutations();
      expect(disposed, isEmpty);
      nav.released(exit.identity, [2]);
      expect(disposed, [2]);
      await pop;
    },
  );

  test(
    'released bindings cannot enqueue commands into the next transaction',
    () async {
      final tx = await stage();
      final previous = binding;
      commands();
      root.acknowledgePendingMutations();
      measure(tx, 1);
      binding.contentReady(1, 1);
      commands();
      root.acknowledgePendingMutations();
      commands();
      root.acknowledgePendingMutations();
      nav.began(tx.identity);
      nav.settle(
        tx.identity,
        NavigationOutcome.committed,
        actualRevision: 1,
        actualPresentations: [1],
      );
      commands();
      root.acknowledgePendingMutations();
      nav.released(tx.identity, []);
      nav.push(
        const NavigationRouteSpec<void>(
          key: ValueKey('next'),
          compatibility: String,
          presentation: NavigationPresentation.page,
        ),
      );
      await pump();
      previous.prepare((_) => throw StateError('Old preparation requested'));
      previous.contentReady(1, 1);
      previous.acknowledge();
      final batch = commands();
      expect(batch.length, 1);
      expect(batch.single.action, NativeNavigationAction.prepare);
      expect(batch.single.identity.transactionId, 3);
    },
  );

  test(
    'native cancellation only acknowledges and does not replay navigation',
    () async {
      final tx = await stage();
      commands();
      root.acknowledgePendingMutations();
      measure(tx, 1);
      binding.contentReady(1, 1);
      commands();
      root.acknowledgePendingMutations();
      commands();
      root.acknowledgePendingMutations();
      nav.began(tx.identity);
      nav.settle(
        tx.identity,
        NavigationOutcome.committed,
        actualRevision: 1,
        actualPresentations: [1],
      );
      commands();
      root.acknowledgePendingMutations();
      nav.released(tx.identity, []);
      final next = nav.push(
        const NavigationRouteSpec<void>(
          key: ValueKey('next'),
          compatibility: String,
          presentation: NavigationPresentation.page,
        ),
      );
      await pump();
      final push = nav.active!;
      commands();
      root.acknowledgePendingMutations();
      nav.measured(
        push.identity,
        2,
        1,
        const MediaQueryData(size: Size(300, 480)),
      );
      binding.contentReady(2, 1);
      commands();
      root.acknowledgePendingMutations();
      commands();
      root.acknowledgePendingMutations();
      nav.began(push.identity);
      nav.settle(
        push.identity,
        NavigationOutcome.committed,
        actualRevision: 2,
        actualPresentations: [1, 2],
      );
      commands();
      root.acknowledgePendingMutations();
      nav.released(push.identity, []);
      await next.committed;
      final before = nav.committed;
      const id = NavigationTransactionIdentity(7, 11, 2, 2);
      expect(nav.startNative(id, 2, 2), isTrue);
      binding = NavigationTransactionCommit(root, nav, nav.active!);
      binding.prepare((_) => throw StateError('Native prepare replayed'));
      binding.contentReady(2, 1);
      expect(commands(), isEmpty);
      nav.settle(
        id,
        NavigationOutcome.cancelled,
        actualRevision: 2,
        actualPresentations: [1, 2],
      );
      expect(commands(), [
        NativeNavigationCommand.acknowledge(id, NavigationOutcome.cancelled, 2),
      ]);
      root.acknowledgePendingMutations();
      nav.released(id, []);
      expect(nav.committed, same(before));
      expect(disposed, isEmpty);
    },
  );
}
