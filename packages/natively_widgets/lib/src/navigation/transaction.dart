import 'dart:async';

import 'package:natively_foundation/natively_foundation.dart';

import 'package:natively_native_model/natively_native_model.dart';

import '../media_query.dart';
import '../native_environment.dart';

import '../time_of_day.dart';
import 'civil_day.dart';

export 'package:natively_native_model/natively_native_model.dart'
    show
        NavigationTransactionIdentity,
        NavigationPresentation,
        NavigationOutcome;

/// Internal configuration. Public route APIs are admitted separately.
class NavigationRouteSpec<T> {
  const NavigationRouteSpec({
    required this.key,
    required this.compatibility,
    required this.presentation,
  });
  final Key key;
  final Type compatibility;
  final NavigationPresentation presentation;
  Type get resultType => T;
  Object? get routeConfiguration => null;
  bool get selectsPresentationFromRoot => false;
  Object? get presentationSelectionError => null;
  bool acceptsStockAction(int index) {
    final actions = presentation.stockDialog!.actions;
    return index >= 0 && index < actions.length && actions[index].enabled;
  }

  Object? stockDialogResult(int action, String? input) => null;
  bool accepts(Object? value) => value == null || value is T;
  _Result<T> _createResult() => _Result<T>();
}

class NavigationFailure implements Exception {
  const NavigationFailure(this.message, {this.outcome}) : _reported = false;

  const NavigationFailure._reported(this.message, {this.outcome})
    : _reported = true;

  final String message;
  final bool _reported;

  /// The native settlement that ended the operation, when it ended there.
  /// [NavigationOutcome.cancelled] is an ordinary platform cancellation;
  /// [NavigationOutcome.rolledBack] is a failure after which the previous
  /// navigation state was restored.
  final NavigationOutcome? outcome;

  bool get isCancellation => outcome == NavigationOutcome.cancelled;

  @override
  String toString() => 'NavigationFailure: $message';
}

bool isReportedNavigationFailure(Object error) =>
    error is NavigationFailure && error._reported;

class _Result<T> {
  final completer = Completer<T?>();
  void complete(Object? value) {
    if (!completer.isCompleted) completer.complete(value as T?);
  }

  void fail(Object error, [StackTrace? stack]) {
    if (!completer.isCompleted) completer.completeError(error, stack);
  }
}

class NavigationEntry {
  NavigationEntry._(
    this.spec,
    this.lifetimeId,
    this.presentationId,
    this._result,
  );
  final NavigationRouteSpec<Object?> spec;
  final int lifetimeId;
  final int presentationId;
  final _Result<Object?> _result;

  /// Completes when this logical route leaves committed navigation state.
  Future<Object?> get popped => _result.completer.future;
}

class NavigationOperation<T> {
  NavigationOperation._(this.committed, this.result);
  final Future<void> committed;
  final Future<T?> result;
}

class _Operation {
  _Operation(
    this.build, {
    this.result,
    this.routerGeneration,
    this.validateRequest,
    this.popValue,
    this.isPop = false,
    this.whenReady,
  });
  final List<NavigationEntry> Function()? build;
  final Future<void> Function()? whenReady;
  final _Result<Object?>? result;
  final int? routerGeneration;
  final bool Function()? validateRequest;
  final Object? popValue;
  final bool isPop;
  late final int operationId;
  late final int sourceRevision;
  final done = Completer<void>();
  void fail(Object error, [StackTrace? stack]) {
    if (!done.isCompleted) done.completeError(error, stack);
    result?.fail(error, stack);
  }
}

class NavigationTransaction {
  NavigationTransaction._(
    this.identity,
    this.before,
    List<NavigationEntry> desired,
    this._operation, {
    this.native = false,
  }) : desired = List.unmodifiable(desired);
  final NavigationTransactionIdentity identity;
  final List<NavigationEntry> before;
  final List<NavigationEntry> desired;
  final bool native;
  bool get isPop => native || (_operation?.isPop ?? false);
  int? get operationId => _operation?.operationId;
  int get sourceRevision => _operation?.sourceRevision ?? identity.baseRevision;
  final _Operation? _operation;
  bool _accepted = false;
  bool _began = false;
  bool _contentFailed = false;
  bool _contentWasReady = false;
  bool _abandonedStagedInitialPage = false;
  ({Object exception, StackTrace stack})? _stagedContentFailure;
  NavigationOutcome? _outcome;
  bool get needsPreparation => !native && !_accepted && _outcome == null;
  bool get isPreparing =>
      !native &&
      _accepted &&
      !_began &&
      _outcome == null &&
      !_abandonedStagedInitialPage;
  NavigationOutcome? get outcome => _outcome;
  bool get acknowledgesFailedDestination =>
      _contentFailed && _outcome == NavigationOutcome.rolledBack;
  final _metrics =
      <int, ({int generation, MediaQueryData environment, bool ready})>{};
  Iterable<int> get incomingPresentationIds => desired
      .where(
        (entry) =>
            !before.any((old) => old.presentationId == entry.presentationId),
      )
      .map((entry) => entry.presentationId);
  bool get isContentReady =>
      incomingMeasuredPresentationIds.every(isPresentationContentReady);
  Iterable<int> get incomingMeasuredPresentationIds =>
      incomingPresentationIds.where(
        (id) =>
            desired
                .firstWhere((entry) => entry.presentationId == id)
                .spec
                .presentation
                .stockDialog ==
            null,
      );
  bool isPresentationContentReady(int presentationId) =>
      _metrics[presentationId]?.ready ?? false;
  MediaQueryData? measuredEnvironment(int presentationId) =>
      _metrics[presentationId]?.environment;

  int? measuredGeneration(int presentationId) =>
      _metrics[presentationId]?.generation;

