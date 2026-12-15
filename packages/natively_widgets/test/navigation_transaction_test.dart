import 'dart:async';

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/src/media_query.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';
import 'package:natively_widgets/src/time_of_day.dart';
import 'package:test/test.dart';

NavigationRouteSpec<T> route<T>(
  String key, {
  NavigationPresentation kind = NavigationPresentation.page,
  Type type = String,
}) => NavigationRouteSpec<T>(
  key: ValueKey(key),
  compatibility: type,
  presentation: kind,
);

void main() {
  test(
    'a throwing preparation adapter faults with its original error and stack',
    () async {
      final error = StateError('injected preparation adapter failure');
      final stack = StackTrace.current;
      final reports = <(String, Object, StackTrace)>[];
      final nav = NavigationTransactions(
        epoch: 1,
        navigatorId: 42,
        prepare: (_) => Error.throwWithStackTrace(error, stack),
        acknowledge: (_) =>
            fail('a throwing adapter cannot acknowledge readiness'),
        dispose: (_) => fail('faulted navigation cannot prove it may dispose'),
        diagnostic: (message) => fail('lost original error in $message'),
        reportException: (context, error, stack) =>
            reports.add((context, error, stack)),
      );
      final operation = nav.push(route<void>('broken'));
      await Future.wait([
        expectLater(operation.committed, throwsA(isA<NavigationFailure>())),
        expectLater(operation.result, throwsA(isA<NavigationFailure>())),
      ]);

      expect(nav.isFaulted, isTrue);
      expect(nav.committed, isEmpty);
      expect(
        reports.single.$1,
        contains('Navigator 42 revision 0, transaction 1'),
      );
      expect(reports.single.$2, same(error));
      expect(reports.single.$3.toString(), stack.toString());
    },
  );

  late NavigationTransactions nav;
  late List<NavigationTransaction> preparations;
  late List<NavigationTransaction> acknowledgements;
  late List<int> disposed;
  late List<NavigationTransactionIdentity> retirementRequests;
  late List<NavigationTransactionIdentity> retirementQueries;
  late int retiredCount;
  late List<String> diagnostics;
  setUp(() {
    preparations = [];
    acknowledgements = [];
    disposed = [];
    retirementRequests = [];
    retirementQueries = [];
    retiredCount = 0;
    diagnostics = [];
    nav = NavigationTransactions(
      epoch: 7,
      navigatorId: 11,
      prepare: preparations.add,
      acknowledge: acknowledgements.add,
      retireNavigator: retirementRequests.add,
      queryRetirementStatus: retirementQueries.add,
      retired: () => retiredCount++,
      dispose: (entry) => disposed.add(entry.lifetimeId),
      diagnostic: diagnostics.add,
    );
  });
  Future<void> pump() async {
    await Future<void>.delayed(Duration.zero);
  }

  void acceptAndBegin() {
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

  void commit({bool release = true}) {
    final tx = nav.active!;
    nav.settle(
      tx.identity,
      NavigationOutcome.committed,
      actualRevision: nav.revision + 1,
      actualPresentations: tx.desired
          .map((entry) => entry.presentationId)
          .toList(),
    );
    if (release) nav.released(tx.identity, tx.releasePresentationIds);
  }

  Future<void> seed() async {
    final operation = nav.push(route<Object?>('home'));
    await pump();
    acceptAndBegin();
    commit();
    await operation.committed;
  }

  test('a mounted initial tab admits its resolved page only once', () async {
    final initial = nav.reconcile([route<void>('overview')]);
    expect(preparations, isEmpty);

    nav.admitResolvedInitialTabPage();
    expect(
      preparations.single.desired.single.spec.key,
      const ValueKey('overview'),
    );
    nav.admitResolvedInitialTabPage();
    await pump();
    expect(preparations, hasLength(1));
    acceptAndBegin();
    commit();
    await initial;

    final next = nav.push(route<void>('details'));
    nav.admitResolvedInitialTabPage();
    expect(preparations, hasLength(1));
    await pump();
    expect(preparations.last.desired.last.spec.key, const ValueKey('details'));
    acceptAndBegin();
    commit();
    await next.committed;
  });

  test('initial tab admission waits for pending policy to redirect', () async {
    final redirect = Completer<String>();
    final initial = redirect.future.then(
      (location) => nav.reconcile([route<void>(location)]),
    );

    nav.admitResolvedInitialTabPage();
    await pump();
    expect(preparations, isEmpty);
    expect(nav.committed, isEmpty);

    redirect.complete('approved');
    await pump();
    expect(
      preparations.single.desired.single.spec.key,
      const ValueKey('approved'),
    );
    acceptAndBegin();
    commit();
    await initial;
  });

  test(
    'routed failure admits a rebuilt presenter with stable identities',
    () async {
      await seed();
      final home = nav.committed.single;
      final pending = nav.reconcile([
        route<Object?>('home'),
        route<void>('failed detail'),
      ]);
      final failure = expectLater(pending, throwsA(isA<NavigationFailure>()));
      await pump();

      final tx = nav.active!;
      expect(tx.desired.first, isNot(same(home)));
      expect(tx.desired.first.lifetimeId, home.lifetimeId);
      expect(tx.desired.first.presentationId, home.presentationId);

      nav.accepted(tx.identity);
      final incoming = tx.desired.last.presentationId;
      nav.measured(
        tx.identity,
        incoming,
        3,
        const MediaQueryData(size: Size(320, 480)),
      );
      final command = nav.recordContentFailure(
        incoming,
        requestPageRollback: true,
      );

      expect(
        command,
        NativeNavigationCommand.failPreparation(tx.identity, incoming, 3),
      );
      expect(
        nav.recordContentFailure(incoming, requestPageRollback: true),
        isNull,
      );

      nav.settle(
        tx.identity,
        NavigationOutcome.rolledBack,
        actualRevision: nav.revision,
        actualPresentations: [home.presentationId],
        nativeError: -22,
      );

      await failure;
      expect(acknowledgements.last.acknowledgesFailedDestination, isTrue);
      nav.released(tx.identity, tx.releasePresentationIds);
      expect(nav.committed.single, same(home));

      final retry = nav.reconcile([
        route<Object?>('home'),
        route<void>('failed detail'),
      ]);
      await pump();

      final retryTx = nav.active!;
      nav.accepted(retryTx.identity);
      expect(
        nav.recordContentFailure(incoming, requestPageRollback: true),
        isNull,
      );

      final retryPresentation = retryTx.desired.last.presentationId;
      expect(
        nav.recordContentFailure(retryPresentation, requestPageRollback: true),
        isNull,
      );
      nav.measured(
        retryTx.identity,
        retryPresentation,
        1,
        const MediaQueryData(size: Size(320, 480)),
      );
      nav.contentCommitted(retryTx.identity, retryPresentation, 1);
      nav.began(retryTx.identity);
      commit();

      await retry;
      expect(nav.committed.first.lifetimeId, home.lifetimeId);
      expect(nav.committed.first.presentationId, home.presentationId);
    },
  );

  test('routed failure cannot roll back a different presenter', () async {
    await seed();
    final home = nav.committed.single;
    final pending = nav.reconcile([
      route<Object?>('other home'),
      route<void>('detail'),
    ]);
    await pump();

    final tx = nav.active!;
    expect(tx.desired.first.lifetimeId, isNot(home.lifetimeId));
    expect(tx.desired.first.presentationId, isNot(home.presentationId));
    nav.accepted(tx.identity);

    final incoming = tx.desired.last.presentationId;
    nav.measured(
      tx.identity,
      incoming,
      1,
      const MediaQueryData(size: Size(320, 480)),
    );

    expect(
      nav.recordContentFailure(incoming, requestPageRollback: true),
      isNull,
    );
    acceptAndBegin();
    commit();
    await pending;
  });

  test(
    'sheet rebuild retains identity and changed options reject before preparation',
    () async {
      await seed();
      NavigationPresentation options(bool grabber) =>
          NavigationPresentation.sheet(
            ios: IOSSheetOptions(prefersGrabberVisible: grabber),
          );
      final operation = nav.push(route<int>('sheet', kind: options(true)));
      await pump();
      acceptAndBegin();
      commit();
      await operation.committed;
      final original = nav.committed.last;
      final count = preparations.length;
      await nav.reconcile([
        route<Object?>('home'),
        route<int>('sheet', kind: options(true)),
      ]);
      expect(nav.committed.last.presentationId, original.presentationId);
      expect(nav.committed.last.lifetimeId, original.lifetimeId);
      expect(preparations.length, count);
      await expectLater(
        nav.reconcile([
          route<Object?>('home'),
          route<int>('sheet', kind: options(false)),
        ]),
        throwsA(isA<NavigationFailure>()),
      );
      expect(preparations.length, count);
      expect(nav.committed.last.presentationId, original.presentationId);
      final pop = nav.pop(42);
      await pump();
      acceptAndBegin();
      commit();
      await pop;
      expect(await operation.result, 42);
    },
  );

  test('queued routed replacement revalidates the committed top', () async {
    await seed();
    final homeLifetime = nav.committed.single.lifetimeId;

    final pushed = nav.push(route<Object?>('detail'));
    await pump();
    acceptAndBegin();

    final replacement = nav.replaceTail(
      homeLifetime,
      route<Object?>('replacement'),
    );
    final committedFailure = expectLater(
      replacement.committed,
      throwsA(isA<NavigationFailure>()),
    );
    final resultFailure = expectLater(
      replacement.result,
      throwsA(isA<NavigationFailure>()),
    );

    commit();
    await pushed.committed;
    await pump();
    await committedFailure;
    await resultFailure;

    expect(nav.committed.map((entry) => entry.spec.key), [
      const ValueKey('home'),
      const ValueKey('detail'),
    ]);
    expect(preparations, hasLength(2));
  });

  test(
    'retirement rejects queued work and waits for accepted release',
    () async {
      await seed();
      final pushed = nav.push(route<int>('detail'));
      await pump();
      acceptAndBegin();
      final queued = nav.push(route<int>('never prepared'));
      final queuedError = expectLater(
        queued.committed,
        throwsA(isA<NavigationFailure>()),
      );
      final queuedResultError = expectLater(
        queued.result,
        throwsA(isA<NavigationFailure>()),
      );
      nav.beginRetirement();
      await queuedError;
      await queuedResultError;
      expect(retirementRequests, isEmpty);
      commit(release: false);
      await pushed.committed;
      expect(retirementRequests, isEmpty);
      // Settlement released the slot; retirement still waits for release.
      final settled = nav.releasing.single;
      nav.released(settled.identity, settled.releasePresentationIds);
      expect(retirementRequests, hasLength(1));
      expect(retirementRequests.single.baseRevision, nav.revision);
      expect(retirementRequests.single.transactionId.isOdd, isTrue);
      expect(disposed, isEmpty);
      nav.handleNativeEvent(
        NativeNavigationEvent.navigatorReleased(
          retirementRequests.single,
          nav.committed.map((entry) => entry.presentationId),
        ),
        (_) => 0,
      );
      expect(await pushed.result, isNull);
      expect(disposed, [1, 2]);
      expect(retiredCount, 1);
      expect(nav.committed, isEmpty);
    },
  );

  test('ancestor retirement waits for descendant release proof', () async {
    await seed();
    nav.beginRetirement(waitForDescendants: true);
    expect(nav.isRetiring, isTrue);
    expect(retirementRequests, isEmpty);

    nav.descendantsReleased();
    expect(retirementRequests, hasLength(1));
    nav.descendantsReleased();
    expect(retirementRequests, hasLength(1));
  });

  test(
    'lost retirement completion is recovered by explicit status replay',
    () async {
      await seed();
      nav.beginRetirement();
      final id = retirementRequests.single;
      nav.recoverRetirement();
      expect(retirementQueries, [id]);
      nav.handleNativeEvent(
        NativeNavigationEvent.status(id, NativeNavigationPhase.retiring),
        (_) => 0,
      );
      expect(nav.isFaulted, isFalse);
      expect(disposed, isEmpty);
      nav.recoverRetirement();
      expect(retirementQueries, [id, id]);
      nav.handleNativeEvent(
        NativeNavigationEvent.navigatorReleased(id, [1]),
        (_) => 0,
      );
      expect(disposed, [1]);
      nav.recoverRetirement();
      expect(retirementQueries, [id, id]);
      nav.handleNativeEvent(
        NativeNavigationEvent.navigatorReleased(id, [1]),
        (_) => 0,
      );
      expect(disposed, [1]);
    },
  );

  test('wrong release set faults results but retains route content', () async {
    final home = nav.push(route<Object?>('home'));
    await pump();
    acceptAndBegin();
    commit();
    await home.committed;
    final homeError = expectLater(
      home.result,
      throwsA(isA<NavigationFailure>()),
    );
    final pushed = nav.push(route<int>('detail'));
    await pump();
    acceptAndBegin();
    commit();
    await pushed.committed;
    final resultError = expectLater(
      pushed.result,
      throwsA(isA<NavigationFailure>()),
    );
    nav.beginRetirement();
    nav.handleNativeEvent(
      NativeNavigationEvent.navigatorReleased(retirementRequests.single, [
        nav.committed.first.presentationId,
      ]),
      (_) => 0,
    );
    await resultError;
    await homeError;
    expect(nav.isFaulted, isTrue);
    expect(disposed, isEmpty);
    expect(retiredCount, 0);
  });

  test(
    'old retirement proof cannot retire a replacement Navigator lifetime',
    () async {
      await seed();
      nav.beginRetirement();
      final oldRequest = retirementRequests.single;
      final replacementDisposed = <int>[];
      final replacementRequests = <NavigationTransactionIdentity>[];
      final replacement = NavigationTransactions(
        epoch: 7,
        navigatorId: 12,
        prepare: (_) {},
        acknowledge: (_) {},
        retireNavigator: replacementRequests.add,
        dispose: (entry) => replacementDisposed.add(entry.lifetimeId),
        diagnostic: (_) {},
      );
      final newPush = replacement.push(route<Object?>('home'));
      await pump();
      final newTransaction = replacement.active!;
      replacement.accepted(newTransaction.identity);
      final presentation = newTransaction.incomingPresentationIds.single;
      replacement.measured(
        newTransaction.identity,
        presentation,
        1,
        const MediaQueryData(size: Size(320, 480)),
      );
      replacement.contentCommitted(newTransaction.identity, presentation, 1);
      replacement.began(newTransaction.identity);
      replacement.settle(
        newTransaction.identity,
        NavigationOutcome.committed,
        actualRevision: 1,
        actualPresentations: [presentation],
      );
      replacement.released(newTransaction.identity, const []);
      await newPush.committed;

      final oldProof = NativeNavigationEvent.navigatorReleased(oldRequest, [1]);
      replacement.handleNativeEvent(oldProof, (_) => 0);
      nav.handleNativeEvent(
        NativeNavigationEvent.navigatorReleased(
          NavigationTransactionIdentity(7, 11, oldRequest.transactionId + 2, 1),
          [1],
        ),
        (_) => 0,
      );
      nav.handleNativeEvent(oldProof, (_) => 0);
      replacement.handleNativeEvent(oldProof, (_) => 0);

      expect(disposed, [1]);
      expect(replacementDisposed, isEmpty);
      expect(replacement.committed, hasLength(1));
      expect(replacementRequests, isEmpty);
    },
  );

  test(
    'late metrics from a retiring Navigator cannot schedule Dart layout',
    () async {
      await seed();
      final oldPresentation = nav.committed.single.presentationId;
      final oldIdentity = preparations.single.identity;
      final originalEnvironment = nav.measuredEnvironment(oldPresentation);
      final originalGeneration = nav.measuredGeneration(oldPresentation);

      nav.beginRetirement();
      final scheduled = nav.handleNativeEvent(
        NativeNavigationEvent.metrics(
          oldIdentity,
          oldPresentation,
          originalGeneration! + 1,
          const NativeEnvironmentSnapshot(
            logicalWidth: 400,
            logicalHeight: 500,
            devicePixelRatio: 1,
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
            viewInsetsBottom: 0,
            orientation: 0,
            textDirection: 1,
          ),
        ),
        (_) => 0,
      );

      expect(scheduled, isFalse);
      expect(nav.measuredEnvironment(oldPresentation), originalEnvironment);
      expect(nav.measuredGeneration(oldPresentation), originalGeneration);
      expect(retirementRequests, hasLength(1));
      expect(disposed, isEmpty);

      nav.handleNativeEvent(
        NativeNavigationEvent.navigatorReleased(retirementRequests.single, [
          oldPresentation,
        ]),
        (_) => 0,
      );
      expect(retiredCount, 1);
      expect(disposed, [1]);
    },
  );

  test(
    'old route events cannot affect replacement or sibling transactions',
    () async {
      await seed();
      final oldIdentity = preparations.single.identity;
      final oldPresentation = nav.committed.single.presentationId;
      nav.beginRetirement();

      NavigationTransactions independent(int navigatorId) =>
          NavigationTransactions(
            epoch: 7,
            navigatorId: navigatorId,
            prepare: (_) {},
            acknowledge: (_) {},
            dispose: (_) {},
            diagnostic: (_) {},
          );
      final replacement = independent(12);
      final sibling = independent(13);
      final replacementPush = replacement.push(route<void>('replacement'));
      final siblingPush = sibling.push(route<void>('sibling'));
      await pump();
      final replacementActive = replacement.active!;
      final siblingActive = sibling.active!;

      final oldEvents = <NativeNavigationEvent>[
        NativeNavigationEvent.metrics(
          oldIdentity,
          oldPresentation,
          2,
          const NativeEnvironmentSnapshot(
            logicalWidth: 400,
            logicalHeight: 500,
            devicePixelRatio: 1,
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
            viewInsetsBottom: 0,
            orientation: 0,
            textDirection: 1,
          ),
        ),
        NativeNavigationEvent.start(oldIdentity, 1, oldPresentation),
        NativeNavigationEvent.began(oldIdentity),
        NativeNavigationEvent.settled(
          oldIdentity,
          NavigationOutcome.committed,
          2,
          0,
          const [],
        ),
        NativeNavigationEvent.released(oldIdentity, [oldPresentation]),
        NativeNavigationEvent.fault(oldIdentity, -21),
        NativeNavigationEvent.status(
          oldIdentity,
          NativeNavigationPhase.released,
        ),
      ];
      for (final event in oldEvents) {
        expect(replacement.handleNativeEvent(event, (_) => 0), isFalse);
        expect(sibling.handleNativeEvent(event, (_) => 0), isFalse);
      }
      expect(replacement.active, same(replacementActive));
      expect(sibling.active, same(siblingActive));
      expect(replacement.isFaulted, isFalse);
      expect(sibling.isFaulted, isFalse);

      for (final current in [replacement, sibling]) {
        final tx = current.active!;
        current.accepted(tx.identity);
        final presentation = tx.incomingPresentationIds.single;
        current.measured(
          tx.identity,
          presentation,
          1,
          const MediaQueryData(size: Size(320, 480)),
        );
        current.contentCommitted(tx.identity, presentation, 1);
        current.began(tx.identity);
        current.settle(
          tx.identity,
          NavigationOutcome.committed,
          actualRevision: 1,
          actualPresentations: [presentation],
        );
        current.released(tx.identity, const []);
        expect(current.committed, hasLength(1));
      }
      await replacementPush.committed;
      await siblingPush.committed;
      expect(retirementRequests, hasLength(1));
      expect(disposed, isEmpty);

      nav.handleNativeEvent(
        NativeNavigationEvent.navigatorReleased(retirementRequests.single, [
          oldPresentation,
        ]),
        (_) => 0,
      );
      expect(disposed, [1]);
      expect(replacement.committed, hasLength(1));
      expect(sibling.committed, hasLength(1));
    },
  );

  test(
    'preparation delta inserts only the new sheet with its base presenter',
    () async {
      await seed();
      nav.push(
        route<void>('sheet', kind: const NavigationPresentation.sheet()),
      );
      await pump();
      final rootsRequested = <int>[];
      final command = nav.active!.preparationCommand((entry) {
        rootsRequested.add(entry.lifetimeId);
        return 100 + entry.lifetimeId;
      });
      expect(rootsRequested, [2]);
      expect(
        command.identity,
        const NavigationTransactionIdentity(7, 11, 3, 1),
      );
      expect(command.edits, [
        const NativeNavigationEdit.insert(
          index: 1,
          presentation: NativeNavigationPresentation(
            lifetimeId: 2,
            presentationId: 2,
            rootNodeId: 102,
            presenterId: 1,
            kind: NavigationPresentation.sheet(),
          ),
        ),
      ]);
    },
  );

  test(
    'logical replacement delta removes before inserting a new lifetime',
    () async {
      await seed();
      nav.replace(1, route<void>('new'));
      await pump();
      final command = nav.active!.preparationCommand(
        (entry) => 100 + entry.lifetimeId,
      );
      expect(command.edits.map((edit) => edit.kind), [
        NativeNavigationEditKind.remove,
        NativeNavigationEditKind.insert,
      ]);
      expect(command.edits.first.lifetimeId, 1);
      expect(command.edits.last.incoming!.lifetimeId, 2);
      expect(command.edits.map((edit) => edit.index), [0, 0]);
    },
  );

  test(
    'staged routes and transport acceptance never appear committed',
    () async {
      final op = nav.push(route<int>('home'));
      await pump();
      expect(nav.committed, isEmpty);
      expect(nav.canPop, isFalse);
      expect(nav.revision, 0);
      expect(nav.active!.desired.single.spec.key, const ValueKey('home'));
      nav.accepted(nav.active!.identity);
      expect(nav.committed, isEmpty);
      acceptAndBegin();
      commit();
      await op.committed;
      expect(nav.committed.single.lifetimeId, 1);
      expect(nav.revision, 1);
    },
  );
  test(
    'logical replacement reusing a key gets a fresh lifetime and null result',
    () async {
      final first = nav.push(route<String>('home'));
      await pump();
      acceptAndBegin();
      commit();
      final old = nav.committed.single;
      final next = nav.replace(old.lifetimeId, route<int>('home'));
      await pump();
      acceptAndBegin();
      commit();
      await next.committed;
      expect(await first.result, isNull);
      expect(nav.committed.single.lifetimeId, greaterThan(old.lifetimeId));
      expect(disposed, [old.lifetimeId]);
    },
  );
  test(
    'presentation replacement keeps lifetime and result until true removal',
    () async {
      await seed();
      final op = nav.push(route<int>('details'));
      await pump();
      acceptAndBegin();
      commit();
      final old = nav.committed.last;
      var resultDone = false;
      unawaited(op.result.then((_) => resultDone = true));
      final priorRevision = nav.revision;
      final priorPreparations = preparations.length;
      final update = nav.reconcile([
        route<Object?>('home'),
        route<int>('details', kind: const NavigationPresentation.sheet()),
      ]);
      await pump();
      expect(preparations.length, priorPreparations + 1);
      expect(nav.revision, priorRevision);
      expect(nav.committed.last.presentationId, old.presentationId);
      expect(nav.active!.desired.last.lifetimeId, old.lifetimeId);
      final delta = nav.active!.preparationCommand(
        (entry) => 100 + entry.lifetimeId,
      );
      expect(
        delta.edits.single.kind,
        NativeNavigationEditKind.replacePresentation,
      );
      expect(delta.edits.single.presentationId, old.presentationId);
      expect(delta.edits.single.incoming!.rootNodeId, 100 + old.lifetimeId);
      expect(
        delta.edits.single.incoming!.presenterId,
        nav.committed.first.presentationId,
      );
      expect(
        nav.active!.desired.last.presentationId,
        isNot(old.presentationId),
      );
      acceptAndBegin();
      commit();
      await update;
      await pump();
      expect(nav.revision, priorRevision + 1);
      expect(nav.committed.last.lifetimeId, old.lifetimeId);
      expect(resultDone, isFalse);
      expect(disposed, isEmpty);
      final pop = nav.pop(42);
      await pump();
      acceptAndBegin();
      commit();
      await pop;
      expect(await op.result, 42);
    },
  );
  test(
    'overlay operations require a retained or resolved page presenter',
    () async {
      await seed();
      final home = nav.committed.single;

      final sheet = nav.push(
        route<int>('sheet', kind: const NavigationPresentation.sheet()),
      );
      await pump();
      expect(
        nav.active!.desired.last.spec.presentation,
        const NavigationPresentation.sheet(),
      );
      expect(
        nav.active!
            .preparationCommand((entry) => entry.lifetimeId)
            .edits
            .single
            .incoming!
            .presenterId,
        home.presentationId,
      );
      acceptAndBegin();
      commit();
      await sheet.committed;

      final removeSheet = nav.pop(1);
      await pump();
      acceptAndBegin();
      commit();
      await removeSheet;
      expect(await sheet.result, 1);

      final standalone = nav.reconcile([
        route<int>('standalone', kind: const NavigationPresentation.sheet()),
      ]);
      await expectLater(standalone, throwsA(isA<NavigationFailure>()));
      expect(nav.committed.single.lifetimeId, home.lifetimeId);

      final soleReplacement = nav.replaceTail(
        home.lifetimeId,
        route<int>('modal', kind: NavigationPresentation.modal),
      );
      await expectLater(
        soleReplacement.committed,
        throwsA(isA<NavigationFailure>()),
      );
      await expectLater(
        soleReplacement.result,
        throwsA(isA<NavigationFailure>()),
      );
      expect(nav.committed.single.lifetimeId, home.lifetimeId);

      final profile = nav.push(route<int>('profile'));
      await pump();
      acceptAndBegin();
      commit();
      await profile.committed;

      final replacement = nav.replaceTail(
        nav.committed.last.lifetimeId,
        route<int>('modal', kind: NavigationPresentation.modal),
      );
      await pump();
      expect(nav.active!.desired.map((entry) => entry.spec.presentation), [
        NavigationPresentation.page,
        NavigationPresentation.modal,
      ]);
      expect(
        nav.active!
            .preparationCommand((entry) => entry.lifetimeId)
            .edits
            .last
            .incoming!
            .presenterId,
        home.presentationId,
      );
      acceptAndBegin();
      commit();
      await replacement.committed;
      expect(await profile.result, isNull);
    },
  );
  test('bad result type fails before native work or stack mutation', () async {
    await seed();
    nav.push(route<int>('details'));
    await pump();
    acceptAndBegin();
    commit();
    final count = preparations.length;
    await expectLater(nav.pop('wrong'), throwsA(isA<NavigationFailure>()));
    expect(preparations.length, count);
    expect(nav.committed.length, 2);
  });
  test(
    'a native Back after settlement and before release is adopted at once',
    () async {
      // ADR-0023 (2026-11-17): UIKit may accept Back as soon as a push has
      // settled. Its native start must not wait for the push's release.
      await seed();
      final push = nav.push(route<void>('details'));
      await pump();
      acceptAndBegin();
      final pushed = nav.active!;
      commit(release: false);
      await push.committed;
      expect(nav.revision, 2);

      const identity = NavigationTransactionIdentity(7, 11, 2, 2);
      expect(nav.startNative(identity, 2, 2), isTrue);
      nav.settleNative(
        NativeNavigationEvent.settled(
          identity,
          NavigationOutcome.committed,
          3,
          0,
          [
            const NativeNavigationPresentation(
              lifetimeId: 1,
              presentationId: 1,
              rootNodeId: 101,
              presenterId: 0,
              kind: NavigationPresentation.page,
            ),
          ],
        ),
        (entry) => 100 + entry.lifetimeId,
      );
      expect(nav.isFaulted, isFalse);
      expect(nav.committed.map((e) => e.lifetimeId), [1]);
      expect(nav.revision, 3);
      expect(nav.releasing.length, 2);

      // Each release disposes only its own exits, exactly once.
      nav.released(pushed.identity, pushed.releasePresentationIds);
      expect(disposed, isEmpty);
      nav.released(identity, const [2]);
      expect(disposed, [2]);
      expect(nav.releasing, isEmpty);
      expect(nav.isFaulted, isFalse);
    },
  );

  for (final mismatch in ['root', 'lifetime', 'presenter', 'kind']) {
    test(
      'native settlement rejects a mismatched $mismatch before adoption',
      () async {
        await seed();
        nav.push(route<void>('details'));
        await pump();
        acceptAndBegin();
        commit();
        final original = nav.committed;
        const identity = NavigationTransactionIdentity(7, 11, 2, 2);
        expect(nav.startNative(identity, 2, 2), isTrue);
        nav.settleNative(
          NativeNavigationEvent.settled(
            identity,
            NavigationOutcome.committed,
            3,
            0,
            [
              NativeNavigationPresentation(
                lifetimeId: mismatch == 'lifetime' ? 99 : 1,
                presentationId: 1,
                rootNodeId: mismatch == 'root' ? 999 : 101,
                presenterId: mismatch == 'presenter' ? 99 : 0,
                kind: mismatch == 'kind'
                    ? const NavigationPresentation.sheet()
                    : NavigationPresentation.page,
              ),
            ],
          ),
          (entry) => 100 + entry.lifetimeId,
        );
        expect(nav.isFaulted, isTrue);
        expect(identical(nav.committed, original), isTrue);
        expect(nav.revision, 2);
        expect(disposed, isEmpty);
        expect(acknowledgements.length, 2);
      },
    );
  }

  test(
    'verified complete ownership proof adopts native settlement once',
    () async {
      await seed();
      nav.push(route<void>('details'));
      await pump();
      acceptAndBegin();
      commit();
      const identity = NavigationTransactionIdentity(7, 11, 2, 2);
      nav.startNative(identity, 2, 2);
      final event = NativeNavigationEvent.settled(
        identity,
        NavigationOutcome.committed,
        3,
        0,
        [
          const NativeNavigationPresentation(
            lifetimeId: 1,
            presentationId: 1,
            rootNodeId: 101,
            presenterId: 0,
            kind: NavigationPresentation.page,
          ),
        ],
      );
      nav.settleNative(event, (entry) => 100 + entry.lifetimeId);
      nav.settleNative(event, (_) => throw StateError('Duplicate read root'));
      expect(nav.revision, 3);
      expect(nav.committed.single.lifetimeId, 1);
      expect(acknowledgements.length, 3);
      expect(disposed, isEmpty);
      nav.released(identity, [2]);
      expect(disposed, [2]);
    },
  );
  test(
    'stock picker result completes only the matching native overlay',
    () async {
      await seed();
      final picker = nav.push(
        route<TimeOfDay>(
          'clock',
          kind: nativeAndroidTimePickerPresentation((hour: 23, minute: 58)),
        ),
      );
      await pump();
      acceptAndBegin();
      commit();
      const removal = NavigationTransactionIdentity(7, 11, 2, 2);
      expect(nav.startNative(removal, 2, 2), isTrue);

      NativeNavigationEvent confirmation(NavigationTransactionIdentity id) =>
          NativeNavigationEvent.settled(
            id,
            NavigationOutcome.committed,
            3,
            0,
            const [
              NativeNavigationPresentation(
                lifetimeId: 1,
                presentationId: 1,
                rootNodeId: 101,
                presenterId: 0,
                kind: NavigationPresentation.page,
              ),
            ],
            timePickerResult: (presentationId: 2, time: (hour: 23, minute: 7)),
          );
      nav.settleNative(
        confirmation(const NavigationTransactionIdentity(6, 11, 2, 2)),
        (_) => fail('Stale session attempted to read current roots'),
      );
      expect(nav.committed.length, 2);

      nav.settleNative(
        confirmation(removal),
        (entry) => 100 + entry.lifetimeId,
      );
      nav.settleNative(
        confirmation(removal),
        (_) => fail('Duplicate settlement attempted to read roots'),
      );
      expect(await picker.result, const TimeOfDay(hour: 23, minute: 7));
      expect(acknowledgements.length, 3);
      nav.released(removal, [2]);
      expect(disposed, [2]);
    },
  );
  test(
    'stock date result is converted from a signed day to local DateTime',
    () async {
      await seed();
      final picker = nav.push(
        route<DateTime>(
          'calendar',
          kind: nativeAndroidDatePickerPresentation((
            firstDay: -1,
            lastDay: -1,
            initialDay: null,
            openDay: -1,
          )),
        ),
      );
      await pump();
      acceptAndBegin();
      commit();
      const removal = NavigationTransactionIdentity(7, 11, 2, 2);
      expect(nav.startNative(removal, 2, 2), isTrue);
      nav.settleNative(
        NativeNavigationEvent.settled(
          removal,
          NavigationOutcome.committed,
          3,
          0,
          const [
            NativeNavigationPresentation(
              lifetimeId: 1,
              presentationId: 1,
              rootNodeId: 101,
              presenterId: 0,
              kind: NavigationPresentation.page,
            ),
          ],
          datePickerResult: (presentationId: 2, day: -1),
        ),
        (entry) => 100 + entry.lifetimeId,
      );
      final date = await picker.result;
      expect(date, DateTime(1969, 12, 31));
      expect(date!.isUtc, isFalse);
      nav.released(removal, [2]);
      expect(disposed, [2]);
    },
  );
  test(
    'native cancel retains configuration, revision, result and resources',
    () async {
      await seed();
      final op = nav.push(route<int>('details'));
      await pump();
      acceptAndBegin();
      commit();
      final old = nav.committed;
      final revision = nav.revision;
      var resultDone = false;
      unawaited(op.result.then((_) => resultDone = true));
      final identity = NavigationTransactionIdentity(7, 11, 2, revision);
      expect(
        nav.startNative(identity, old.last.lifetimeId, old.last.presentationId),
        isTrue,
      );
      nav.settle(
        identity,
        NavigationOutcome.cancelled,
        actualRevision: revision,
        actualPresentations: old.map((entry) => entry.presentationId).toList(),
      );
      expect(identical(nav.committed, old), isTrue);
      expect(nav.revision, revision);
      nav.released(identity, const []);
      await pump();
      expect(resultDone, isFalse);
      expect(disposed, isEmpty);
    },
  );
  test(
    'native commit removes once without a second presentation command',
    () async {
      await seed();
      final op = nav.push(route<int>('details'));
      await pump();
      acceptAndBegin();
      commit();
      final old = nav.committed.last;
      final count = preparations.length;
      final identity = NavigationTransactionIdentity(7, 11, 2, nav.revision);
      expect(
        nav.startNative(identity, old.lifetimeId, old.presentationId),
        isTrue,
      );
      expect(
        () => nav.active!.preparationCommand((_) => 100),
        throwsA(isA<NavigationFailure>()),
      );
      nav.settle(
        identity,
        NavigationOutcome.committed,
        actualRevision: 3,
        actualPresentations: [nav.committed.first.presentationId],
      );
      nav.settle(
        identity,
        NavigationOutcome.committed,
        actualRevision: 3,
        actualPresentations: [nav.committed.first.presentationId],
      );
      expect(await op.result, isNull);
      expect(nav.committed.length, 1);
      expect(disposed, isEmpty);
      expect(acknowledgements.length, 3);
      nav.released(identity, [old.presentationId]);
      nav.released(identity, [old.presentationId]);
      expect(disposed, [old.lifetimeId]);
      expect(preparations.length, count);
    },
  );
  test('queued context-free pop cannot pop a newly pushed route', () async {
    await seed();
    nav.push(route<int>('details'));
    await pump();
    final pop = nav.pop();
    final error = expectLater(pop, throwsA(isA<NavigationFailure>()));
    acceptAndBegin();
    commit();
    await error;
    expect(nav.committed.length, 2);
    expect(preparations.length, 2);
  });
  test(
    'queued duplicate removal errors instead of removing the next route',
    () async {
      await seed();
      nav.push(route<int>('details'));
      await pump();
      acceptAndBegin();
      commit();
      final target = nav.committed.last.lifetimeId;
      final one = nav.remove(target);
      final two = nav.remove(target);
      final failure = expectLater(two, throwsA(isA<NavigationFailure>()));
      await pump();
      acceptAndBegin();
      commit();
      await one;
      await failure;
      expect(nav.committed.length, 1);
    },
  );
  test(
    'queued work starts at settlement while its release is pending',
    () async {
      // ADR-0023 (2026-11-17): settlement, not release, frees the slot.
      await seed();
      final first = nav.push(route<int>('a'));
      await pump();
      acceptAndBegin();
      final identity = nav.active!.identity;
      nav.push(route<int>('b'));
      commit(release: false);
      await first.committed;
      await pump();
      expect(preparations.length, 3);
      expect(nav.active!.identity, isNot(identity));
      expect(nav.releasing.single.identity, identity);
      nav.released(identity, const []);
      expect(nav.releasing, isEmpty);
      expect(nav.isFaulted, isFalse);
    },
  );
  test(
    'retired presentation cannot start an interaction on retained lifetime',
    () async {
      await seed();
      nav.push(route<int>('a'));
      await pump();
      acceptAndBegin();
      commit();
      final old = nav.committed.last;
      unawaited(
        nav.reconcile([
          route<Object?>('home'),
          route<int>('a', kind: NavigationPresentation.modal),
        ]),
      );
      await pump();
      acceptAndBegin();
      commit();
      expect(
        nav.startNative(
          NavigationTransactionIdentity(7, 11, 2, nav.revision),
          old.lifetimeId,
          old.presentationId,
        ),
        isFalse,
      );
      expect(nav.active, isNull);
      expect(diagnostics, isNotEmpty);
    },
  );
  test(
    'identical configuration succeeds without revision or native command',
    () async {
      await seed();
      await nav.reconcile([route<Object?>('home')]);
      expect(nav.revision, 1);
      expect(preparations.length, 1);
    },
  );
  test(
    'invalid topology is rejected before ID allocation/native work',
    () async {
      final op = nav.push(
        route<int>('bad', kind: const NavigationPresentation.sheet()),
      );
      await Future.wait([
        expectLater(op.committed, throwsA(isA<NavigationFailure>())),
        expectLater(op.result, throwsA(isA<NavigationFailure>())),
      ]);
      expect(preparations, isEmpty);
      await seed();
      expect(nav.committed.single.lifetimeId, 1);
    },
  );
  test(
    'rejected transport fails new result, retains committed state',
    () async {
      await seed();
      final op = nav.push(route<int>('a'));
      final failures = Future.wait([
        expectLater(op.committed, throwsA(isA<NavigationFailure>())),
        expectLater(op.result, throwsA(isA<NavigationFailure>())),
      ]);
      await pump();
      nav.rejected(nav.active!.identity, 'rejected');
      await failures;
      expect(nav.committed.length, 1);
      expect(nav.revision, 1);
    },
  );
  test(
    'verified rollback releases staged entries before disposal, keeps old results',
    () async {
      await seed();
      final op = nav.push(route<int>('a'));
      final failures = Future.wait([
        expectLater(op.committed, throwsA(isA<NavigationFailure>())),
        expectLater(op.result, throwsA(isA<NavigationFailure>())),
      ]);
      await pump();
      acceptAndBegin();
      final tx = nav.active!;
      nav.settle(
        tx.identity,
        NavigationOutcome.rolledBack,
        actualRevision: 1,
        actualPresentations: [nav.committed.first.presentationId],
      );
      expect(disposed, isEmpty);
      expect(nav.committed.length, 1);
      nav.released(tx.identity, tx.releasePresentationIds);
      await failures;
      expect(disposed, [2]);
      expect(nav.revision, 1);
    },
  );
  test(
    'independent rollback names the operation and restored state; a later push commits',
    () async {
      await seed();
      final op = nav.push(route<int>('a'));
      NavigationFailure? failure;
      final failed = op.committed.then<void>(
        (_) => fail('A rolled-back push must not commit'),
        onError: (Object error) => failure = error as NavigationFailure,
      );
      final resultFailed = expectLater(
        op.result,
        throwsA(isA<NavigationFailure>()),
      );
      await pump();
      acceptAndBegin();
      final tx = nav.active!;
      final incoming = tx.incomingPresentationIds.single;
      nav.settle(
        tx.identity,
        NavigationOutcome.rolledBack,
        actualRevision: 1,
        actualPresentations: [nav.committed.first.presentationId],
        nativeError: -22,
      );
      nav.released(tx.identity, tx.releasePresentationIds);
      await failed;
      await resultFailed;
      expect(failure!.outcome, NavigationOutcome.rolledBack);
      expect(failure!.isCancellation, isFalse);
      expect(
        failure!.message,
        allOf(
          contains('push of page presentation $incoming'),
          contains('transaction ${tx.identity.transactionId}'),
          contains('native error -22'),
          contains('restored at revision 1'),
        ),
      );

      // Recovery restored a usable committed state.
      final next = nav.push(route<int>('b'));
      await pump();
      acceptAndBegin();
      commit();
      await next.committed;
      expect(nav.committed, hasLength(2));
      expect(nav.revision, 2);
    },
  );
  test(
    'platform cancellation of a push is reported as a cancellation',
    () async {
      await seed();
      final op = nav.push(route<int>('a'));
      NavigationFailure? failure;
      final failed = op.committed.then<void>(
        (_) => fail('A cancelled push must not commit'),
        onError: (Object error) => failure = error as NavigationFailure,
      );
      unawaited(op.result.then<void>((_) {}, onError: (_) {}));
      await pump();
      acceptAndBegin();
      final tx = nav.active!;
      nav.settle(
        tx.identity,
        NavigationOutcome.cancelled,
        actualRevision: 1,
        actualPresentations: [nav.committed.first.presentationId],
      );
      nav.released(tx.identity, tx.releasePresentationIds);
      await failed;
      expect(failure!.isCancellation, isTrue);
      expect(failure!.message, contains('was cancelled by the platform'));
      expect(failure!.message, isNot(contains('failed')));
      expect(nav.revision, 1);
    },
  );
  test(
    'unproven divergence faults and retains all referenced resources',
    () async {
      await seed();
      final op = nav.push(route<int>('a'));
      final errors = Future.wait([
        expectLater(op.committed, throwsA(isA<NavigationFailure>())),
        expectLater(op.result, throwsA(isA<NavigationFailure>())),
      ]);
      await pump();
      acceptAndBegin();
      nav.fault('lost terminal acknowledgement');
      await errors;
      expect(nav.isFaulted, isTrue);
      expect(disposed, isEmpty);
      expect(nav.active, isNotNull);
      await expectLater(nav.pop(), throwsA(isA<NavigationFailure>()));
    },
  );
  test(
    'wrong epoch and unknown transaction cannot mutate committed state',
    () async {
      await seed();
      final before = nav.committed;
      nav.settle(
        const NavigationTransactionIdentity(6, 11, 3, 1),
        NavigationOutcome.committed,
        actualRevision: 2,
        actualPresentations: const [],
      );
      nav.settle(
        const NavigationTransactionIdentity(7, 11, 999, 1),
        NavigationOutcome.committed,
        actualRevision: 2,
        actualPresentations: const [],
      );
      expect(identical(before, nav.committed), isTrue);
      expect(nav.revision, 1);
      expect(diagnostics.length, 1);
    },
  );
  test('release with incorrect retired IDs faults without disposal', () async {
    await seed();
    nav.push(route<int>('a'));
    await pump();
    acceptAndBegin();
    commit();
    final pop = nav.pop();
    await pump();
    acceptAndBegin();
    commit(release: false);
    await pop;
    nav.released(nav.releasing.single.identity, [999]);
    expect(nav.isFaulted, isTrue);
    expect(disposed, isEmpty);
  });
  test(
    'new imperative intent supersedes older queued router generation',
    () async {
      await seed();
      nav.push(route<int>('a'));
      await pump();
      final generation = nav.newRouterIntent();
      final routing = nav.reconcile([
        route<Object?>('home'),
        route<int>('r'),
      ], routerGeneration: generation);
      final failure = expectLater(routing, throwsA(isA<NavigationFailure>()));
      nav.push(route<int>('b'));
      acceptAndBegin();
      commit();
      await failure;
      await pump();
      expect(nav.active!.desired.last.spec.key, const ValueKey('b'));
    },
  );
  test(
    'accepted preparation can roll back before visible transition begins',
    () async {
      await seed();
      final op = nav.push(route<int>('a'));
      final failures = Future.wait([
        expectLater(op.committed, throwsA(isA<NavigationFailure>())),
        expectLater(op.result, throwsA(isA<NavigationFailure>())),
      ]);
      await pump();
      final tx = nav.active!;
      nav.accepted(tx.identity);
      nav.settle(
        tx.identity,
        NavigationOutcome.rolledBack,
        actualRevision: 1,
        actualPresentations: [nav.committed.first.presentationId],
      );
      expect(nav.isFaulted, isFalse);
      expect(disposed, isEmpty);
      nav.released(tx.identity, tx.releasePresentationIds);
      await failures;
      expect(disposed, [2]);
    },
  );
  test('new metrics invalidate content readiness before begin', () async {
    final op = nav.push(route<int>('home'));
    await pump();
    final tx = nav.active!;
    final presentation = tx.desired.single.presentationId;
    nav.accepted(tx.identity);
    expect(nav.contentCommitted(tx.identity, presentation, 1), isFalse);
    expect(
      nav.measured(
        tx.identity,
        presentation,
        1,
        const MediaQueryData(size: Size(300, 400)),
      ),
      isTrue,
    );
    expect(nav.contentCommitted(tx.identity, presentation, 1), isTrue);
    expect(tx.isContentReady, isTrue);
    nav.measured(
      tx.identity,
      presentation,
      2,
      const MediaQueryData(size: Size(400, 300)),
    );
    expect(tx.isContentReady, isFalse);
    expect(nav.contentCommitted(tx.identity, presentation, 1), isFalse);
    expect(
      nav.measured(
        tx.identity,
        presentation,
        1,
        const MediaQueryData(size: Size(300, 400)),
      ),
      isFalse,
    );
    expect(nav.contentCommitted(tx.identity, presentation, 2), isTrue);
    nav.began(tx.identity);
    commit();
    await op.committed;
  });
  test(
    'visible begin without measured committed content faults and retains resources',
    () async {
      final op = nav.push(route<int>('home'));
      final failures = Future.wait([
        expectLater(op.committed, throwsA(isA<NavigationFailure>())),
        expectLater(op.result, throwsA(isA<NavigationFailure>())),
      ]);
      await pump();
      final tx = nav.active!;
      nav.accepted(tx.identity);
      nav.began(tx.identity);
      await failures;
      expect(nav.isFaulted, isTrue);
      expect(disposed, isEmpty);
    },
  );
  test(
    'changing overlay presenter retains lifetime but replaces presentation',
    () async {
      await seed();
      nav.push(route<int>('page'));
      await pump();
      acceptAndBegin();
      commit();
      final page = nav.committed.last;
      final sheet = nav.push(
        route<int>('sheet', kind: const NavigationPresentation.sheet()),
      );
      await pump();
      acceptAndBegin();
      commit();
      final old = nav.committed.last;
      final removing = nav.remove(page.lifetimeId);
      await pump();
      final next = nav.active!.desired.last;
      expect(next.lifetimeId, old.lifetimeId);
      expect(next.presentationId, isNot(old.presentationId));
      acceptAndBegin();
      commit();
      await removing;
      final pop = nav.pop(9);
      await pump();
      acceptAndBegin();
      commit();
      await pop;
      expect(await sheet.result, 9);
    },
  );
  test(
    'failed acknowledgement after adoption does not settle the new route result',
    () async {
      nav = NavigationTransactions(
        epoch: 7,
        navigatorId: 11,
        prepare: preparations.add,
        acknowledge: (tx) {
          throw StateError('bridge unavailable');
        },
        dispose: (entry) => disposed.add(entry.lifetimeId),
        diagnostic: diagnostics.add,
      );
      final op = nav.push(route<int>('home'));
      var resultDone = false;
      unawaited(
        op.result.then(
          (_) {
            resultDone = true;
          },
          onError: (Object error) {
            resultDone = true;
          },
        ),
      );
      await pump();
      acceptAndBegin();
      commit(release: false);
      await op.committed;
      await pump();
      expect(nav.isFaulted, isTrue);
      expect(nav.committed.length, 1);
      expect(resultDone, isFalse);
      expect(disposed, isEmpty);
    },
  );
  test(
    'all incoming routes require their own measurements and attachment',
    () async {
      final operation = nav.reconcile([
        route<Object?>('home'),
        route<int>('a'),
      ]);
      await pump();
      final tx = nav.active!;
      nav.accepted(tx.identity);
      final presentations = tx.incomingPresentationIds.toList();
      nav.measured(
        tx.identity,
        presentations[0],
        1,
        const MediaQueryData(size: Size(320, 480)),
      );
      nav.contentCommitted(tx.identity, presentations[0], 1);
      expect(tx.isContentReady, isFalse);
      nav.measured(
        tx.identity,
        presentations[1],
        1,
        const MediaQueryData(size: Size(320, 480)),
      );
      nav.contentCommitted(tx.identity, presentations[1], 1);
      expect(tx.isContentReady, isTrue);
      nav.began(tx.identity);
      commit();
      await operation;
    },
  );
  test(
    'queued push revalidates and cannot silently dismiss an overlay',
    () async {
      await seed();
      final sheet = nav.push(
        route<int>('sheet', kind: const NavigationPresentation.sheet()),
      );
      await pump();
      final next = nav.push(route<int>('later'));
      final errors = Future.wait([
        expectLater(next.committed, throwsA(isA<NavigationFailure>())),
        expectLater(next.result, throwsA(isA<NavigationFailure>())),
      ]);
      acceptAndBegin();
      commit();
      await sheet.committed;
      await errors;
      expect(nav.committed.last.spec.key, const ValueKey('sheet'));
      expect(preparations.length, 2);
    },
  );
  test(
    'incompatible declarative suffix replaces lifetimes after the shared prefix',
    () async {
      await seed();
      final first = nav.push(route<int>('a'));
      await pump();
      acceptAndBegin();
      commit();
      final second = nav.push(route<int>('b'));
      await pump();
      acceptAndBegin();
      commit();
      final before = nav.committed;
      final update = nav.reconcile([
        route<Object?>('home'),
        route<int>('a', type: DateTime),
        route<int>('b'),
      ]);
      await pump();
      final staged = nav.active!.desired;
      expect(staged[0].lifetimeId, before[0].lifetimeId);
      expect(staged[0].presentationId, before[0].presentationId);
      expect(staged[1].lifetimeId, greaterThan(before[2].lifetimeId));
      expect(staged[2].lifetimeId, greaterThan(staged[1].lifetimeId));
      acceptAndBegin();
      commit();
      await update;
      expect(await first.result, isNull);
      expect(await second.result, isNull);
      expect(disposed, [before[1].lifetimeId, before[2].lifetimeId]);
    },
  );
  test(
    'result callback observes adoption and queues reentrant work until release',
    () async {
      await seed();
      final child = nav.push(route<int>('a'));
      await pump();
      acceptAndBegin();
      commit();
      NavigationOperation<int>? next;
      unawaited(
        child.result.then((value) {
          expect(nav.committed.length, 1);
          expect(nav.revision, 3);
          next = nav.push(route<int>('next'));
        }),
      );
      final pop = nav.pop(3);
      await pump();
      acceptAndBegin();
      final tx = nav.active!;
      commit(release: false);
      await pop;
      await pump();
      expect(next, isNotNull);
      // The reentrant push starts at settlement, before the pop's release.
      expect(nav.releasing.single, same(tx));
      expect(nav.active!.sourceRevision, 3);
      nav.released(tx.identity, tx.releasePresentationIds);
      await pump();
      expect(nav.releasing, isEmpty);
      expect(nav.active!.identity.baseRevision, 3);
      acceptAndBegin();
      commit();
      await next!.committed;
    },
  );
  test(
    'claimed commit with a wrong native projection faults without adoption',
    () async {
      await seed();
      final before = nav.committed;
      final op = nav.push(route<int>('a'));
      final errors = Future.wait([
        expectLater(op.committed, throwsA(isA<NavigationFailure>())),
        expectLater(op.result, throwsA(isA<NavigationFailure>())),
      ]);
      await pump();
      acceptAndBegin();
      nav.settle(
        nav.active!.identity,
        NavigationOutcome.committed,
        actualRevision: 2,
        actualPresentations: [before.first.presentationId],
      );
      await errors;
      expect(nav.isFaulted, isTrue);
      expect(identical(nav.committed, before), isTrue);
      expect(disposed, isEmpty);
    },
  );

  test(
    'decoded metrics schedule content without prematurely committing it',
    () async {
      final operation = nav.push(route<void>('home'));
      await pump();
      final tx = nav.active!;
      final entry = tx.desired.single;
      nav.accepted(tx.identity);
      final event = NativeNavigationEvent.metrics(
        tx.identity,
        entry.presentationId,
        1,
        const NativeEnvironmentSnapshot(
          logicalWidth: 280,
          logicalHeight: 360,
          devicePixelRatio: 2,
          paddingLeft: 1,
          paddingTop: 2,
          paddingRight: 3,
          paddingBottom: 4,
          viewPaddingLeft: 5,
          viewPaddingTop: 6,
          viewPaddingRight: 7,
          viewPaddingBottom: 8,
          viewInsetsLeft: 0,
          viewInsetsTop: 0,
          viewInsetsRight: 0,
          viewInsetsBottom: 90,
          systemGestureInsetsLeft: 11,
          systemGestureInsetsTop: 12,
          systemGestureInsetsRight: 13,
          systemGestureInsetsBottom: 14,
          textScaleFactor: 1.25,
          orientation: 0,
          textDirection: 1,
        ),
      );
      expect(nav.handleNativeEvent(event, (_) => 100), isTrue);
      expect(nav.handleNativeEvent(event, (_) => 100), isFalse);
      final environment = tx.measuredEnvironment(entry.presentationId)!;
      expect(environment.size, const Size(280, 360));
      expect(environment.padding, const EdgeInsets.fromLTRB(1, 2, 3, 4));
      expect(environment.viewPadding, const EdgeInsets.fromLTRB(5, 6, 7, 8));
      expect(environment.viewInsets.bottom, 90);
      expect(
        environment.systemGestureInsets,
        const EdgeInsets.fromLTRB(11, 12, 13, 14),
      );
      expect(environment.textScaleFactor, 1.25);
      expect(environment.devicePixelRatio, 2);
      expect(tx.isContentReady, isFalse);
      expect(nav.committed, isEmpty);
      nav.contentCommitted(tx.identity, entry.presentationId, 1);
      nav.handleNativeEvent(
        NativeNavigationEvent.began(tx.identity),
        (_) => 100,
      );
      final settled = NativeNavigationEvent.settled(
        tx.identity,
        NavigationOutcome.committed,
        1,
        0,
        [
          NativeNavigationPresentation(
            lifetimeId: entry.lifetimeId,
            presentationId: entry.presentationId,
            rootNodeId: 100,
            presenterId: 0,
            kind: NavigationPresentation.page,
          ),
        ],
      );
      nav.handleNativeEvent(settled, (_) => 100);
      nav.handleNativeEvent(settled, (_) => 100);
      expect(acknowledgements.length, 1);
      await operation.committed;
      nav.handleNativeEvent(
        NativeNavigationEvent.released(tx.identity, []),
        (_) => 100,
      );
      expect(nav.active, isNull);
    },
  );

  test(
    'decoded stale faults and status cannot alter the current transaction',
    () async {
      nav.push(route<void>('home'));
      await pump();
      final tx = nav.active!;
      nav.handleNativeEvent(
        NativeNavigationEvent.fault(
          NavigationTransactionIdentity(6, 11, tx.identity.transactionId, 0),
          -21,
        ),
        (_) => 100,
      );
      nav.handleNativeEvent(
        NativeNavigationEvent.status(
          tx.identity,
          NativeNavigationPhase.released,
        ),
        (_) => 100,
      );
      expect(nav.isFaulted, isFalse);
      expect(identical(nav.active, tx), isTrue);
      expect(nav.committed, isEmpty);
      expect(disposed, isEmpty);
      acceptAndBegin();
      commit();
    },
  );

  test(
    'decoded native cancellation retains committed entries until release',
    () async {
      await seed();
      final pushed = nav.push(route<void>('second'));
      await pump();
      acceptAndBegin();
      commit();
      await pushed.committed;
      final before = nav.committed;
      const id = NavigationTransactionIdentity(7, 11, 2, 2);
      nav.handleNativeEvent(
        NativeNavigationEvent.start(
          id,
          before.last.lifetimeId,
          before.last.presentationId,
        ),
        (e) => e.lifetimeId + 100,
      );
      expect(nav.active!.native, isTrue);
      final event =
          NativeNavigationEvent.settled(id, NavigationOutcome.cancelled, 2, 0, [
            for (final e in before)
              NativeNavigationPresentation(
                lifetimeId: e.lifetimeId,
                presentationId: e.presentationId,
                rootNodeId: e.lifetimeId + 100,
                presenterId: 0,
                kind: NavigationPresentation.page,
              ),
          ]);
      nav.handleNativeEvent(event, (e) => e.lifetimeId + 100);
      expect(identical(nav.committed, before), isTrue);
      expect(disposed, isEmpty);
      nav.handleNativeEvent(
        NativeNavigationEvent.released(id, []),
        (e) => e.lifetimeId + 100,
      );
      expect(nav.active, isNull);
      nav.handleNativeEvent(NativeNavigationEvent.fault(id, -21), (_) => 0);
      expect(nav.isFaulted, isFalse);
    },
  );
}
