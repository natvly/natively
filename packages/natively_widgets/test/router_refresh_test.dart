import 'dart:async';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart'
    show ChangeNotifier, setFrameworkErrorObserver;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';
import 'package:test/test.dart';

class _Refresh extends ChangeNotifier {
  int additions = 0;
  int removals = 0;

  @override
  void addListener(void Function() listener) {
    super.addListener(listener);
    additions++;
  }

  @override
  void removeListener(void Function() listener) {
    super.removeListener(listener);
    removals++;
  }

  void signal() => notifyListeners();
}

enum _AccountResult { approved }

class _Consumer implements MutationConsumer {
  final commands = <NativeNavigationCommand>[];

  @override
  void consume(MutationBatch batch) {
    commands.addAll(
      batch.mutations.whereType<NavigationMutation>().map((m) => m.command),
    );
  }
}

class _Leaf extends NativeControl {
  const _Leaf();

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

class _RetainedPage extends StatefulWidget {
  const _RetainedPage(this.onCreate);

  final void Function() onCreate;

  @override
  State<_RetainedPage> createState() => _RetainedPageState();
}

class _RetainedPageState extends State<_RetainedPage> {
  @override
  void initState() {
    super.initState();
    widget.onCreate();
  }

  @override
  Widget build(BuildContext context) => const _Leaf();
}

class _ResultDriver implements RouterDriver {
  @override
  final Uri defaultLocation = Uri.parse('/');

  bool accountAllowed = false;
  bool broadAccount = false;
  void Function(RouterSnapshot)? onCommit;
  final requests = <RouterIntent>[];

  @override
  RouterConfiguration resolve(RouterIntent intent, RouterSnapshot snapshot) {
    requests.add(intent);
    final path = intent.location.path;
    if (path != '/' && path != '/account' && path != '/login') {
      throw ArgumentError.value(intent.location, 'location');
    }
    final destination = path == '/account' && !accountAllowed
        ? Uri.parse('/login')
        : intent.location;
    final page = destination.path == '/account' && broadAccount
        ? NavigationPage<Object?>(
            key: ValueKey(destination.path),
            location: destination,
            configuration: destination.path,
            builder: (_) => const _Leaf(),
          )
        : destination.path == '/account'
        ? NavigationPage<String>(
            key: ValueKey(destination.path),
            location: destination,
            configuration: destination.path,
            builder: (_) => const _Leaf(),
          )
        : NavigationPage<void>(
            key: ValueKey(destination.path),
            location: destination,
            configuration: destination.path,
            builder: (_) => const _Leaf(),
          );
    return RouterConfiguration(
      location: destination,
      hierarchy: [page],
      redirectedFrom: destination == intent.location ? null : intent,
    );
  }

  @override
  Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const {},
    Map<String, List<String>> queryParameters = const {},
  }) => throw ArgumentError.value(name, 'name');

  @override
  void didCommit(RouterSnapshot snapshot) => onCommit?.call(snapshot);
}

const _environment = NativeEnvironmentSnapshot(
  logicalWidth: 400,
  logicalHeight: 800,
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
  viewInsetsBottom: 0,
  orientation: 1,
  textDirection: 1,
);

class _MountedRouter {
  _MountedRouter(this.router, {this.epoch = 17, this.initialLocation}) {
    root = NativeControlRoot(
      navigationSessionEpoch: epoch,
      child: initialLocation == null
          ? _navigatorWidget(router)
          : NavigationIngressScope(
              initialLocation: initialLocation,
              onRootReady: (_, startup) => unawaited(startup),
              child: _navigatorWidget(router),
            ),
    ).createElement();
    engine = NativelyEngine(layoutOwner: layout, consumer: consumer)
      ..rootElement = root;
    engine.materializer = DelegateNativeTreeMaterializer(
      root.materialise,
      hasPendingNativeChanges: () => root.hasPendingNativeChanges,
      materialiseIncrementalCallback: (_, previous) {
        final snapshot = root.materialiseIncremental(previous);
        return NativeMaterializationResult(
          snapshot: snapshot,
          changeSet: root.changeSet,
          additionalMutations: root.stagePendingMutations(),
          onCommitSuccess: () =>
              root.acknowledgePendingMutations(snapshot: snapshot),
          onCommitFailure: root.rollbackPendingMutations,
        );
      },
    );
  }

  RouterDriver router;
  final int epoch;
  final Uri? initialLocation;
  late NavigatorState navigator;
  late final NativeControlRootElement root;
  late final NativelyEngine engine;
  final layout = LayoutOwner();
  final consumer = _Consumer();
  final projection = <NativeNavigationPresentation>[];
  NativeEventDescriptor? _event;
  int revision = 0;
  int _prepareCursor = 0;
  bool _disposed = false;
  NavigationTransactionIdentity? _nativeBackIdentity;
  NativeNavigationPresentation? _nativeBackTop;

  Navigator _navigatorWidget(RouterDriver driver) => Navigator(
    router: driver,
    onGenerateInitialRoutes: (owner, _) {
      navigator = owner;
      return [];
    },
  );

  Future<void> mount() async {
    root.mount(null, null);
    root.layoutNode.attach(layout);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    engine.flush();
    root.didMountNativeContentRoot();
    await pump();
  }

  Future<void> pump() async {
    await Future<void>.delayed(Duration.zero);
    engine.flush();
  }

  int get prepareCount => consumer.commands
      .where((command) => command.action == NativeNavigationAction.prepare)
      .length;

  Future<NativeNavigationCommand> nextPrepare() async {
    await pump();
    final prepares = consumer.commands
        .where((command) => command.action == NativeNavigationAction.prepare)
        .toList();
    expect(prepares.length, greaterThan(_prepareCursor));
    final prepare = prepares[_prepareCursor++];
    _event ??= NativeEventDescriptor(
      nodeId: NativeNodeId(prepare.identity.navigatorId),
      eventType: 'navigation',
    );
    return prepare;
  }

  Future<void> settle(NativeNavigationCommand prepare) async {
    final released = <int>[];
    for (final edit in prepare.edits) {
      switch (edit.kind) {
        case NativeNavigationEditKind.remove:
          released.add(projection.removeAt(edit.index).presentationId);
        case NativeNavigationEditKind.insert:
          projection.insert(edit.index, edit.incoming!);
        case NativeNavigationEditKind.replacePresentation:
          released.add(projection[edit.index].presentationId);
          projection[edit.index] = edit.incoming!;
      }
    }
    for (final edit in prepare.edits) {
      final incoming = edit.incoming;
      if (incoming == null) continue;
      root.dispatchEvent(
        _event!,
        NativeNavigationEvent.metrics(
          prepare.identity,
          incoming.presentationId,
          1,
          _environment,
        ),
      );
    }
    engine.flush();
    await pump();
    root.dispatchEvent(_event!, NativeNavigationEvent.began(prepare.identity));
    root.dispatchEvent(
      _event!,
      NativeNavigationEvent.settled(
        prepare.identity,
        NavigationOutcome.committed,
        ++revision,
        0,
        projection,
      ),
    );
    engine.flush();
    root.dispatchEvent(
      _event!,
      NativeNavigationEvent.released(prepare.identity, released),
    );
    engine.flush();
    await pump();
  }

  Future<void> cancel(NativeNavigationCommand prepare) async {
    final retainedIds = projection.map((entry) => entry.presentationId).toSet();
    final released = <int>[];
    for (final edit in prepare.edits) {
      final incoming = edit.incoming;
      if (incoming == null) continue;
      if (!retainedIds.contains(incoming.presentationId)) {
        released.add(incoming.presentationId);
      }
      root.dispatchEvent(
        _event!,
        NativeNavigationEvent.metrics(
          prepare.identity,
          incoming.presentationId,
          1,
          _environment,
        ),
      );
    }
    engine.flush();
    await pump();
    root.dispatchEvent(_event!, NativeNavigationEvent.began(prepare.identity));
    root.dispatchEvent(
      _event!,
      NativeNavigationEvent.settled(
        prepare.identity,
        NavigationOutcome.cancelled,
        revision,
        0,
        projection,
      ),
    );
    engine.flush();
    root.dispatchEvent(
      _event!,
      NativeNavigationEvent.released(prepare.identity, released),
    );
    engine.flush();
    await pump();
  }

  Future<void> replaceRouter(RouterDriver next) async {
    router = next;
    root.update(
      NativeControlRoot(
        navigationSessionEpoch: epoch,
        child: _navigatorWidget(next),
      ),
    );
    await pump();
  }

  Future<void> nativeBack({required bool commit}) async {
    beginNativeBack();
    await finishNativeBack(commit: commit);
  }

  void beginNativeBack() {
    expect(_nativeBackIdentity, isNull);
    final top = projection.last;
    final id = NavigationTransactionIdentity(
      epoch,
      _event!.nodeId.value,
      1000 + revision * 2,
      revision,
    );
    _nativeBackIdentity = id;
    _nativeBackTop = top;
    root.dispatchEvent(
      _event!,
      NativeNavigationEvent.start(id, top.lifetimeId, top.presentationId),
    );
    engine.flush();
  }