  /// Projects only changed ownership into the ordinary mutation batch. Root IDs
  /// are supplied by materialization; this method never allocates native nodes.
  NativeNavigationCommand preparationCommand(
    int Function(NavigationEntry entry) rootNodeId, {
    NavigationPresentation Function(NavigationPresentation)?
    projectPresentation,
  }) {
    if (native) {
      throw const NavigationFailure('Native interaction cannot replay prepare');
    }
    final retainedLifetimes = desired.map((entry) => entry.lifetimeId).toSet();
    final oldByLifetime = {for (final entry in before) entry.lifetimeId: entry};
    final edits = <NativeNavigationEdit>[];
    for (var index = before.length - 1; index >= 0; index--) {
      final old = before[index];
      if (!retainedLifetimes.contains(old.lifetimeId)) {
        edits.add(
          NativeNavigationEdit.remove(
            index: index,
            lifetimeId: old.lifetimeId,
            presentationId: old.presentationId,
          ),
        );
      }
    }
    for (var index = 0; index < desired.length; index++) {
      final entry = desired[index];
      final old = oldByLifetime[entry.lifetimeId];
      if (old?.presentationId == entry.presentationId) continue;
      final root = rootNodeId(entry);
      if (root <= 0) {
        throw const NavigationFailure('Route root has not been materialized');
      }
      final presentation = NativeNavigationPresentation(
        lifetimeId: entry.lifetimeId,
        presentationId: entry.presentationId,
        rootNodeId: root,
        presenterId: entry.spec.presentation == NavigationPresentation.page
            ? 0
            : desired[index - 1].presentationId,
        kind:
            projectPresentation?.call(entry.spec.presentation) ??
            entry.spec.presentation,
      );
      edits.add(
        old == null
            ? NativeNavigationEdit.insert(
                index: index,
                presentation: presentation,
              )
            : NativeNavigationEdit.replacePresentation(
                index: index,
                presentationId: old.presentationId,
                presentation: presentation,
              ),
      );
    }
    return NativeNavigationCommand.prepare(identity, edits);
  }

  List<int> get releasePresentationIds {
    if (_outcome == null) return const [];
    final retiring = _outcome == NavigationOutcome.committed ? before : desired;
    final retained = _outcome == NavigationOutcome.committed ? desired : before;
    final ids = retained.map((e) => e.presentationId).toSet();
    return List.unmodifiable(
      retiring
          .where((e) => !ids.contains(e.presentationId))
          .map((e) => e.presentationId),
    );
  }
}

/// Logical transaction authority only. Preparation and release are supplied by
/// the existing mutation/runtime pipeline; transport acceptance is not adoption.
class NavigationTransactions {
  NavigationTransactions({
    required this.epoch,
    required this.navigatorId,
    required this.prepare,
    this.projectPresentation,
    required this.acknowledge,
    this.retireNavigator,
    this.queryRetirementStatus,
    this.retired,
    required this.dispose,
    required this.diagnostic,
    this.reportRollback,
    this.reportException,
  });

  /// Removes unsupported inactive fields at the native ABI boundary.
  final NavigationPresentation Function(NavigationPresentation)?
  projectPresentation;
  final int epoch;
  final int navigatorId;
  final void Function(NavigationTransaction) prepare;
  final void Function(NavigationTransaction) acknowledge;
  final void Function(NavigationTransactionIdentity)? retireNavigator;
  final void Function(NavigationTransactionIdentity)? queryRetirementStatus;
  final void Function()? retired;
  final void Function(NavigationEntry) dispose;
  final void Function(String) diagnostic;
  final void Function(String)? reportRollback;
  final void Function(String, Object, StackTrace)? reportException;
  List<NavigationEntry> _committed = const [];
  List<NavigationEntry> get committed => _committed;
  int _revision = 0;
  int get revision => _revision;
  NavigationTransaction? _active;
  NavigationTransaction? get active => _active;

  // Settled transactions awaiting native release proof. Settlement ends a
  // transaction's ownership of the slot (ADR-0023, 2026-11-17): the stack is
  // final, so the next native Back or queued operation may start; release only
  // disposes that transaction's exits once native proof arrives.
  final _releasing = <NavigationTransactionIdentity, NavigationTransaction>{};

  /// Settled transactions whose exits still await native release proof.
  Iterable<NavigationTransaction> get releasing => _releasing.values;

  bool isReleasing(NavigationTransaction transaction) =>
      identical(_releasing[transaction.identity], transaction);
  bool get hasPendingTransactions => _active != null || _queue.isNotEmpty;
  bool _isFaulted = false;
  bool get isFaulted => _isFaulted;
  bool _retiring = false;
  bool get isRetiring => _retiring;
  bool _retirementDependenciesReleased = true;
  NavigationTransactionIdentity? _retirementRequest;
  NavigationTransactionIdentity? get retirementRequest => _retirementRequest;
  List<int>? _retirementPresentations;
  bool _retirementFinished = false;
  bool _retirementWithoutNativeOwner = false;
  bool get canPop => committed.length > 1;
  int _lifetime = 0,
      _presentation = 0,
      _transaction = -1,
      _routerGeneration = 0;
  int _lastNativeTransaction = 0;
  int _nextOperation = 0;
  final _queue = <_Operation>[];
  final _finished = <NavigationTransactionIdentity>{};
  // Native containers retain their preparation identity when reporting later
  // layout/IME changes. Their lifetime extends past that transaction's release.
  final _presentationOrigins = <int, NavigationTransactionIdentity>{};
  final _environments =
      <
        int,
        ({
          int generation,
          MediaQueryData environment,
          TextDirection? direction,
          ({double width, double height})? offer,
          bool belowBarPrimaryScroll,
        })
      >{};
  bool _scheduled = false;

