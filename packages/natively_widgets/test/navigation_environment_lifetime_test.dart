import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/src/media_query.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';
import 'package:test/test.dart';

NavigationRouteSpec<void> route(
  String key, [
  NavigationPresentation kind = NavigationPresentation.page,
]) => NavigationRouteSpec<void>(
  key: ValueKey(key),
  compatibility: String,
  presentation: kind,
);

NativeNavigationEvent metrics(
  NavigationTransactionIdentity origin,
  int presentation,
  int generation, {
  int direction = 1,
}) => NativeNavigationEvent.metrics(
  origin,
  presentation,
  generation,
  NativeEnvironmentSnapshot(
    logicalWidth: 480,
    logicalHeight: 320,
    devicePixelRatio: 2,
    paddingLeft: 0,
    paddingTop: 0,
    paddingRight: 0,
    paddingBottom: 0,
    viewPaddingLeft: 0,
    viewPaddingTop: 0,
    viewPaddingRight: 0,
    viewPaddingBottom: 0,
    viewInsetsLeft: 0,
    viewInsetsTop: 0,
    viewInsetsRight: 0,
    viewInsetsBottom: 120,
    orientation: 1,
    textDirection: direction,
  ),
);

void main() {
  late NavigationTransactions nav;
  late List<NavigationTransactionIdentity> acknowledgements;
  setUp(() {
    acknowledgements = [];
    nav = NavigationTransactions(
      epoch: 7,
      navigatorId: 11,
      prepare: (_) {},
      acknowledge: (tx) => acknowledgements.add(tx.identity),
      dispose: (_) {},
      diagnostic: (_) {},
    );
  });
  Future<void> pump() => Future<void>.delayed(Duration.zero);
  void begin() {
    final tx = nav.active!;
    nav.accepted(tx.identity);
    for (final presentation in tx.incomingPresentationIds) {
      nav.measured(
        tx.identity,
        presentation,
        1,
        const MediaQueryData(size: Size(320, 480)),
      );
      nav.contentCommitted(tx.identity, presentation, 1);
    }
    nav.began(tx.identity);
  }

  void settle(NavigationOutcome outcome, {bool release = true}) {
    final tx = nav.active!;
    nav.settle(
      tx.identity,
      outcome,
      actualRevision:
          nav.revision + (outcome == NavigationOutcome.committed ? 1 : 0),
      actualPresentations:
          (outcome == NavigationOutcome.committed ? tx.desired : tx.before)
              .map((entry) => entry.presentationId)
              .toList(),
    );
    if (release) nav.released(tx.identity, tx.releasePresentationIds);
  }

  Future<NavigationTransactionIdentity> push(String name) async {
    final op = nav.push(route(name));
    await pump();
    final id = nav.active!.identity;
    begin();
    settle(NavigationOutcome.committed);
    await op.committed;
    return id;
  }

  bool deliver(
    NavigationTransactionIdentity origin,
    int presentation,
    int generation,
  ) => nav.handleNativeEvent(
    metrics(origin, presentation, generation),
    (_) => throw StateError('Metrics must not inspect/replay projection'),
  );

  test(
    'later metrics survive begin, settlement and release without restarting handshake',
    () async {
      nav.push(route('home'));
      await pump();
      final tx = nav.active!;
      begin();
      expect(deliver(tx.identity, 1, 2), isTrue);
      expect(tx.isContentReady, isTrue);
      expect(
        tx.measuredGeneration(1),
        1,
        reason: 'Initial handshake remains historical',
      );
      expect(nav.contentCommitted(tx.identity, 1, 2), isFalse);
      settle(NavigationOutcome.committed, release: false);
      expect(deliver(tx.identity, 1, 3), isTrue);
      nav.released(tx.identity, []);
      expect(deliver(tx.identity, 1, 4), isTrue);
      expect(nav.measuredEnvironment(1)!.size, const Size(480, 320));
      expect(nav.measuredEnvironment(1)!.viewInsets.bottom, 120);
      expect(nav.measuredGeneration(1), 4);
      expect(nav.measuredTextDirection(1), TextDirection.ltr);
      expect(
        nav.handleNativeEvent(
          metrics(tx.identity, 1, 5, direction: 0),
          (_) => 100,
        ),
        isTrue,
      );
      expect(nav.measuredTextDirection(1), TextDirection.rtl);
      expect(nav.revision, 1);
      expect(nav.active, isNull);
      expect(acknowledgements, [tx.identity]);
      expect(nav.isFaulted, isFalse);
    },
  );

  test(
    'retained origin updates during another transaction and native cancellation',
    () async {
      final home = await push('home');
      final detail = await push('detail');
      const back = NavigationTransactionIdentity(7, 11, 2, 2);
      expect(nav.startNative(back, 2, 2), isTrue);
      final before = nav.committed;
      expect(deliver(home, 1, 2), isTrue);
      expect(deliver(detail, 2, 2), isTrue);
      expect(
        deliver(back, 2, 3),
        isFalse,
        reason: 'Back is not the preparation owner',
      );
      settle(NavigationOutcome.cancelled);
      expect(identical(nav.committed, before), isTrue);
      expect(deliver(detail, 2, 3), isTrue);
      expect(nav.measuredGeneration(2), 3);
      expect(nav.revision, 2);
    },
  );

  test(
    'metrics reject stale epochs, forged origins and nonincreasing generations',
    () async {
      final origin = await push('home');
      expect(
        deliver(const NavigationTransactionIdentity(6, 11, 1, 0), 1, 2),
        isFalse,
      );
      expect(
        deliver(const NavigationTransactionIdentity(7, 12, 1, 0), 1, 2),
        isFalse,
      );
      expect(
        deliver(const NavigationTransactionIdentity(7, 11, 3, 1), 1, 2),
        isFalse,
      );
      expect(deliver(origin, 99, 2), isFalse);
      expect(deliver(origin, 1, 1), isFalse);
      expect(deliver(origin, 1, 0), isFalse);
      expect(nav.measuredGeneration(1), 1);
      expect(deliver(origin, 1, 3), isTrue);
      expect(deliver(origin, 1, 2), isFalse);
      expect(nav.isFaulted, isFalse);
    },
  );

  test('exit metrics remain valid only until native release', () async {
    await push('home');
    final detail = await push('detail');
    final pop = nav.pop();
    await pump();
    begin();
    settle(NavigationOutcome.committed, release: false);
    expect(deliver(detail, 2, 2), isTrue);
    final tx = nav.releasing.single;
    nav.released(tx.identity, [2]);
    expect(nav.measuredEnvironment(2), isNull);
    expect(nav.measuredGeneration(2), isNull);
    expect(deliver(detail, 2, 3), isFalse);
    expect(nav.measuredEnvironment(1), isNotNull);
    await pop;
  });

  test('rollback discards staged metrics only after release', () async {
    final home = await push('home');
    final operation = nav.push(route('abandoned'));
    final committedError = expectLater(
      operation.committed,
      throwsA(isA<NavigationFailure>()),
    );
    final resultError = expectLater(
      operation.result,
      throwsA(isA<NavigationFailure>()),
    );
    await pump();
    final tx = nav.active!;
    begin();
    settle(NavigationOutcome.rolledBack, release: false);
    expect(deliver(tx.identity, 2, 2), isTrue);
    nav.released(tx.identity, [2]);
    expect(nav.measuredEnvironment(2), isNull);
    expect(deliver(tx.identity, 2, 3), isFalse);
    expect(deliver(home, 1, 2), isTrue);
    expect(nav.committed.single.lifetimeId, 1);
    expect(nav.revision, 1);
    await Future.wait([committedError, resultError]);
  });

  test(
    'presentation replacement retires only old metrics, retaining logical lifetime',
    () async {
      await push('home');
      final detail = await push('detail');
      final lifetime = nav.committed.last.lifetimeId;
      final reconcile = nav.reconcile([
        route('home'),
        route('detail', const NavigationPresentation.sheet()),
      ]);
      await pump();
      final tx = nav.active!;
      begin();
      expect(deliver(detail, 2, 2), isTrue);
      settle(NavigationOutcome.committed);
      await reconcile;
      expect(nav.committed.last.lifetimeId, lifetime);
      expect(nav.measuredEnvironment(2), isNull);
      expect(deliver(detail, 2, 3), isFalse);
      expect(deliver(tx.identity, 3, 2), isTrue);
      expect(nav.measuredGeneration(3), 2);
      expect(nav.isFaulted, isFalse);
    },
  );
}