  Future<void> finishNativeBack({required bool commit}) async {
    final id = _nativeBackIdentity!;
    final top = _nativeBackTop!;
    final next = commit
        ? projection.sublist(0, projection.length - 1)
        : projection;
    root.dispatchEvent(
      _event!,
      NativeNavigationEvent.settled(
        id,
        commit ? NavigationOutcome.committed : NavigationOutcome.cancelled,
        commit ? ++revision : revision,
        0,
        next,
      ),
    );
    engine.flush();
    root.dispatchEvent(
      _event!,
      NativeNavigationEvent.released(
        id,
        commit ? [top.presentationId] : const [],
      ),
    );
    if (commit) projection.removeLast();
    _nativeBackIdentity = null;
    _nativeBackTop = null;
    await pump();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    root.update(
      NativeControlRoot(
        navigationSessionEpoch: epoch,
        child: const SizedBox(width: 400, height: 800),
      ),
    );
    root.deactivate();
    root.unmount();
  }

  void resetSession() {
    if (_disposed) return;
    _disposed = true;
    void teardown(Element element) {
      element.deactivate();
      element.visitChildren(teardown);
      element.unmount();
    }

    teardown(root);
  }
}

void main() {
  test('a pop can settle after its Navigator leaves the tree', () async {
    final h = _MountedRouter(
      Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(
            path: '/',
            builder: (_, _) => const _Leaf(),
            routes: [
              NativeRoute<void>(
                path: 'detail',
                builder: (_, _) => const _Leaf(),
              ),
            ],
          ),
        ],
      ),
    );
    addTearDown(h.dispose);
    await h.mount();
    await h.settle(await h.nextPrepare());

    final result = h.navigator.pushPath<void>('/detail');
    await h.settle(await h.nextPrepare());
    h.beginNativeBack();

    h.root.update(
      NativeControlRoot(
        navigationSessionEpoch: h.epoch,

        child: const SizedBox(width: 400, height: 800),
      ),
    );
    await h.pump();
    expect(h.navigator.mounted, isFalse);

    await h.finishNativeBack(commit: true);
    await result;
    expect(h.projection, hasLength(1));

    final retirement = h.consumer.commands.singleWhere(
      (command) => command.action == NativeNavigationAction.retireNavigator,
    );
    h.root.dispatchEvent(
      h._event!,
      NativeNavigationEvent.navigatorReleased(retirement.identity, [
        h.projection.single.presentationId,
      ]),
    );
    await h.pump();
    expect(h.engine.committedSnapshot[h._event!.nodeId], isNull);
  });

  test('same routed location retains its native presentation', () async {
    var created = 0;
    final location = Uri.parse('/store/42?tag=one');
    final h = _MountedRouter(
      Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<void>(
            path: '/store/:storeId',
            builder: (_, _) => _RetainedPage(() => created++),
          ),
        ],
      ),
      initialLocation: location,
    );
    addTearDown(h.dispose);

    await h.mount();
    await h.settle(await h.nextPrepare());
    final retained = h.projection.single;
    final commands = h.consumer.commands.length;
    expect(created, 1);

    await h.navigator.goPath(location.toString());
    await h.pump();

    expect(h.navigator.committedLocation, location);
    expect(h.projection.single, same(retained));
    expect(h.consumer.commands.length, commands);
    expect(created, 1);
  });

  test('query-only routed change retains the page after settlement', () async {
    var created = 0;
    final h = _MountedRouter(
      Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<void>(
            path: '/store/:storeId',
            builder: (_, _) => _RetainedPage(() => created++),
          ),
        ],
      ),
      initialLocation: Uri.parse('/store/42?tag=one'),
    );
    addTearDown(h.dispose);

    await h.mount();
    await h.settle(await h.nextPrepare());
    final retained = h.projection.single;
    final prepares = h.prepareCount;
    expect(created, 1);

    final operation = h.navigator.goPath('/store/42?tag=two');
    final prepare = await h.nextPrepare();
    await h.settle(prepare);
    await operation;
    await h.pump();

    expect(h.navigator.committedLocation, Uri.parse('/store/42?tag=two'));
    expect(h.projection.single, same(retained));
    expect(h.prepareCount, prepares + 1);
    expect(created, 1);
  });

  test(
    'cold ingress reaches an alternative RouterDriver as a canonical go',
    () async {
      final driver = _ResultDriver()..accountAllowed = true;
      final ingress = Uri.parse('/account?from=link');
      final h = _MountedRouter(driver, initialLocation: ingress);
      addTearDown(h.dispose);

      await h.mount();
      final prepare = await h.nextPrepare();
      expect(driver.requests, hasLength(1));
      expect(driver.requests.single.kind, RouterIntentKind.go);
      expect(driver.requests.single.location, ingress);
      expect(h.prepareCount, 1);

      await h.settle(prepare);
      expect(h.navigator.committedLocation, ingress);
    },
  );

  test(
    'policy failures error the operation Future before native work',
    () async {
      var mode = 0;
      final failure = StateError('guard failed');
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(
              path: '/protected',
              guard: (_) {
                switch (mode) {
                  case 0:
                    throw failure;
                  case 1:
                    return Future<String?>.error(failure);
                  case 2:
                    return 'relative';
                  case 3:
                    return '/missing';
                  case 4:
                    return '/protected';
                  case 5:
                    return Future<String?>.value('relative');
                  case 6:
                    return Future<String?>.value('/missing');
                  default:
                    return null;
                }
              },
              builder: (_, _) => const _Leaf(),
            ),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      for (final expected in <Object>[
        failure,
        failure,
        RouterPolicyFailureReason.invalidRedirect,
        RouterPolicyFailureReason.unmatchedRedirect,
        RouterPolicyFailureReason.redirectCycle,
        RouterPolicyFailureReason.invalidRedirect,
        RouterPolicyFailureReason.unmatchedRedirect,
      ]) {
        late Future<void> operation;
        expect(
          () => operation = h.navigator.goPath('/protected'),
          returnsNormally,
        );
        if (expected is RouterPolicyFailureReason) {
          await expectLater(
            operation,
            throwsA(
              isA<RouterPolicyException>().having(
                (error) => error.reason,
                'reason',
                expected,
              ),
            ),
          );
        } else {
          await expectLater(operation, throwsA(same(failure)));
        }
        expect(h.navigator.committedLocation?.path, '/');
        expect(h.prepareCount, 1);
        mode++;
      }

      final allowed = h.navigator.goPath('/protected');
      await h.settle(await h.nextPrepare());
      await allowed;
      expect(h.navigator.committedLocation?.path, '/protected');
      expect(h.prepareCount, 2);
    },
  );

  test(
    'null source and unchanged refresh retain route, State, result and native owner',
    () async {
      final source = _Refresh();
      var creations = 0;
      var guardCalls = 0;
      final router = Router(
        defaultLocation: '/',
        refreshListenable: source,
        routes: [
          NativeRoute<void>(
            path: '/',
            builder: (_, _) => const _Leaf(),
            routes: [
              NativeRoute<String>(
                path: 'detail',
                guard: (_) {
                  guardCalls++;
                  return null;
                },
                builder: (_, _) => _RetainedPage(() => creations++),
              ),
            ],
          ),
        ],
      );
      final h = _MountedRouter(router);
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());
      final result = h.navigator.pushPath<String>('/detail');
      await h.settle(await h.nextPrepare());
      expect(creations, 1);
      final presentation = h.projection.last;
      final before = h.prepareCount;
      final beforeCalls = guardCalls;

      source.signal();
      source.signal();
      source.signal();
      await h.pump();
      await h.pump();
      expect(guardCalls, beforeCalls + 1);
      expect(h.prepareCount, before);
      expect(h.projection.last, same(presentation));
      expect(creations, 1);
      var completed = false;
      unawaited(result.then((_) => completed = true));
      await h.pump();
      expect(completed, isFalse);

      await h.navigator.reevaluateRoutes();
      expect(guardCalls, beforeCalls + 2);
      expect(h.prepareCount, before);
      expect(h.projection.last, same(presentation));
      expect(completed, isFalse);

      final noSource = Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
        ],
      );
      expect(noSource.refreshListenable, isNull);
    },
  );

  test(
    'refresh leaves an imperative current route without a location alone',
    () async {
      final source = _Refresh();
      var guardCalls = 0;
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(
              path: '/',
              guard: (_) {
                guardCalls++;
                return null;
              },
              builder: (_, _) => const _Leaf(),
            ),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());

      final result = h.navigator.push<void>(
        NativePageRoute<void>(builder: (_) => const _Leaf()),
      );
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation, isNull);
      final before = h.prepareCount;
      final beforeCalls = guardCalls;

      source.signal();
      await h.pump();
      await h.pump();
      expect(guardCalls, beforeCalls);
      expect(h.prepareCount, before);
      expect(h.navigator.committedLocation, isNull);
      expect(() => h.navigator.reevaluateRoutes(), throwsA(isA<StateError>()));

      h.navigator.pop();
      await h.settle(await h.nextPrepare());
      await result;
    },
  );

  test(
    'refresh retries original account before the intermediate login guard',
    () async {
      final source = _Refresh();
      var signedIn = true;
      final router = Router(
        defaultLocation: '/account',
        refreshListenable: source,
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<void>(
            path: '/account',
            guard: (_) => signedIn ? null : '/login',
            builder: (_, _) => const _Leaf(),
          ),
          NativeRoute<void>(
            path: '/login',
            guard: (_) => signedIn ? '/' : null,
            builder: (_, _) => const _Leaf(),
          ),
        ],
      );
      final h = _MountedRouter(router);
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/account');

      signedIn = false;
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/login');

      signedIn = true;
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/account');
    },
  );

  test(
    'later refresh and explicit navigation supersede awaited policy',
    () async {
      final source = _Refresh();
      final pending = <Completer<String?>>[];
      var awaitPolicy = false;
      final router = Router(
        defaultLocation: '/',
        refreshListenable: source,
        routes: [
          NativeRoute<void>(
            path: '/',
            guard: (_) {
              if (!awaitPolicy) return null;
              final next = Completer<String?>();
              pending.add(next);
              return next.future;
            },
            builder: (_, _) => const _Leaf(),
          ),
          NativeRoute<void>(path: '/other', builder: (_, _) => const _Leaf()),
        ],
      );
      final h = _MountedRouter(router);
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());
      awaitPolicy = true;
      final before = h.prepareCount;

      source.signal();
      await h.pump();
      expect(pending.length, 1);
      expect(h.prepareCount, before);
      source.signal();
      await h.pump();
      expect(pending.length, 2);
      pending[0].complete('/other');
      await h.pump();
      expect(h.prepareCount, before);
      expect(h.navigator.committedLocation?.path, '/');

      final explicit = h.navigator.goPath('/other');
      pending[1].complete('/other');
      await h.settle(await h.nextPrepare());
      await explicit;
      expect(h.prepareCount, before + 1);
      expect(h.navigator.committedLocation?.path, '/other');
    },
  );

  test(
    'source replacement transfers listener and retirement removes it',
    () async {
      final oldSource = _Refresh();
      final newSource = _Refresh();
      var oldCalls = 0;
      var newCalls = 0;
      Router makeRouter(_Refresh source) => Router(
        defaultLocation: '/',
        refreshListenable: source,
        routes: [
          NativeRoute<void>(
            path: '/',
            guard: (_) {
              if (identical(source, oldSource)) {
                oldCalls++;
              } else {
                newCalls++;
              }
              return null;
            },
            builder: (_, _) => const _Leaf(),
          ),
        ],
      );
      final h = _MountedRouter(makeRouter(oldSource));
      addTearDown(() {
        h.dispose();
        oldSource.dispose();
        newSource.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());
      expect(oldSource.additions, 1);
      expect(oldSource.hasListeners, isTrue);

      await h.replaceRouter(h.router);
      expect(oldSource.additions, 1);
      expect(oldSource.removals, 0);

      oldSource.signal();
      await h.replaceRouter(makeRouter(newSource));
      expect(oldSource.removals, 1);
      expect(oldSource.hasListeners, isFalse);
      expect(newSource.additions, 1);
      expect(oldCalls, 1);
      oldSource.signal();
      await h.pump();
      expect(h.prepareCount, 1);

      newSource.signal();
      await h.pump();
      expect(newCalls, 1);
      expect(h.prepareCount, 1);

      h.dispose();
      expect(newSource.removals, 1);
      expect(newSource.hasListeners, isFalse);
      newSource.signal();
    },
  );

  test(
    'session replacement leaves only the new Navigator subscribed',
    () async {
      final source = _Refresh();
      var guardCalls = 0;
      final router = Router(
        defaultLocation: '/',
        refreshListenable: source,
        routes: [
          NativeRoute<void>(
            path: '/',
            guard: (_) {
              guardCalls++;
              return null;
            },
            builder: (_, _) => const _Leaf(),
          ),
        ],
      );
      final oldSession = _MountedRouter(router);
      addTearDown(() {
        oldSession.dispose();
        source.dispose();
      });
      await oldSession.mount();
      await oldSession.settle(await oldSession.nextPrepare());
      expect(source.additions, 1);

      source.signal();
      oldSession.dispose();
      expect(source.removals, 1);
      expect(source.hasListeners, isFalse);

      final newSession = _MountedRouter(router);
      addTearDown(newSession.dispose);
      await newSession.mount();
      await newSession.settle(await newSession.nextPrepare());
      expect(source.additions, 2);
      expect(source.hasListeners, isTrue);

      final before = guardCalls;
      source.signal();
      await newSession.pump();
      expect(guardCalls, before + 1);
      expect(oldSession.prepareCount, 1);
      expect(newSession.prepareCount, 1);
    },
  );

  test('independent Navigator scopes do not supersede each other', () async {
    final firstSource = _Refresh();
    final secondSource = _Refresh();
    final firstPending = Completer<String?>();
    var firstAwaits = false;

    Router router(_Refresh source, {bool first = false}) => Router(
      defaultLocation: '/',
      refreshListenable: source,
      routes: [
        NativeRoute<void>(
          path: '/',
          guard: (_) => first && firstAwaits ? firstPending.future : null,
          builder: (_, _) => const _Leaf(),
        ),
      ],
    );

    final first = _MountedRouter(router(firstSource, first: true));
    final second = _MountedRouter(router(secondSource));
    addTearDown(() {
      first.dispose();
      second.dispose();
      firstSource.dispose();
      secondSource.dispose();
    });
    await first.mount();
    await first.settle(await first.nextPrepare());
    await second.mount();
    await second.settle(await second.nextPrepare());

    firstAwaits = true;
    firstSource.signal();
    await first.pump();
    secondSource.signal();
    await second.pump();
    firstPending.complete(null);
    await first.pump();

    expect(first.navigator.committedLocation?.path, '/');
    expect(second.navigator.committedLocation?.path, '/');
    expect(first.prepareCount, 1);
    expect(second.prepareCount, 1);
  });

  for (final lateFailure in [false, true]) {
    test('retired Navigator consumes a late policy '
        '${lateFailure ? 'error' : 'result'}', () async {
      final pending = Completer<String?>();
      final router = Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<void>(
            path: '/account',
            guard: (_) => pending.future,
            builder: (_, _) => const _Leaf(),
          ),
        ],
      );
      final h = _MountedRouter(router);
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      final result = h.navigator.goPath('/account');
      final expectation = expectLater(
        result,
        throwsA(
          isA<NavigationFailure>().having(
            (failure) => failure.message,
            'message',
            'Router intent was superseded',
          ),
        ),
      );
      await h.pump();
      expect(h.prepareCount, 1);

      h.dispose();
      if (lateFailure) {
        pending.completeError(StateError('retired policy failed'));
      } else {
        pending.complete(null);
      }
      await expectation;
      expect(h.prepareCount, 1);
    });
  }

  for (final lateFailure in [false, true]) {
    test('new session ignores an old session late policy '
        '${lateFailure ? 'error' : 'result'}', () async {
      final pending = Completer<String?>();
      final router = Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<void>(
            path: '/account',
            guard: (_) => pending.future,
            builder: (_, _) => const _Leaf(),
          ),
        ],
      );
      final oldSession = _MountedRouter(router);
      addTearDown(oldSession.dispose);
      await oldSession.mount();
      await oldSession.settle(await oldSession.nextPrepare());

      final oldOperation = oldSession.navigator.goPath('/account');
      final stale = expectLater(
        oldOperation,
        throwsA(isA<NavigationFailure>()),
      );
      await oldSession.pump();
      expect(oldSession.prepareCount, 1);
      oldSession.dispose();

      final newSession = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          ],
        ),
        epoch: 18,
      );
      addTearDown(newSession.dispose);
      await newSession.mount();
      await newSession.settle(await newSession.nextPrepare());
      expect(newSession.navigator.committedLocation?.path, '/');

      if (lateFailure) {
        pending.completeError(StateError('old session failed'));
      } else {
        pending.complete(null);
      }
      await stale;
      expect(oldSession.prepareCount, 1);
      expect(newSession.prepareCount, 1);
      expect(newSession.navigator.committedLocation?.path, '/');
    });
  }

  test(
    'listener policy error reports once and retains committed route',
    () async {
      final errors = <Object>[];
      setFrameworkErrorObserver((details) => errors.add(details.exception));
      addTearDown(() => setFrameworkErrorObserver(null));
      final source = _Refresh();
      var fail = false;
      final router = Router(
        defaultLocation: '/',
        refreshListenable: source,
        routes: [
          NativeRoute<void>(
            path: '/',
            guard: (_) {
              if (fail) throw StateError('refresh policy failed');
              return null;
            },
            builder: (_, _) => const _Leaf(),
          ),
        ],
      );
      final h = _MountedRouter(router);
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());
      fail = true;

      source.signal();
      await h.pump();
      await h.pump();
      expect(errors, hasLength(1));
      expect(errors.single, isA<StateError>());
      expect(h.navigator.committedLocation?.path, '/');
      expect(h.prepareCount, 1);

      await expectLater(
        h.navigator.reevaluateRoutes(),
        throwsA(isA<StateError>()),
      );
      expect(errors, hasLength(1));
      expect(h.navigator.committedLocation?.path, '/');
    },
  );

  for (final commit in [false, true]) {
    test(
      'native Back ${commit ? 'commit' : 'cancellation'} during async refresh',
      () async {
        final source = _Refresh();
        final pending = Completer<String?>();
        var awaiting = false;
        final router = Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(
              path: '/',
              builder: (_, _) => const _Leaf(),
              routes: [
                NativeRoute<void>(
                  path: 'detail',
                  guard: (_) => awaiting ? pending.future : null,
                  builder: (_, _) => const _Leaf(),
                ),
              ],
            ),
            NativeRoute<void>(path: '/other', builder: (_, _) => const _Leaf()),
          ],
        );
        final h = _MountedRouter(router);
        addTearDown(() {
          h.dispose();
          source.dispose();
        });
        await h.mount();
        await h.settle(await h.nextPrepare());
        final result = h.navigator.pushPath<void>('/detail');
        await h.settle(await h.nextPrepare());
        final before = h.prepareCount;

        awaiting = true;
        source.signal();
        await h.pump();
        expect(h.prepareCount, before);
        await h.nativeBack(commit: commit);
        expect(h.navigator.committedLocation?.path, commit ? '/' : '/detail');
        pending.complete('/other');
        if (commit) {
          await h.pump();
          expect(h.prepareCount, before);
          expect(h.navigator.committedLocation?.path, '/');
          await result;
        } else {
          await h.settle(await h.nextPrepare());
          expect(h.prepareCount, before + 1);
          expect(h.navigator.committedLocation?.path, '/other');
          await result;
        }
      },
    );

    test(
      'refresh resolved during active native Back ${commit ? 'commit' : 'cancellation'}',
      () async {
        final source = _Refresh();
        final pending = Completer<String?>();
        var awaiting = false;
        final router = Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(
              path: '/',
              builder: (_, _) => const _Leaf(),
              routes: [
                NativeRoute<void>(
                  path: 'detail',
                  guard: (_) => awaiting ? pending.future : null,
                  builder: (_, _) => const _Leaf(),
                ),
              ],
            ),
            NativeRoute<void>(path: '/other', builder: (_, _) => const _Leaf()),
          ],
        );
        final h = _MountedRouter(router);
        addTearDown(() {
          h.dispose();
          source.dispose();
        });
        await h.mount();
        await h.settle(await h.nextPrepare());
        final result = h.navigator.pushPath<void>('/detail');
        await h.settle(await h.nextPrepare());
        final before = h.prepareCount;

        awaiting = true;
        source.signal();
        await h.pump();
        h.beginNativeBack();
        pending.complete('/other');
        await h.pump();
        expect(h.prepareCount, before);
        expect(h.navigator.committedLocation?.path, '/detail');

        await h.finishNativeBack(commit: commit);
        if (commit) {
          await h.pump();
          expect(h.prepareCount, before);
          expect(h.navigator.committedLocation?.path, '/');
        } else {
          await h.settle(await h.nextPrepare());
          expect(h.prepareCount, before + 1);
          expect(h.navigator.committedLocation?.path, '/other');
        }
        await result;
      },
    );
  }

  test('async initial allow prepares only after policy resolves', () async {
    final pending = Completer<String?>();
    final h = _MountedRouter(
      Router(
        defaultLocation: '/account',
        routes: [
          NativeRoute<void>(
            path: '/account',
            guard: (_) => pending.future,
            builder: (_, _) => const _Leaf(),
          ),
        ],
      ),
    );
    addTearDown(h.dispose);
    await h.mount();
    expect(h.prepareCount, 0);
    expect(h.navigator.committedLocation, isNull);

    pending.complete(null);
    await h.settle(await h.nextPrepare());
    expect(h.navigator.committedLocation?.path, '/account');
    expect(h.prepareCount, 1);
  });

  test(
    'async initial redirect retains its original intent after commit',
    () async {
      final pending = Completer<String?>();
      final h = _MountedRouter(
        Router(
          defaultLocation: '/account',
          routes: [
            NativeRoute<void>(
              path: '/account',
              guard: (_) => pending.future,
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      expect(h.prepareCount, 0);

      pending.complete('/login');
      final prepare = await h.nextPrepare();
      expect(h.navigator.committedLocation, isNull);
      await h.settle(prepare);
      expect(h.navigator.committedLocation?.path, '/login');

      final before = h.prepareCount;
      await h.navigator.reevaluateRoutes();
      expect(h.prepareCount, before);
      expect(h.navigator.committedLocation?.path, '/login');
    },
  );

  test('startup redirect resumes the original route on auth refresh', () async {
    final source = _Refresh();
    final pending = Completer<String?>();
    var signedIn = false;
    var first = true;
    final h = _MountedRouter(
      Router(
        defaultLocation: '/account',
        refreshListenable: source,
        routes: [
          NativeRoute<void>(
            path: '/account',
            guard: (_) {
              if (first) {
                first = false;
                return pending.future;
              }
              return signedIn ? null : '/login';
            },
            builder: (_, _) => const _Leaf(),
          ),
          NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
        ],
      ),
    );
    addTearDown(() {
      h.dispose();
      source.dispose();
    });
    await h.mount();
    expect(h.prepareCount, 0);

    pending.complete('/login');
    await h.settle(await h.nextPrepare());
    expect(h.navigator.committedLocation?.path, '/login');
    final login = h.projection.single;

    signedIn = true;
    source.signal();
    await h.settle(await h.nextPrepare());
    expect(h.navigator.committedLocation?.path, '/account');
    expect(h.projection.single, isNot(same(login)));
  });

  test(
    'router guard follows auth refresh and leaves imperative Back native',
    () async {
      final session = _Refresh();
      var signedIn = false;
      final seen = <String>[];
      final h = _MountedRouter(
        Router(
          defaultLocation: '/account?from=start',
          refreshListenable: session,
          guard: (state) {
            seen.add(state.location.toString());
            return !signedIn && state.location.path == '/account'
                ? '/login'
                : null;
          },
          routes: [
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(
              path: '/account',
              name: 'account',
              builder: (_, _) => const _Leaf(),
            ),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        session.dispose();
      });

      await h.mount();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/login');
      expect(seen, ['/account?from=start', '/login']);

      signedIn = true;
      session.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation, Uri.parse('/account?from=start'));

      final named = h.navigator.goNamed(
        'account',
        queryParameters: {
          'from': ['named'],
        },
      );
      await h.settle(await h.nextPrepare());
      await named;
      expect(h.navigator.committedLocation, Uri.parse('/account?from=named'));
      expect(seen, [
        '/account?from=start',
        '/login',
        '/account?from=start',
        '/account?from=named',
      ]);

      final result = h.navigator.push<void>(
        NativePageRoute<void>(
          builder: (_) => const _Leaf(),
          settings: const RouteSettings(name: '/account'),
        ),
      );
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation, isNull);
      session.signal();
      await h.pump();
      expect(seen, hasLength(4));
      expect(h.prepareCount, 4);

      await h.nativeBack(commit: true);
      await result;
      expect(h.navigator.committedLocation, Uri.parse('/account?from=named'));
      expect(seen, hasLength(4));

      signedIn = false;
      session.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/login');
      expect(seen, hasLength(6));
      expect(seen.skip(4), ['/account?from=named', '/login']);
    },
  );

  test(
    'cold ingress redirect retries the original URI after refresh',
    () async {
      final source = _Refresh();
      var signedIn = false;
      final seen = <Uri>[];
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(
              path: '/account/:id',
              guard: (state) {
                seen.add(state.location);
                return signedIn ? null : '/login';
              },
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        ),
        initialLocation: Uri.parse('/account/42?from=link'),
      );
      addTearDown(() {
        h.dispose();
        source.dispose();
      });

      await h.mount();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/login');
      expect(seen, [Uri.parse('/account/42?from=link')]);

      signedIn = true;
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation, Uri.parse('/account/42?from=link'));
      expect(seen, [
        Uri.parse('/account/42?from=link'),
        Uri.parse('/account/42?from=link'),
      ]);
    },
  );

  test('startup notification supersedes stale async first route', () async {
    final source = _Refresh();
    final old = Completer<String?>();
    var latest = false;
    var calls = 0;
    final router = Router(
      defaultLocation: '/account',
      refreshListenable: source,
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
        NativeRoute<void>(
          path: '/account',
          guard: (_) {
            calls++;
            return latest ? '/login' : old.future;
          },
          builder: (_, _) => const _Leaf(),
        ),
        NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
      ],
    );
    final h = _MountedRouter(router);
    addTearDown(() {
      h.dispose();
      source.dispose();
    });
    await h.mount();
    expect(h.prepareCount, 0);
    latest = true;
    source.signal();
    source.signal();
    await h.settle(await h.nextPrepare());
    expect(calls, 2);
    expect(h.navigator.committedLocation?.path, '/login');
    old.complete(null);
    await h.pump();
    expect(h.prepareCount, 1);
    expect(h.navigator.committedLocation?.path, '/login');
  });

  test('startup policy error reaches the application observer once', () async {
    final errors = <Object>[];
    setFrameworkErrorObserver((details) => errors.add(details.exception));
    addTearDown(() => setFrameworkErrorObserver(null));
    final failure = StateError('initial policy failed');
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(
          path: '/',
          guard: (_) => throw failure,
          builder: (_, _) => const _Leaf(),
        ),
      ],
    );
    final h = _MountedRouter(router);
    addTearDown(h.dispose);
    await h.mount();
    await h.pump();
    expect(errors, [same(failure)]);
    expect(h.prepareCount, 0);
    expect(h.navigator.committedLocation, isNull);
  });

  test('superseded startup consumes a late policy error', () async {
    final errors = <Object>[];
    setFrameworkErrorObserver((details) => errors.add(details.exception));
    addTearDown(() => setFrameworkErrorObserver(null));
    final pending = Completer<String?>();
    final source = _Refresh();
    var latest = false;
    final router = Router(
      defaultLocation: '/',
      refreshListenable: source,
      routes: [
        NativeRoute<void>(
          path: '/',
          guard: (_) => latest ? null : pending.future,
          builder: (_, _) => const _Leaf(),
        ),
      ],
    );
    final h = _MountedRouter(router);
    addTearDown(() {
      h.dispose();
      source.dispose();
    });
    await h.mount();
    expect(h.prepareCount, 0);

    latest = true;
    source.signal();
    await h.settle(await h.nextPrepare());
    expect(h.navigator.committedLocation?.path, '/');

    pending.completeError(StateError('stale startup failed'));
    await h.pump();
    expect(errors, isEmpty);
    expect(h.prepareCount, 1);
  });

  for (final commit in [false, true]) {
    test(
      'native Back ${commit ? 'commit invalidates' : 'cancellation retains'} '
      'a pending redirected intent',
      () async {
        final router = Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(
              path: '/',
              builder: (_, _) => const _Leaf(),
              routes: [
                NativeRoute<void>(
                  path: 'account',
                  guard: (_) => '/login',
                  builder: (_, _) => const _Leaf(),
                ),
                NativeRoute<void>(
                  path: 'login',
                  builder: (_, _) => const _Leaf(),
                ),
              ],
            ),
          ],
        );
        final h = _MountedRouter(router);
        addTearDown(h.dispose);
        await h.mount();
        await h.settle(await h.nextPrepare());

        final loginResult = h.navigator.pushPath<void>('/account');
        await h.settle(await h.nextPrepare());
        expect(h.navigator.committedLocation?.path, '/login');

        await h.nativeBack(commit: commit);
        expect(h.navigator.committedLocation?.path, commit ? '/' : '/login');
        if (commit) {
          await loginResult;
          final before = h.prepareCount;
          await h.navigator.reevaluateRoutes();
          expect(h.prepareCount, before);
        }
      },
    );
  }

  test('redirected push resumes beneath a retained Product ancestor', () async {
    var signedIn = false;
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(
          path: '/',
          builder: (_, _) => const _Leaf(),
          routes: [
            NativeRoute<void>(
              path: 'product',
              builder: (_, _) => const _Leaf(),
              routes: [
                NativeRoute<void>(
                  path: 'account',
                  guard: (_) => signedIn ? null : '/login',
                  builder: (_, _) => const _Leaf(),
                ),
              ],
            ),
            NativeRoute<void>(path: 'login', builder: (_, _) => const _Leaf()),
          ],
        ),
      ],
    );
    final h = _MountedRouter(router);
    addTearDown(h.dispose);
    await h.mount();
    await h.settle(await h.nextPrepare());

    final productResult = h.navigator.pushPath<void>('/product');
    await h.settle(await h.nextPrepare());
    final product = h.projection.last;
    final loginResult = h.navigator.pushPath<void>('/product/account');
    await h.settle(await h.nextPrepare());
    expect(h.navigator.committedLocation?.path, '/login');
    expect(h.projection[1], same(product));
    signedIn = true;
    final resumed = h.navigator.reevaluateRoutes();
    await h.settle(await h.nextPrepare());
    await resumed;
    var accountCompleted = false;
    unawaited(loginResult.then((_) => accountCompleted = true));
    await h.pump();
    expect(accountCompleted, isFalse);
    expect(h.navigator.committedLocation?.path, '/product/account');
    expect(h.projection[1], same(product));
    h.navigator.pop();
    await h.settle(await h.nextPrepare());
    await loginResult;
    var productCompleted = false;
    unawaited(productResult.then((_) => productCompleted = true));
    await h.pump();
    expect(productCompleted, isFalse);
  });

  test(
    'refresh replaces redirect ancestry with nested original destination',
    () async {
      final source = _Refresh();
      var signedIn = false;
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(
              path: '/',
              builder: (_, _) => const _Leaf(),
              routes: [
                NativeRoute<void>(
                  path: 'product',
                  builder: (_, _) => const _Leaf(),
                ),
                NativeRoute<void>(
                  path: 'account',
                  builder: (_, _) => const _Leaf(),
                  routes: [
                    NativeRoute<void>(
                      path: 'settings',
                      guard: (_) => signedIn ? null : '/auth/login',
                      builder: (_, _) => const _Leaf(),
                    ),
                  ],
                ),
                NativeRoute<void>(
                  path: 'auth',
                  builder: (_, _) => const _Leaf(),
                  routes: [
                    NativeRoute<void>(
                      path: 'login',
                      builder: (_, _) => const _Leaf(),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());

      final productResult = h.navigator.pushPath<void>('/product');
      await h.settle(await h.nextPrepare());
      final product = h.projection.last;

      final redirected = h.navigator.pushPath<void>('/account/settings');
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/auth/login');
      expect(h.projection.length, 4);
      expect(h.projection[1], same(product));

      signedIn = true;
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/account/settings');
      var redirectedCompleted = false;
      unawaited(redirected.then((_) => redirectedCompleted = true));
      await h.pump();
      expect(redirectedCompleted, isFalse);
      expect(h.projection.length, 4);
      expect(h.projection[1], same(product));
      h.navigator.pop();
      await h.settle(await h.nextPrepare());
      await redirected;
      var productCompleted = false;
      unawaited(productResult.then((_) => productCompleted = true));
      await h.pump();
      expect(productCompleted, isFalse);
    },
  );

  test(
    'router replacement invalidates its pending redirected intent',
    () async {
      Router makeRouter() => Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<void>(
            path: '/account',
            guard: (_) => '/login',
            builder: (_, _) => const _Leaf(),
          ),
          NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
        ],
      );
      final h = _MountedRouter(makeRouter());
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      final redirected = h.navigator.goPath('/account');
      await h.settle(await h.nextPrepare());
      await redirected;
      final before = h.prepareCount;

      await h.replaceRouter(makeRouter());
      await h.navigator.reevaluateRoutes();
      expect(h.navigator.committedLocation?.path, '/login');
      expect(h.prepareCount, before);
    },
  );

  test(
    'retirement and a new session reject an old redirected intent',
    () async {
      final router = Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<void>(
            path: '/account',
            guard: (_) => '/login',
            builder: (_, _) => const _Leaf(),
          ),
          NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
        ],
      );
      final old = _MountedRouter(router);
      addTearDown(old.dispose);
      await old.mount();
      await old.settle(await old.nextPrepare());
      final redirected = old.navigator.goPath('/account');
      await old.settle(await old.nextPrepare());
      await redirected;
      final oldPrepares = old.prepareCount;

      old.dispose();
      expect(
        () => old.navigator.reevaluateRoutes(),
        throwsA(isA<StateError>()),
      );
      expect(old.prepareCount, oldPrepares);

      final next = _MountedRouter(router, epoch: 18);
      addTearDown(next.dispose);
      await next.mount();
      await next.settle(await next.nextPrepare());
      final nextPrepares = next.prepareCount;
      await next.navigator.reevaluateRoutes();
      expect(next.navigator.committedLocation?.path, '/');
      expect(next.prepareCount, nextPrepares);
    },
  );

  test(
    'changed intermediate redirect keeps the original go until allowed',
    () async {
      final source = _Refresh();
      var target = '/login';
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(
              path: '/account',
              guard: (_) => target.isEmpty ? null : target,
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(path: '/mfa', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());

      final initial = h.navigator.goPath('/account');
      await h.settle(await h.nextPrepare());
      await initial;
      expect(h.navigator.committedLocation?.path, '/login');
      final login = h.projection.single;

      source.signal();
      await h.pump();
      await h.pump();
      expect(h.prepareCount, 2);
      expect(h.projection.single, same(login));

      target = '/mfa';
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/mfa');

      target = '';
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/account');
    },
  );

  test('retry policy failure retains Login and the original intent', () async {
    final source = _Refresh();
    var mode = 0;
    final error = StateError('retry failed');
    final errors = <Object>[];
    setFrameworkErrorObserver((details) => errors.add(details.exception));
    addTearDown(() => setFrameworkErrorObserver(null));
    final h = _MountedRouter(
      Router(
        defaultLocation: '/',
        refreshListenable: source,
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<void>(
            path: '/account',
            guard: (_) {
              if (mode == 1) throw error;
              return mode == 2 ? null : '/login';
            },
            builder: (_, _) => const _Leaf(),
          ),
          NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
        ],
      ),
    );
    addTearDown(h.dispose);
    await h.mount();
    await h.settle(await h.nextPrepare());
    final go = h.navigator.goPath('/account');
    await h.settle(await h.nextPrepare());
    await go;
    final login = h.projection.single;
    mode = 1;

    source.signal();
    await h.pump();
    await h.pump();
    expect(errors, [same(error)]);
    await expectLater(h.navigator.reevaluateRoutes(), throwsA(same(error)));
    expect(errors, hasLength(1));
    expect(h.projection.single, same(login));
    expect(h.navigator.committedLocation?.path, '/login');

    mode = 2;
    source.signal();
    await h.settle(await h.nextPrepare());
    expect(h.navigator.committedLocation?.path, '/account');
    source.dispose();
  });

  test(
    'direct Login reevaluates its own guard without an original intent',
    () async {
      final source = _Refresh();
      var signedIn = false;
      final h = _MountedRouter(
        Router(
          defaultLocation: '/login',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(
              path: '/login',
              guard: (_) => signedIn ? '/' : null,
              builder: (_, _) => const _Leaf(),
            ),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/login');

      signedIn = true;
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/');
    },
  );

  for (final kind in [RouterIntentKind.push, RouterIntentKind.replace]) {
    for (final commit in [false, true]) {
      test(
        'redirected ${kind.name} native Back ${commit ? 'commit abandons' : 'cancel retains'} caller result',
        () async {
          final h = _MountedRouter(
            Router(
              defaultLocation: '/',
              routes: [
                NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
                NativeRoute<void>(
                  path: '/profile',
                  builder: (_, _) => const _Leaf(),
                ),
                NativeRoute<String>(
                  path: '/account',
                  guard: (_) => '/login',
                  builder: (_, _) => const _Leaf(),
                ),
                NativeRoute<void>(
                  path: '/login',
                  builder: (_, _) => const _Leaf(),
                ),
              ],
            ),
          );
          addTearDown(h.dispose);
          await h.mount();
          await h.settle(await h.nextPrepare());
          if (kind == RouterIntentKind.replace) {
            final profile = h.navigator.pushPath<void>('/profile');
            await h.settle(await h.nextPrepare());
            unawaited(profile.then<void>((_) {}));
          }

          final result = kind == RouterIntentKind.push
              ? h.navigator.pushPath<String>('/account')
              : h.navigator.replacePath<String>('/account');
          await h.settle(await h.nextPrepare());
          expect(h.navigator.committedLocation?.path, '/login');
          var completed = false;
          unawaited(result.then((_) => completed = true));

          await h.nativeBack(commit: commit);
          if (commit) {
            expect(await result, isNull);
          } else {
            await h.pump();
            expect(completed, isFalse);
            expect(h.navigator.committedLocation?.path, '/login');
            h.navigator.pop();
            await h.settle(await h.nextPrepare());
            expect(await result, isNull);
          }
        },
      );
    }

    test(
      'redirected ${kind.name} final type mismatch rejects before prepare',
      () async {
        var signedIn = false;
        final source = _Refresh();
        final h = _MountedRouter(
          Router(
            defaultLocation: '/',
            refreshListenable: source,
            routes: [
              NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
              NativeRoute<String>(
                path: '/account',
                guard: (_) => signedIn ? null : '/login',
                builder: (_, _) => const _Leaf(),
              ),
              NativeRoute<void>(
                path: '/login',
                builder: (_, _) => const _Leaf(),
              ),
            ],
          ),
        );
        addTearDown(() {
          h.dispose();
          source.dispose();
        });
        await h.mount();
        await h.settle(await h.nextPrepare());
        final result = kind == RouterIntentKind.push
            ? h.navigator.pushPath<int>('/account')
            : h.navigator.replacePath<int>('/account');
        await h.settle(await h.nextPrepare());
        expect(h.navigator.committedLocation?.path, '/login');
        final beforeRetry = h.prepareCount;

        signedIn = true;
        await expectLater(h.navigator.reevaluateRoutes(), throwsArgumentError);
        await expectLater(result, throwsArgumentError);
        expect(h.prepareCount, beforeRetry);
        expect(h.navigator.committedLocation?.path, '/login');
      },
    );

    test(
      'redirected ${kind.name} keeps the typed caller result unbound at Login',
      () async {
        final router = Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(
              path: '/profile',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<String>(
              path: '/account',
              guard: (_) => '/login',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        );
        final h = _MountedRouter(router);
        addTearDown(h.dispose);
        await h.mount();
        await h.settle(await h.nextPrepare());
        if (kind == RouterIntentKind.replace) {
          final profile = h.navigator.pushPath<void>('/profile');
          await h.settle(await h.nextPrepare());
          unawaited(profile.then<void>((_) {}));
        }

        final result = kind == RouterIntentKind.push
            ? h.navigator.pushPath<String>('/account')
            : h.navigator.replacePath<String>('/account');
        await h.settle(await h.nextPrepare());
        var completed = false;
        unawaited(result.then((_) => completed = true));
        await h.pump();
        expect(completed, isFalse);
        expect(h.navigator.committedLocation?.path, '/login');
        h.navigator.pop();
        await h.settle(await h.nextPrepare());
        expect(await result, isNull);
      },
    );

    test(
      'router guard binds ${kind.name} result only after Account commits',
      () async {
        var signedIn = false;
        final source = _Refresh();
        final router = Router(
          defaultLocation: '/',
          refreshListenable: source,
          guard: (state) =>
              !signedIn && state.location.path == '/account' ? '/login' : null,
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(
              path: '/profile',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<String>(
              path: '/account',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        );
        final h = _MountedRouter(router);
        addTearDown(() {
          h.dispose();
          source.dispose();
        });
        await h.mount();
        await h.settle(await h.nextPrepare());
        if (kind == RouterIntentKind.replace) {
          final profile = h.navigator.pushPath<void>('/profile');
          await h.settle(await h.nextPrepare());
          unawaited(profile.then<void>((_) {}));
        }

        final accountResult = kind == RouterIntentKind.push
            ? h.navigator.pushPath<String>('/account')
            : h.navigator.replacePath<String>('/account');
        var resultCompleted = false;
        unawaited(accountResult.then((_) => resultCompleted = true));
        await h.settle(await h.nextPrepare());
        expect(h.navigator.committedLocation?.path, '/login');
        expect(resultCompleted, isFalse);

        signedIn = true;
        source.signal();
        await h.settle(await h.nextPrepare());
        expect(h.navigator.committedLocation?.path, '/account');
        expect(resultCompleted, isFalse);
        h.navigator.pop<String>('approved');
        await h.settle(await h.nextPrepare());
        expect(await accountResult, 'approved');
        expect(resultCompleted, isTrue);
      },
    );
  }

  test(
    'one typed request survives Login, MFA, and final Account admission',
    () async {
      final source = _Refresh();
      String? redirect = '/login';
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<String>(
              path: '/account',
              guard: (_) => redirect,
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
            NativeRoute<int>(path: '/mfa', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());

      final result = h.navigator.pushPath<String>('/account');
      var completions = 0;
      unawaited(result.then((_) => completions++));
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/login');

      redirect = '/mfa';
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/mfa');
      expect(completions, 0);

      redirect = null;
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/account');
      expect(completions, 0);

      h.navigator.pop<String>('done');
      await h.settle(await h.nextPrepare());
      expect(await result, 'done');
      expect(completions, 1);
    },
  );

  test(
    'retry policy error leaves typed request pending for a later refresh',
    () async {
      final source = _Refresh();
      var mode = 0;
      final failure = StateError('retry failed');
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<String>(
              path: '/account',
              guard: (_) {
                if (mode == 1) throw failure;
                return mode == 2 ? null : '/login';
              },
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());

      final result = h.navigator.pushPath<String>('/account');
      var completed = false;
      unawaited(result.then((_) => completed = true));
      await h.settle(await h.nextPrepare());
      mode = 1;
      await expectLater(h.navigator.reevaluateRoutes(), throwsA(same(failure)));
      expect(h.navigator.committedLocation?.path, '/login');
      expect(completed, isFalse);

      mode = 2;
      source.signal();
      await h.settle(await h.nextPrepare());
      h.navigator.pop<String>('recovered');
      await h.settle(await h.nextPrepare());
      expect(await result, 'recovered');
    },
  );

  test(
    'failed explicit navigation retains typed request; committed departure abandons it',
    () async {
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<String>(
              path: '/account',
              guard: (_) => '/login',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(
              path: '/rejected',
              guard: (_) => '/missing',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/other', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      final result = h.navigator.pushPath<String>('/account');
      var completed = false;
      unawaited(result.then((_) => completed = true));
      await h.settle(await h.nextPrepare());
      await expectLater(
        h.navigator.goPath('/rejected'),
        throwsA(isA<RouterPolicyException>()),
      );
      expect(completed, isFalse);
      expect(h.navigator.committedLocation?.path, '/login');

      final cancelled = h.navigator.goPath('/other');
      await h.cancel(await h.nextPrepare());
      await expectLater(cancelled, throwsA(isA<NavigationFailure>()));
      expect(completed, isFalse);
      expect(h.navigator.committedLocation?.path, '/login');

      final departure = h.navigator.goPath('/other');
      expect(completed, isFalse);
      await h.settle(await h.nextPrepare());
      await departure;
      expect(await result, isNull);
      expect(completed, isTrue);
    },
  );

  for (final resolutionBeforeBackOutcome in [false, true]) {
    for (final commitBack in [false, true]) {
      test(
        'redirected retry ${resolutionBeforeBackOutcome ? 'queued behind' : 'awaiting'} native Back ${commitBack ? 'commit' : 'cancellation'}',
        () async {
          final pending = Completer<String?>();
          var retrying = false;
          final h = _MountedRouter(
            Router(
              defaultLocation: '/',
              routes: [
                NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
                NativeRoute<String>(
                  path: '/account',
                  guard: (_) => retrying ? pending.future : '/login',
                  builder: (_, _) => const _Leaf(),
                ),
                NativeRoute<void>(
                  path: '/login',
                  builder: (_, _) => const _Leaf(),
                ),
              ],
            ),
          );
          addTearDown(h.dispose);
          await h.mount();
          await h.settle(await h.nextPrepare());

          final callerResult = h.navigator.pushPath<String>('/account');
          await h.settle(await h.nextPrepare());
          expect(h.navigator.committedLocation?.path, '/login');
          final login = h.projection.last;
          final preparesBeforeRetry = h.prepareCount;
          var callerCompleted = false;
          unawaited(callerResult.then((_) => callerCompleted = true));

          retrying = true;
          final retry = h.navigator.reevaluateRoutes();
          final staleRetry = commitBack
              ? expectLater(retry, throwsA(isA<NavigationFailure>()))
              : null;
          await h.pump();
          h.beginNativeBack();
          if (resolutionBeforeBackOutcome) {
            pending.complete(null);
            await h.pump();
            expect(h.prepareCount, preparesBeforeRetry);
            expect(h.projection.last, same(login));
          }

          await h.finishNativeBack(commit: commitBack);
          if (!resolutionBeforeBackOutcome) pending.complete(null);

          if (commitBack) {
            await staleRetry;
            expect(await callerResult, isNull);
            expect(h.prepareCount, preparesBeforeRetry);
            expect(h.navigator.committedLocation?.path, '/');
            expect(h.projection, isNot(contains(login)));
          } else {
            await h.settle(await h.nextPrepare());
            await retry;
            expect(callerCompleted, isFalse);
            expect(h.navigator.committedLocation?.path, '/account');
            expect(h.prepareCount, preparesBeforeRetry + 1);

            h.navigator.pop<String>('approved');
            await h.settle(await h.nextPrepare());
            expect(await callerResult, 'approved');
          }
          expect(callerCompleted, isTrue);
        },
      );
    }
  }

  test('direct Login push owns its own typed route result', () async {
    final h = _MountedRouter(
      Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<String>(path: '/login', builder: (_, _) => const _Leaf()),
        ],
      ),
    );
    addTearDown(h.dispose);
    await h.mount();
    await h.settle(await h.nextPrepare());

    final result = h.navigator.pushPath<String>('/login');
    await h.settle(await h.nextPrepare());
    h.navigator.pop<String>('signed-in');
    await h.settle(await h.nextPrepare());
    expect(await result, 'signed-in');
  });

  test(
    'permanent redirect dismissal abandons only the original request',
    () async {
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<String>(
              path: '/deprecated',
              guard: (_) => '/new-place',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<int>(
              path: '/new-place',
              builder: (_, _) => const _Leaf(),
            ),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      final redirected = h.navigator.pushPath<String>('/deprecated');
      var completed = false;
      unawaited(redirected.then((_) => completed = true));
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/new-place');
      expect(completed, isFalse);

      h.navigator.pop();
      await h.settle(await h.nextPrepare());
      expect(await redirected, isNull);

      final direct = h.navigator.pushPath<int>('/new-place');
      await h.settle(await h.nextPrepare());
      h.navigator.pop<int>(42);
      await h.settle(await h.nextPrepare());
      expect(await direct, 42);
    },
  );

  test(
    'superseded in-flight redirect still owns its pending caller result',
    () async {
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<String>(
              path: '/account',
              guard: (_) => '/login',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
            NativeRoute<void>(path: '/other', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      final result = h.navigator.pushPath<String>('/account');
      var completed = false;
      unawaited(result.then((_) => completed = true));
      final loginPrepare = await h.nextPrepare();
      final competing = h.navigator.goPath('/other');

      await h.settle(loginPrepare);
      expect(h.navigator.committedLocation?.path, '/login');
      expect(completed, isFalse);

      await h.settle(await h.nextPrepare());
      await competing;
      expect(h.navigator.committedLocation?.path, '/other');
      expect(await result, isNull);
    },
  );

  test(
    'initial typed policy failure errors caller without preparing',
    () async {
      final failure = StateError('initial guard failed');
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<String>(
              path: '/account',
              guard: (_) => throw failure,
              builder: (_, _) => const _Leaf(),
            ),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      final before = h.prepareCount;
      final result = h.navigator.pushPath<String>('/account');
      await expectLater(result, throwsA(same(failure)));
      expect(h.prepareCount, before);
      expect(h.navigator.committedLocation?.path, '/');
    },
  );

  test(
    'redirected replacement settles the displaced top on first commit',
    () async {
      var signedIn = false;
      final source = _Refresh();
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<String>(
              path: '/profile',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<String>(
              path: '/account',
              guard: (_) => signedIn ? null : '/login',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());
      final profileResult = h.navigator.pushPath<String>('/profile');
      await h.settle(await h.nextPrepare());

      final accountResult = h.navigator.replacePath<String>('/account');
      await h.settle(await h.nextPrepare());
      expect(await profileResult, isNull);
      expect(h.navigator.committedLocation?.path, '/login');

      signedIn = true;
      source.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/account');
      h.navigator.pop<String>('done');
      await h.settle(await h.nextPrepare());
      expect(await accountResult, 'done');
    },
  );

  test(
    'retirement abandons a typed request and late retry cannot bind',
    () async {
      final source = _Refresh();
      final pending = Completer<String?>();
      var awaiting = false;
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: source,
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<String>(
              path: '/account',
              guard: (_) => awaiting ? pending.future : '/login',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        source.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());
      final result = h.navigator.pushPath<String>('/account');
      await h.settle(await h.nextPrepare());

      awaiting = true;
      source.signal();
      await h.pump();
      final before = h.prepareCount;
      h.root.update(
        NativeControlRoot(
          navigationSessionEpoch: h.epoch,
          child: const SizedBox(width: 400, height: 800),
        ),
      );
      await h.pump();
      final retirement = h.consumer.commands.lastWhere(
        (command) => command.action == NativeNavigationAction.retireNavigator,
      );
      h.root.dispatchEvent(
        h._event!,
        NativeNavigationEvent.navigatorReleased(
          retirement.identity,
          h.projection.map((entry) => entry.presentationId).toList(),
        ),
      );
      await h.pump();
      pending.complete(null);
      expect(await result, isNull);
      expect(h.prepareCount, before);
    },
  );

  test('alternative RouterDriver binds the original typed result', () async {
    final driver = _ResultDriver();
    final h = _MountedRouter(driver);
    addTearDown(h.dispose);
    await h.mount();
    await h.settle(await h.nextPrepare());

    final result = h.navigator.pushPath<String>('/account');
    await h.settle(await h.nextPrepare());
    expect(h.navigator.committedLocation?.path, '/login');

    driver.accountAllowed = true;
    final reevaluation = h.navigator.reevaluateRoutes();
    await h.settle(await h.nextPrepare());
    await reevaluation;
    expect(h.navigator.committedLocation?.path, '/account');

    h.navigator.pop<String>('driver-result');
    await h.settle(await h.nextPrepare());
    expect(await result, 'driver-result');
  });

  test(
    'same-isolate session teardown abandons an unbound typed result',
    () async {
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<String>(
              path: '/account',
              guard: (_) => '/login',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());
      final result = h.navigator.pushPath<String>('/account');
      await h.settle(await h.nextPrepare());

      h.resetSession();
      expect(await result, isNull);
    },
  );

  test('typed request binds before reentrant committed-route pop', () async {
    final driver = _ResultDriver();
    final h = _MountedRouter(driver);
    addTearDown(h.dispose);
    await h.mount();
    await h.settle(await h.nextPrepare());

    final result = h.navigator.pushPath<String>('/account');
    await h.settle(await h.nextPrepare());
    driver.onCommit = (snapshot) {
      if (snapshot.committedLocation?.path != '/account') return;
      driver.onCommit = null;
      h.navigator.pop<String>('immediate');
    };

    driver.accountAllowed = true;
    final reevaluation = h.navigator.reevaluateRoutes();
    await h.settle(await h.nextPrepare());
    await reevaluation;
    await h.settle(await h.nextPrepare());
    expect(await result, 'immediate');
    expect(h.navigator.committedLocation?.path, '/');
  });

  test('unannotated route returns a typed direct push result', () async {
    final signedIn = <bool>[true];
    final h = _MountedRouter(
      Router(
        defaultLocation: '/',
        routes: [
          NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute(
            path: '/account',
            guard: (_) => signedIn.single ? null : '/login',
            builder: (_, _) => const _Leaf(),
          ),
          NativeRoute(path: '/login', builder: (_, _) => const _Leaf()),
        ],
      ),
    );
    addTearDown(h.dispose);
    await h.mount();
    await h.settle(await h.nextPrepare());

    final result = h.navigator.pushPath<_AccountResult>('/account');
    await h.settle(await h.nextPrepare());
    h.navigator.pop(_AccountResult.approved);
    await h.settle(await h.nextPrepare());
    expect(await result, _AccountResult.approved);
  });

  test('inline and separate unannotated declarations infer broad pages', () {
    final separate = NativeRoute(
      path: '/account',
      builder: (_, _) => const _Leaf(),
    );
    final inline = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
        NativeRoute(path: '/account', builder: (_, _) => const _Leaf()),
      ],
    );
    final inserted = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
        separate,
      ],
    );
    final request = RouterIntent(RouterIntentKind.push, Uri.parse('/account'));
    final snapshot = RouterSnapshot(
      revision: 0,
      entries: const [],
      committedLocation: null,
    );

    for (final router in [inline, inserted]) {
      expect(router.routes.last.runtimeType, NativeRoute<Object?>);
      final resolved = router.resolve(request, snapshot) as RouterConfiguration;
      expect(resolved.hierarchy.last.runtimeType, NavigationPage<Object?>);
    }
  });

  test(
    'explicit broad declarations differ from a concrete void contract',
    () async {
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute<dynamic>(
              path: '/dynamic',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<Object?>(
              path: '/object',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute<void>(path: '/void', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      for (final path in ['/dynamic', '/object']) {
        final result = h.navigator.pushPath<_AccountResult>(path);
        await h.settle(await h.nextPrepare());
        h.navigator.pop(_AccountResult.approved);
        await h.settle(await h.nextPrepare());
        expect(await result, _AccountResult.approved);
      }

      final prepares = h.prepareCount;
      expect(
        () => h.navigator.pushPath<_AccountResult>('/void'),
        throwsArgumentError,
      );
      expect(h.prepareCount, prepares);
    },
  );

  test('separately declared route accepts a typed named push', () async {
    final account = NativeRoute(
      path: '/account',
      name: 'account',
      builder: (_, _) => const _Leaf(),
    );
    final h = _MountedRouter(
      Router(
        defaultLocation: '/',
        routes: [
          NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
          account,
        ],
      ),
    );
    addTearDown(h.dispose);
    await h.mount();
    await h.settle(await h.nextPrepare());

    final result = h.navigator.pushNamed<String>('account');
    await h.settle(await h.nextPrepare());
    h.navigator.pop('named');
    await h.settle(await h.nextPrepare());
    expect(await result, 'named');
  });

  for (final named in [false, true]) {
    test(
      'unannotated typed ${named ? 'replaceNamed' : 'replacePath'} result',
      () async {
        final h = _MountedRouter(
          Router(
            defaultLocation: '/',
            routes: [
              NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
              NativeRoute(
                path: '/account',
                name: 'account',
                builder: (_, _) => const _Leaf(),
              ),
            ],
          ),
        );
        addTearDown(h.dispose);
        await h.mount();
        await h.settle(await h.nextPrepare());
        final original = h.navigator.pushPath<Object?>('/account');
        await h.settle(await h.nextPrepare());

        final result = named
            ? h.navigator.replaceNamed<String>('account')
            : h.navigator.replacePath<String>('/account');
        await h.settle(await h.nextPrepare());
        expect(await original, isNull);
        h.navigator.pop('replacement');
        await h.settle(await h.nextPrepare());
        expect(await result, 'replacement');
      },
    );
  }

  test(
    'broad result accepts a subtype and rejects an incompatible value after settlement',
    () async {
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute(path: '/account', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      final accepted = h.navigator.pushPath<num>('/account');
      await h.settle(await h.nextPrepare());
      h.navigator.pop(7);
      await h.settle(await h.nextPrepare());
      expect(await accepted, 7);

      final rejected = h.navigator.pushPath<String>('/account');
      final rejection = expectLater(rejected, throwsArgumentError);
      await h.settle(await h.nextPrepare());
      h.navigator.pop(7);
      await h.settle(await h.nextPrepare());
      await rejection;
      expect(h.navigator.committedLocation?.path, '/');
    },
  );

  test(
    'unannotated protected route forwards the typed result after refresh',
    () async {
      var signedIn = false;
      var accountGuardCalls = 0;
      final refresh = _Refresh();
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: refresh,
          routes: [
            NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute(
              path: '/account',
              guard: (_) {
                accountGuardCalls++;
                return signedIn ? null : '/login';
              },
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        refresh.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());

      final result = h.navigator.pushPath<_AccountResult>('/account');
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/login');
      expect(accountGuardCalls, 1);

      signedIn = true;
      refresh.signal();
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/account');
      expect(accountGuardCalls, 2);
      h.navigator.pop(_AccountResult.approved);
      await h.settle(await h.nextPrepare());
      expect(await result, _AccountResult.approved);
    },
  );

  test(
    'unannotated protected caller returns null on native Back at Login',
    () async {
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          routes: [
            NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
            NativeRoute(
              path: '/account',
              guard: (_) => '/login',
              builder: (_, _) => const _Leaf(),
            ),
            NativeRoute(path: '/login', builder: (_, _) => const _Leaf()),
          ],
        ),
      );
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      final result = h.navigator.pushPath<_AccountResult>('/account');
      await h.settle(await h.nextPrepare());
      expect(h.navigator.committedLocation?.path, '/login');
      await h.nativeBack(commit: true);
      expect(await result, isNull);
      expect(h.navigator.committedLocation?.path, '/');
    },
  );

  test('unannotated admitted caller returns null on native Back', () async {
    final h = _MountedRouter(
      Router(
        defaultLocation: '/',
        routes: [
          NativeRoute(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute(path: '/account', builder: (_, _) => const _Leaf()),
        ],
      ),
    );
    addTearDown(h.dispose);
    await h.mount();
    await h.settle(await h.nextPrepare());

    final result = h.navigator.pushPath<_AccountResult>('/account');
    await h.settle(await h.nextPrepare());
    await h.nativeBack(commit: true);
    expect(await result, isNull);
    expect(h.navigator.committedLocation?.path, '/');
  });

  test(
    'one unannotated declaration serves independent typed occurrences',
    () async {
      final account = NativeRoute(
        path: 'account',
        builder: (_, _) => const _Leaf(),
      );
      final refresh = _Refresh();
      final h = _MountedRouter(
        Router(
          defaultLocation: '/',
          refreshListenable: refresh,
          routes: [
            NativeRoute(
              path: '/',
              builder: (_, _) => const _Leaf(),
              routes: [account],
            ),
          ],
        ),
      );
      addTearDown(() {
        h.dispose();
        refresh.dispose();
      });
      await h.mount();
      await h.settle(await h.nextPrepare());

      final first = h.navigator.pushPath<int>('/account');
      await h.settle(await h.nextPrepare());
      final retained = h.projection.last;
      final prepares = h.prepareCount;
      refresh.signal();
      await h.pump();
      expect(h.prepareCount, prepares);
      expect(h.projection.last, same(retained));
      h.navigator.pop(1);
      await h.settle(await h.nextPrepare());
      expect(await first, 1);

      final second = h.navigator.pushPath<String>('/account');
      await h.settle(await h.nextPrepare());
      h.navigator.pop('second');
      await h.settle(await h.nextPrepare());
      expect(await second, 'second');
    },
  );

  test(
    'broad alternative driver page uses the same typed result boundary',
    () async {
      final driver = _ResultDriver()..broadAccount = true;
      final h = _MountedRouter(driver);
      addTearDown(h.dispose);
      await h.mount();
      await h.settle(await h.nextPrepare());

      final result = h.navigator.pushPath<String>('/account');
      await h.settle(await h.nextPrepare());
      driver.accountAllowed = true;
      final retry = h.navigator.reevaluateRoutes();
      await h.settle(await h.nextPrepare());
      await retry;
      h.navigator.pop('driver');
      await h.settle(await h.nextPrepare());
      expect(await result, 'driver');
    },
  );
}