  MediaQueryData? measuredEnvironment(int presentationId) =>
      _environments[presentationId]?.environment;
  ({double width, double height})? measuredLayoutOffer(int presentationId) =>
      _environments[presentationId]?.offer;
  int? measuredGeneration(int presentationId) =>
      _environments[presentationId]?.generation;
  TextDirection? measuredTextDirection(int presentationId) =>
      _environments[presentationId]?.direction;
  bool measuredBelowBarPrimaryScroll(int presentationId) =>
      _environments[presentationId]?.belowBarPrimaryScroll ?? false;

  NavigationTransactionIdentity? presentationOrigin(int presentationId) =>
      _presentationOrigins[presentationId];

  NativeNavigationCommand? recordContentFailure(
    int presentationId, {
    ({Object exception, StackTrace stack})? stagedFailure,
    bool requestPageRollback = false,
  }) {
    final transaction = _active;
    if (transaction == null ||
        !transaction.isPreparing ||
        !transaction.incomingPresentationIds.contains(presentationId)) {
      return null;
    }
    if (requestPageRollback) {
      final before = transaction.before;
      final desired = transaction.desired;
      final generation = transaction.measuredGeneration(presentationId);
      if (stagedFailure != null ||
          transaction._contentFailed ||
          generation == null ||
          before.length != 1 ||
          desired.length != 2 ||
          before.single.lifetimeId != desired.first.lifetimeId ||
          before.single.presentationId != desired.first.presentationId ||
          before.single.spec.presentation != NavigationPresentation.page ||
          desired.last.spec.presentation != NavigationPresentation.page) {
        return null;
      }
      transaction._contentFailed = true;
      return NativeNavigationCommand.failPreparation(
        transaction.identity,
        presentationId,
        generation,
      );
    }
    if (stagedFailure == null) {
      transaction._contentFailed = true;
    } else if (!transaction._contentWasReady) {
      transaction._stagedContentFailure ??= stagedFailure;
    }
    return null;
  }

  bool blocksFailedLayoutRetry(int presentationId) {
    bool ownsFailure(NavigationTransaction tx) =>
        tx._contentFailed &&
        tx.incomingPresentationIds.contains(presentationId);

    final active = _active;
    return (active != null && ownsFailure(active)) ||
        _releasing.values.any(ownsFailure);
  }

  bool abandonFailedStagedInitialPage({
    required int navigatorId,
    required int presentationId,
  }) {
    final tx = _active;
    final failure = tx?._stagedContentFailure;
    if (tx == null ||
        failure == null ||
        tx.identity.navigatorId != navigatorId ||
        !tx.isPreparing ||
        _isFaulted ||
        _retiring ||
        committed.isNotEmpty ||
        _releasing.isNotEmpty ||
        _queue.isNotEmpty ||
        tx.before.isNotEmpty ||
        tx.desired.length != 1 ||
        tx.desired.single.spec.presentation != NavigationPresentation.page ||
        tx.desired.single.presentationId != presentationId) {
      return false;
    }

    _retiring = true;
    tx._abandonedStagedInitialPage = true;
    tx._stagedContentFailure = null;
    _fail(
      tx,
      NavigationFailure._reported(
        'The application replaced the staged initial page after a '
        '${failure.exception.runtimeType} during preparation.',
      ),
      failure.stack,
    );
    return true;
  }

  bool hasFailedStagedInitialPage(int presentationId) {
    final tx = _active;
    return tx != null &&
        tx.isPreparing &&
        tx._stagedContentFailure != null &&
        tx.before.isEmpty &&
        tx.desired.length == 1 &&
        tx.desired.single.presentationId == presentationId &&
        tx.desired.single.spec.presentation == NavigationPresentation.page;
  }

  int newRouterIntent() => ++_routerGeneration;
  int get routerGeneration => _routerGeneration;

  NavigationOperation<T> push<T>(NavigationRouteSpec<T> spec) =>
      _insert(spec, null);
  NavigationOperation<T> replace<T>(
    int lifetime,
    NavigationRouteSpec<T> spec,
  ) => _insert(spec, lifetime);
  NavigationOperation<T> replaceTail<T>(
    int lifetime,
    NavigationRouteSpec<T> spec, {
    int? routerGeneration,
    bool Function()? validateRequest,
  }) => _insert(
    spec,
    lifetime,
    requireTail: true,
    routerGeneration: routerGeneration,
    validateRequest: validateRequest,
  );

  NavigationOperation<T> _insert<T>(
    NavigationRouteSpec<T> spec,
    int? target, {
    bool requireTail = false,
    int? routerGeneration,
    bool Function()? validateRequest,
  }) {
    if (routerGeneration == null) ++_routerGeneration;
    final result = spec._createResult();
    final op = _Operation(
      () {
        final specs = committed.map((e) => e.spec).toList();
        final index = target == null
            ? specs.length
            : committed.indexWhere((e) => e.lifetimeId == target);
        if (index < 0) {
          throw const NavigationFailure(
            'Replacement target is no longer committed',
          );
        }
        if (requireTail && index != specs.length - 1) {
          throw const NavigationFailure(
            'Replacement target is no longer the committed top route',
          );
        }
        if (target == null) {
          specs.add(spec);
        } else {
          specs[index] = spec;
        }
        _validate(specs);
        final entry = NavigationEntry._(
          spec,
          ++_lifetime,
          ++_presentation,
          result,
        );
        final entries = committed.toList();
        if (target == null) {
          entries.add(entry);
        } else {
          entries[index] = entry;
        }
        return _presenters(entries);
      },
      result: result,
      routerGeneration: routerGeneration,
      validateRequest: validateRequest,
    );
    _enqueue(op);
    return NavigationOperation._(op.done.future, result.completer.future);
  }

  Future<void> pop([Object? result]) {
    ++_routerGeneration;
    final target = committed.isEmpty ? null : committed.last.lifetimeId;
    final op = _Operation(
      () {
        if (!canPop || committed.last.lifetimeId != target) {
          throw const NavigationFailure(
            'Pop target is no longer the committed top route',
          );
        }
        if (!committed.last.spec.accepts(result)) {
          throw const NavigationFailure('Pop result has an incompatible type');
        }
        return committed.sublist(0, committed.length - 1);
      },
      popValue: result,
      isPop: true,
    );
    _enqueue(op);
    return op.done.future;
  }

  Future<void> remove(int lifetime) {
    ++_routerGeneration;
    final op = _Operation(() {
      if (!committed.any((e) => e.lifetimeId == lifetime)) {
        throw const NavigationFailure('Removal target is no longer committed');
      }
      final entries = committed.where((e) => e.lifetimeId != lifetime).toList();
      _validate(entries.map((e) => e.spec).toList());
      return _presenters(entries);
    });
    _enqueue(op);
    return op.done.future;
  }

  Future<void> reconcile(
    List<NavigationRouteSpec<Object?>> configuration, {
    int? routerGeneration,
    bool Function()? validateRequest,
  }) {
    if (routerGeneration == null) ++_routerGeneration;
    final specs = List<NavigationRouteSpec<Object?>>.of(configuration);
    final op = _Operation(
      () {
        _validate(specs);
        var prefix = true;
        final entries = <NavigationEntry>[];
        for (var i = 0; i < specs.length; i++) {
          final spec = specs[i];
          final old = i < committed.length ? committed[i] : null;
          prefix =
              prefix &&
              old != null &&
              old.spec.key == spec.key &&
              old.spec.compatibility == spec.compatibility &&
              old.spec.resultType == spec.resultType;
          if (prefix &&
              old.spec.presentation.isSheet &&
              spec.presentation.isSheet &&
              old.spec.presentation != spec.presentation) {
            throw const NavigationFailure(
              'Sheet options are immutable for a retained route. Remove the route '
              'and create a new logical route to change its options.',
            );
          }
          if (prefix) {
            entries.add(
              NavigationEntry._(
                spec,
                old.lifetimeId,
                old.spec.presentation == spec.presentation
                    ? old.presentationId
                    : ++_presentation,
                old._result,
              ),
            );
          } else {
            final result = spec._createResult();
            // Declarative routes have no caller awaiting a result Future.
            result.completer.future.then<void>(
              (_) {},
              onError: (Object error) {},
            );
            entries.add(
              NavigationEntry._(spec, ++_lifetime, ++_presentation, result),
            );
          }
        }
        return _presenters(entries);
      },
      routerGeneration: routerGeneration,
      validateRequest: validateRequest,
    );
    _enqueue(op);
    return op.done.future;
  }

  /// Revalidates a routed intent at its turn in the existing transaction queue.
  /// The callback reads the committed stack after the preceding native outcome
  /// and submits its normal reconciliation through this same owner.
  Future<void> whenReadyForRouterIntent(
    int routerGeneration,
    Future<void> Function() resume,
  ) {
    final op = _Operation(
      null,
      routerGeneration: routerGeneration,
      whenReady: resume,
    );
    _enqueue(op);
    return op.done.future;
  }

  List<NavigationEntry> _presenters(List<NavigationEntry> entries) {
    if (entries.last.spec.presentation == NavigationPresentation.page) {
      return entries;
    }
    final overlay = entries.last;
    final oldIndex = committed.indexWhere(
      (e) => e.lifetimeId == overlay.lifetimeId,
    );
    if (oldIndex > 0 &&
        committed[oldIndex].presentationId == overlay.presentationId &&
        committed[oldIndex - 1].presentationId !=
            entries[entries.length - 2].presentationId) {
      entries[entries.length - 1] = NavigationEntry._(
        overlay.spec,
        overlay.lifetimeId,
        ++_presentation,
        overlay._result,
      );
    }
    return entries;
  }

  void _validate(List<NavigationRouteSpec<Object?>> specs) {
    if (specs.isEmpty ||
        specs.first.presentation != NavigationPresentation.page) {
      throw const NavigationFailure('Navigation requires a base page');
    }
    final keys = <Key>{};
    for (var i = 0; i < specs.length; i++) {
      if (!keys.add(specs[i].key)) {
        throw const NavigationFailure('Duplicate route key');
      }
      if (i != specs.length - 1 &&
          specs[i].presentation != NavigationPresentation.page) {
        throw const NavigationFailure('Only one terminal overlay is permitted');
      }
    }
  }

  void _enqueue(_Operation op) {
    op.operationId = ++_nextOperation;
    op.sourceRevision = revision;
    if (_retiring) {
      op.fail(const NavigationFailure('Navigator is retiring'));
      return;
    }
    _queue.add(op);
    _schedule();
  }

  /// Begins the lifetime-only release protocol when this Navigator leaves the
  /// committed Element tree. Accepted native route work keeps its own terminal
  /// and release path; retirement is sent only after that path is complete.
  void beginRetirement({
    bool waitForDescendants = false,
    bool withoutNativeOwner = false,
  }) {
    if (_retiring) return;
    if (withoutNativeOwner &&
        (committed.isNotEmpty || _active?._accepted == true)) {
      throw StateError('A native-owned Navigator cannot retire locally.');
    }
    _retiring = true;
    _retirementWithoutNativeOwner = withoutNativeOwner;
    _retirementDependenciesReleased = !waitForDescendants;
    final pending = _queue.toList();
    _queue.clear();
    for (final op in pending) {
      op.fail(const NavigationFailure('Navigator is retiring'));
    }
    final active = _active;
    if (active != null && !active._accepted) {
      active._outcome = NavigationOutcome.rolledBack;
      _fail(active, const NavigationFailure('Navigator is retiring'));
      _release(active);
    }
    _requestRetirementIfReady();
  }

  /// Descendant scopes prove their release before an ancestor may retire its
  /// native owner. This does not create a route transaction or revision.
  void descendantsReleased() {
    if (!_retiring || _retirementDependenciesReleased) return;
    _retirementDependenciesReleased = true;
    _requestRetirementIfReady();
  }

  /// Requests one explicit native status/evidence replay for a retirement whose
  /// terminal event was not delivered. This is a recovery request, not polling.
  void recoverRetirement() {
    final identity = _retirementRequest;
    if (identity == null || _retirementFinished || _isFaulted) return;
    try {
      queryRetirementStatus?.call(identity);
    } catch (error, stack) {
      fault('Navigator retirement status recovery failed', error, stack);
    }
  }

  void _requestRetirementIfReady() {
    if (!_retiring ||
        !_retirementDependenciesReleased ||
        _isFaulted ||
        _active != null ||
        _releasing.isNotEmpty ||
        _retirementRequest != null) {
      return;
    }
    if (_retirementWithoutNativeOwner) {
      _retirementFinished = true;
      try {
        retired?.call();
      } catch (error, stack) {
        fault('Navigator retirement disposal failed', error, stack);
      }
      return;
    }
    final send = retireNavigator;
    if (send == null) {
      fault('Navigator retirement adapter is unavailable');
      return;
    }
    _transaction += 2;
    final id = NavigationTransactionIdentity(
      epoch,
      navigatorId,
      _transaction,
      revision,
    );
    _retirementRequest = id;
    _retirementPresentations = [
      for (final entry in committed) entry.presentationId,
    ];
    try {
      send(id);
    } catch (error, stack) {
      fault('Navigator retirement adapter failed', error, stack);
    }
  }

  void _navigatorReleased(NativeNavigationEvent event) {
    if (!_retiring ||
        _retirementFinished ||
        event.identity != _retirementRequest ||
        _isFaulted) {
      return;
    }
    final expected = _retirementPresentations?.toSet() ?? const <int>{};
    final actual = event.released.toSet();
    if (_active != null ||
        event.released.length != actual.length ||
        actual.length != expected.length ||
        !actual.containsAll(expected)) {
      fault('Native Navigator release does not match owned presentations');
      return;
    }
    _retirementFinished = true;
    for (final entry in committed) {
      entry._result.complete(null);
    }
    try {
      retired?.call();
      for (final entry in committed) {
        dispose(entry);
      }
      _committed = const [];
      _presentationOrigins.clear();
      _environments.clear();
    } catch (error, stack) {
      fault('Navigator retirement disposal failed', error, stack);
    }
  }

  /// The committed pane may run the request already queued by its synchronous
  /// initial route resolution. Policy that will resolve later keeps its normal
  /// scheduling. The scheduled microtask still owns subsequent work.
  void admitResolvedInitialTabPage() {
    if (!_scheduled ||
        _transaction != -1 ||
        _active != null ||
        _queue.isEmpty) {
      return;
    }

    _advanceQueue();
  }

  void _schedule() {
    if (_scheduled) return;
    _scheduled = true;
    scheduleMicrotask(() {
      _scheduled = false;
      _advanceQueue();
    });
  }

  void _advanceQueue() {
    if (isFaulted || _retiring) {
      final pending = _queue.toList();
      _queue.clear();
      for (final op in pending) {
        op.fail(
          NavigationFailure(
            isFaulted ? 'Navigator is faulted' : 'Navigator is retiring',
          ),
        );
      }
      return;
    }
    if (_active != null || _queue.isEmpty) return;
    final op = _queue.removeAt(0);
    try {
      if (op.routerGeneration != null &&
          op.routerGeneration != _routerGeneration) {
        throw const NavigationFailure('Router intent was superseded');
      }
      if (op.validateRequest != null && !op.validateRequest!()) {
        throw const NavigationFailure('Router intent was superseded');
      }
      if (op.whenReady case final resume?) {
        Future<void> resumed;
        try {
          resumed = resume();
        } catch (error, stack) {
          op.done.completeError(error, stack);
          _schedule();
          return;
        }
        unawaited(
          resumed.then<void>(
            (_) => op.done.complete(),
            onError: (Object error, StackTrace stack) =>
                op.done.completeError(error, stack),
          ),
        );
        _schedule();
        return;
      }
      final desired = op.build!();
      final unchanged =
          desired.length == committed.length &&
          Iterable<int>.generate(desired.length).every(
            (i) =>
                desired[i].presentationId == committed[i].presentationId &&
                desired[i].spec.routeConfiguration ==
                    committed[i].spec.routeConfiguration,
          );
      if (unchanged) {
        op.done.complete();
        _schedule();
        return;
      }
      _transaction += 2;
      final tx = NavigationTransaction._(
        NavigationTransactionIdentity(
          epoch,
          navigatorId,
          _transaction,
          revision,
        ),
        committed,
        desired,
        op,
      );
      _active = tx;
      // A throwing adapter cannot prove that native side effects did not occur.
      try {
        prepare(tx);
      } catch (error, stack) {
        fault('Preparation adapter failed', error, stack);
      }
    } catch (error, stack) {
      op.fail(error, stack);
      _schedule();
    }
  }

  NavigationTransaction? _event(NavigationTransactionIdentity id) {
    if (id.epoch != epoch ||
        id.navigatorId != navigatorId ||
        _finished.contains(id) ||
        isFaulted) {
      return null;
    }
    if (_active?.identity == id) return _active;
    final releasing = _releasing[id];
    if (releasing != null) return releasing;
    diagnostic('Unknown navigation transaction ${id.transactionId}');
    return null;
  }

  /// Receives decoded observations from the existing deferred event bridge.
  /// A true result means fresh metrics or verified removal require ordinary
  /// reconciliation. It does not acknowledge content or begin a transition.
  bool handleNativeEvent(
    NativeNavigationEvent event,
    int Function(NavigationEntry entry) rootNodeId,
  ) {
    if (_active?.identity == event.identity &&
        _active!._abandonedStagedInitialPage) {
      return false;
    }
    if (event.kind == NativeNavigationEventKind.navigatorReleased) {
      _navigatorReleased(event);
      return false;
    }
    if (_retiring && event.identity == _retirementRequest) {
      if (event.kind == NativeNavigationEventKind.fault) {
        fault('Native Navigator retirement fault ${event.error}');
      } else if (event.kind == NativeNavigationEventKind.status) {
        if (event.phase != NativeNavigationPhase.retiring) {
          fault(
            'Native Navigator lost retirement request: ${event.phase!.name}',
          );
        }
      }
      return false;
    }
    if (event.kind == NativeNavigationEventKind.interactionStart) {
      startNative(event.identity, event.lifetimeId, event.presentationId);
      return false;
    }
    // Metrics are presentation-lifetime observations. A retained container's
    // preparation transaction can be finished while its measured bounds change.
    if (event.kind == NativeNavigationEventKind.metrics) {
      return measured(
        event.identity,
        event.presentationId,
        event.generation,
        snapshotToMediaQueryData(event.metrics!),
        layoutOffer: event.layoutOffer,
        belowBarPrimaryScroll: event.belowBarPrimaryScroll,
        textDirection: event.metrics!.textDirection == 0
            ? TextDirection.rtl
            : TextDirection.ltr,
      );
    }
    // Faults and status replies must be correlated too: a previous session must
    // never fault or otherwise mutate the current Navigator.
    if (_event(event.identity) == null) return false;
    switch (event.kind) {
      case NativeNavigationEventKind.metrics:
        break;
      case NativeNavigationEventKind.began:
        began(event.identity);
      case NativeNavigationEventKind.settled:
        settleNative(event, rootNodeId);
      case NativeNavigationEventKind.released:
        return released(event.identity, event.released);
      case NativeNavigationEventKind.navigatorReleased:
        break;
      case NativeNavigationEventKind.fault:
        fault('Native navigation fault ${event.error}');
      case NativeNavigationEventKind.status:
        // Status alone carries no terminal projection or native release proof.
        // It cannot promote state, replay commands, or release retained content.
        diagnostic('Native navigation status: ${event.phase!.name}');
      case NativeNavigationEventKind.interactionStart:
        break;
    }
    return false;
  }

  void accepted(NavigationTransactionIdentity id) {
    final tx = _event(id);
    if (tx == null || !tx.needsPreparation) return;
    tx._accepted = true;
    for (final presentation in tx.incomingPresentationIds) {
      _presentationOrigins[presentation] = id;
    }
  }

  /// Called from the deferred native metrics event, never a guessed viewport.
  bool measured(
    NavigationTransactionIdentity id,
    int presentationId,
    int generation,
    MediaQueryData environment, {
    TextDirection? textDirection,
    ({double width, double height})? layoutOffer,
    bool belowBarPrimaryScroll = false,
  }) {
    if (isFaulted || id.epoch != epoch || id.navigatorId != navigatorId) {
      return false;
    }
    final active = _active;
    if (active != null &&
        active.identity == id &&
        active._contentFailed &&
        active.incomingPresentationIds.contains(presentationId)) {
      // The current candidate failed. Later appearance metrics cannot make
      // that candidate ready or remount it while native recovery is pending.
      return false;
    }
    // An accepted preparation may still need metrics while retirement waits
    // for its terminal outcome. Once that transaction has settled, the leased
    // native owner can finish independently of Dart route layout.
    if (_retiring && (_active?.identity != id || _active?._outcome != null)) {
      return false;
    }
    if (_presentationOrigins[presentationId] != id) {
      diagnostic('Metrics reference an unprepared or retired presentation');
      return false;
    }
    final previous = _environments[presentationId];
    if (generation <= 0 ||
        (previous != null && generation <= previous.generation)) {
      return false;
    }
    final values = [
      environment.size.width,
      environment.size.height,
      environment.devicePixelRatio,
      environment.textScaleFactor,
    ];
    final insets = [
      environment.padding,
      environment.viewPadding,
      environment.viewInsets,
      environment.systemGestureInsets,
    ];
    if (values.any((value) => !value.isFinite || value <= 0) ||
        insets.any(
          (inset) => [
            inset.left,
            inset.top,
            inset.right,
            inset.bottom,
          ].any((value) => !value.isFinite || value < 0),
        )) {
      fault('Invalid measured route environment');
      return false;
    }
    _environments[presentationId] = (
      generation: generation,
      environment: environment,
      direction: textDirection ?? previous?.direction,
      offer: layoutOffer,
      belowBarPrimaryScroll: belowBarPrimaryScroll,
    );
    final tx = _active;
    if (tx != null && tx.identity == id && tx.isPreparing) {
      tx._metrics[presentationId] = (
        generation: generation,
        environment: environment,
        ready: false,
      );
    }
    return true;
  }

  /// Call only after the ordinary attachment mutation batch has succeeded.
  /// A stale batch cannot release a newly measured presentation's first frame.
  bool contentCommitted(
    NavigationTransactionIdentity id,
    int presentationId,
    int generation,
  ) {
    final tx = _event(id);
    if (tx == null || tx._outcome != null || tx._began) return false;
    final metrics = tx._metrics[presentationId];
    if (metrics == null || metrics.generation != generation) return false;
    tx._metrics[presentationId] = (
      generation: generation,
      environment: metrics.environment,
      ready: true,
    );
    tx._contentWasReady = true;
    tx._stagedContentFailure = null;
    return true;
  }

  void began(NavigationTransactionIdentity id) {
    final tx = _event(id);
    if (tx == null) return;
    if (!tx._accepted || !tx.isContentReady) {
      fault('Transition began before acceptance or measured content readiness');
      return;
    }
    tx._began = true;
  }

  bool startNative(
    NavigationTransactionIdentity id,
    int lifetime,
    int presentation,
  ) {
    if (id.epoch != epoch || id.navigatorId != navigatorId) return false;
    if (isFaulted ||
        _retiring ||
        _active != null ||
        !canPop ||
        id.baseRevision != revision ||
        id.transactionId.isOdd ||
        id.transactionId <= _lastNativeTransaction ||
        committed.last.lifetimeId != lifetime ||
        committed.last.presentationId != presentation) {
      diagnostic('Rejected stale or conflicting native interaction');
      return false;
    }
    _lastNativeTransaction = id.transactionId;
    _active =
        NavigationTransaction._(
            id,
            committed,
            committed.sublist(0, committed.length - 1),
            null,
            native: true,
          )
          .._accepted = true
          .._began = true;
    return true;
  }

  void rejected(NavigationTransactionIdentity id, String reason) {
    final tx = _event(id);
    if (tx == null) return;
    if (tx._accepted || tx._began) {
      fault('Accepted transaction reported transport rejection');
      return;
    }
    tx._outcome = NavigationOutcome.rolledBack;
    _fail(tx, NavigationFailure(reason));
    // Rejection proves that the host acquired no presentation references.
    _release(tx);
  }

  /// Production ingress checks the complete native ownership proof against
  /// materialized roots before the logical settlement path can adopt it.
  void settleNative(
    NativeNavigationEvent event,
    int Function(NavigationEntry entry) rootNodeId,
  ) {
    final tx = _event(event.identity);
    if (tx == null || tx._outcome != null) return;
    if (event.kind != NativeNavigationEventKind.settled ||
        event.outcome == null ||
        (event.outcome == NavigationOutcome.rolledBack
            ? event.error >= 0
            : event.error != 0)) {
      fault('Invalid native settlement event');
      return;
    }
    final expected = event.outcome == NavigationOutcome.committed
        ? tx.desired
        : tx.before;
    if (event.projection.length != expected.length) {
      fault('Native settlement ownership count differs from staged state');
      return;
    }
    for (var index = 0; index < expected.length; index++) {
      final entry = expected[index];
      final actual = event.projection[index];
      final root = rootNodeId(entry);
      final presenter = entry.spec.presentation == NavigationPresentation.page
          ? 0
          : expected[index - 1].presentationId;
      if (root <= 0 ||
          actual.rootNodeId != root ||
          actual.lifetimeId != entry.lifetimeId ||
          actual.presentationId != entry.presentationId ||
          actual.kind !=
              (projectPresentation?.call(entry.spec.presentation) ??
                  entry.spec.presentation) ||
          actual.presenterId != presenter) {
        fault('Native settlement ownership differs from materialized state');
        return;
      }
    }
    Object? nativeResult;
    final time = event.timePickerResult, date = event.datePickerResult;
    if (event.stockDialogResult case final stock?) {
      final outgoing = tx.before.lastOrNull;
      final descriptor = outgoing?.spec.presentation.stockDialog;
      if (!tx.native ||
          event.outcome != NavigationOutcome.committed ||
          tx.desired.length != tx.before.length - 1 ||
          outgoing?.presentationId != stock.presentationId ||
          descriptor == null ||
          !outgoing!.spec.acceptsStockAction(stock.action)) {
        fault('Stock dialog result does not match the removed alert');
        return;
      }
      try {
        nativeResult = outgoing.spec.stockDialogResult(
          stock.action,
          event.stockDialogInput,
        );
      } on FormatException {
        fault('Invalid native alert input');
        return;
      }
      if (!outgoing.spec.accepts(nativeResult)) {
        fault('Stock dialog action result has the wrong type');
        return;
      }
    }
    if ((time?.presentationId ?? date?.presentationId) case final pickerId?) {
      final outgoing = tx.before.lastOrNull;
      if (!tx.native ||
          event.outcome != NavigationOutcome.committed ||
          outgoing == null ||
          outgoing.presentationId != pickerId ||
          tx.desired.length != tx.before.length - 1) {
        fault('Native picker result does not match the removed overlay');
        return;
      }
      final presentation = outgoing.spec.presentation;
      if (time != null &&
          date == null &&
          presentation.androidTimePicker != null) {
        nativeResult = TimeOfDay(
          hour: time.time.hour,
          minute: time.time.minute,
        );
      } else if (date != null &&
          time == null &&
          presentation.androidDatePicker?.contains(date.day) == true) {
        nativeResult = localDateFromNativeCivilDay(date.day);
      }
      if (nativeResult == null || !outgoing.spec.accepts(nativeResult)) {
        fault('Native picker value does not match the removed overlay');
        return;
      }
    }
    settle(
      event.identity,
      event.outcome!,
      actualRevision: event.actualRevision,
      actualPresentations: event.projection
          .map((p) => p.presentationId)
          .toList(),
      nativeError: event.error,
      nativeResult: nativeResult,
    );
  }

  void settle(
    NavigationTransactionIdentity id,
    NavigationOutcome outcome, {
    required int actualRevision,
    required List<int> actualPresentations,
    int nativeError = 0,
    Object? nativeResult,
  }) {
    final tx = _event(id);
    if (tx == null || tx._outcome != null) return;
    final projection = outcome == NavigationOutcome.committed
        ? tx.desired
        : tx.before;
    final matchesProjection =
        actualPresentations.length == projection.length &&
        Iterable<int>.generate(projection.length).every(
          (index) =>
              actualPresentations[index] == projection[index].presentationId,
        );
    final expected =
        id.baseRevision + (outcome == NavigationOutcome.committed ? 1 : 0);
    if (!matchesProjection ||
        !tx._accepted ||
        (!tx._began && outcome != NavigationOutcome.rolledBack) ||
        actualRevision != expected ||
        revision != id.baseRevision) {
      fault('Invalid terminal navigation projection, revision or phase');
      return;
    }
    tx._outcome = outcome;
    if (outcome == NavigationOutcome.committed) {
      _committed = tx.desired;
      _revision = actualRevision;
      final retained = committed.map((e) => e.lifetimeId).toSet();
      for (final entry in tx.before) {
        if (!retained.contains(entry.lifetimeId)) {
          entry._result.complete(nativeResult ?? tx._operation?.popValue);
        }
      }
      tx._operation?.done.complete();
    } else if (!tx.native) {
      final message = _settlementMessage(
        tx,
        outcome,
        nativeError,
        actualRevision,
      );
      final contentRollback =
          outcome == NavigationOutcome.rolledBack && tx._contentFailed;
      final report = reportRollback;
      if (contentRollback && report != null) {
        final explanation =
            '$message This followed the reported destination '
            'failure for navigator $navigatorId.';
        report('Natively navigation: $explanation');
        _fail(tx, NavigationFailure._reported(explanation, outcome: outcome));
      } else {
        _fail(tx, NavigationFailure(message, outcome: outcome));
      }
    }
    try {
      acknowledge(tx);
    } catch (error, stack) {
      fault('Settlement acknowledgement failed', error, stack);
      return;
    }

    // The platform settled this transaction; its stack is final. A rolled-back
    // preparation keeps the slot until release, as the native owner does.
    if (outcome != NavigationOutcome.rolledBack && identical(_active, tx)) {
      _releasing[tx.identity] = tx;
      _active = null;
      _schedule();
    }
  }

  /// Structural description only: route keys and paths can carry application
  /// data, so the message names presentation kinds and identifiers.
  String _settlementMessage(
    NavigationTransaction tx,
    NavigationOutcome outcome,
    int nativeError,
    int restoredRevision,
  ) {
    final retained = tx.before.map((entry) => entry.lifetimeId).toSet();
    final remaining = tx.desired.map((entry) => entry.lifetimeId).toSet();
    final incoming = tx.desired.where((e) => !retained.contains(e.lifetimeId));
    final leaving = tx.before.where((e) => !remaining.contains(e.lifetimeId));
    final operation = tx.desired.length > tx.before.length
        ? 'push'
        : tx.desired.length < tx.before.length
        ? 'pop'
        : 'replace';
    final involved = (incoming.isNotEmpty ? incoming : leaving)
        .map(
          (entry) =>
              '${entry.spec.presentation.kind.name} presentation ${entry.presentationId}',
        )
        .join(', ');
    final subject = involved.isEmpty ? operation : '$operation of $involved';
    final transaction = 'transaction ${tx.identity.transactionId}';
    if (outcome == NavigationOutcome.cancelled) {
      return 'Navigation $subject was cancelled by the platform ($transaction); '
          'navigation state is unchanged at revision $restoredRevision.';
    }
    return 'Navigation $subject failed during native preparation and was rolled '
        'back ($transaction, native error $nativeError); the previous '
        'navigation state was restored at revision $restoredRevision.';
  }

  void _fail(
    NavigationTransaction tx,
    NavigationFailure error, [
    StackTrace? stack,
  ]) {
    tx._operation?.fail(error, stack);
    final retained = tx.before.map((e) => e.lifetimeId).toSet();
    for (final entry in tx.desired) {
      if (!retained.contains(entry.lifetimeId)) {
        entry._result.fail(error, stack);
      }
    }
  }

  bool released(NavigationTransactionIdentity id, List<int> presentations) {
    final tx = _event(id);
    if (tx == null) return false;
    final expected = tx.releasePresentationIds;
    if (tx._outcome == null ||
        presentations.length != expected.length ||
        presentations.toSet().length != presentations.length ||
        !presentations.toSet().containsAll(expected)) {
      fault('Native release does not match retired presentations');
      return false;
    }
    _release(tx);
    return presentations.isNotEmpty;
  }

  void _release(NavigationTransaction tx) {
    final committedOutcome = tx._outcome == NavigationOutcome.committed;
    final retiring = committedOutcome ? tx.before : tx.desired;
    // Only this transaction's exits: entries its own projection kept, or a
    // later settlement committed again, are not disposed here.
    final retained = {
      for (final e in committedOutcome ? tx.desired : tx.before) e.lifetimeId,
      for (final e in committed) e.lifetimeId,
    };
    _finished.add(tx.identity);
    _releasing.remove(tx.identity);
    for (final presentation in tx.releasePresentationIds) {
      _presentationOrigins.remove(presentation);
      _environments.remove(presentation);
    }
    for (final entry in retiring) {
      if (!retained.contains(entry.lifetimeId)) {
        try {
          dispose(entry);
        } catch (error, stack) {
          fault('Route disposal failed after native release', error, stack);
          return;
        }
      }
    }
    if (identical(_active, tx)) _active = null;
    if (_retiring) {
      _requestRetirementIfReady();
    } else {
      _schedule();
    }
  }

  void fault(String reason, [Object? cause, StackTrace? stack]) {
    if (isFaulted) return;
    _isFaulted = true;
    final report = reportException;
    final context =
        'Navigator $navigatorId revision $revision'
        '${_active == null ? '' : ', transaction ${_active!.identity.transactionId}'}';
    if (cause != null && stack != null && report != null) {
      report('$context: $reason', cause, stack);
    } else {
      diagnostic(cause == null ? reason : '$reason: $cause');
    }
    final failure = NavigationFailure._reported(
      cause == null ? '$context: $reason' : '$context: $reason: $cause',
    );
    final tx = _active;
    if (tx != null && tx._outcome != NavigationOutcome.committed) {
      _fail(tx, failure, stack);
    }
    if (_retiring) {
      for (final entry in committed) {
        entry._result.fail(failure, stack);
      }
    }
    _schedule();
  }
}
