import 'dart:async';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';
import 'package:test/test.dart';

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

class _Page extends StatefulWidget {
  const _Page(this.state, this.created, this.built);

  final NativeRouteState state;
  final void Function() created;
  final void Function(NativeRouteState) built;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  @override
  void initState() {
    super.initState();
    widget.created();
  }

  @override
  Widget build(BuildContext context) {
    widget.built(widget.state);
    return const SizedBox(width: 100, height: 100, child: _Leaf());
  }
}

class _AlternateDriver implements RouterDriver {
  @override
  final Uri defaultLocation = Uri.parse('/');

  final committed = <Uri?>[];
  void Function(RouterSnapshot)? onCommit;
  FutureOr<RouterConfiguration> Function(RouterIntent, RouterSnapshot)?
  customResolve;

  @override
  FutureOr<RouterConfiguration> resolve(
    RouterIntent intent,
    RouterSnapshot snapshot,
  ) => customResolve?.call(intent, snapshot) ?? configuration(intent.location);

  RouterConfiguration configuration(
    Uri location, {
    RouterIntent? redirectedFrom,
  }) {
    final path = location.path;
    if (path != '/' && path != '/other') {
      throw ArgumentError.value(location, 'location');
    }

    return RouterConfiguration(
      location: location,
      hierarchy: [
        NavigationPage<void>(
          key: ValueKey(path),
          location: location,
          configuration: path,
          builder: (_) => const _Leaf(),
        ),
      ],
      redirectedFrom: redirectedFrom,
    );
  }

  @override
  Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const {},
    Map<String, List<String>> queryParameters = const {},
  }) {
    if (pathParameters.isNotEmpty || queryParameters.isNotEmpty) {
      throw ArgumentError('This driver has no parameters.');
    }
    return switch (name) {
      'home' => Uri.parse('/'),
      'other' => Uri.parse('/other'),
      _ => throw ArgumentError.value(name, 'name'),
    };
  }

  @override
  void didCommit(RouterSnapshot snapshot) {
    committed.add(snapshot.committedLocation);
    onCommit?.call(snapshot);
  }
}

class _CapturingDriver extends _AlternateDriver {
  final contexts = <String, BuildContext>{};

  @override
  RouterConfiguration configuration(
    Uri location, {
    RouterIntent? redirectedFrom,
  }) {
    final path = location.path;

    return RouterConfiguration(
      location: location,
      hierarchy: [
        NavigationPage<void>(
          key: ValueKey(path),
          location: location,
          configuration: path,
          builder: (context) {
            contexts[path] = context;

            return const _Leaf();
          },
        ),
      ],
      redirectedFrom: redirectedFrom,
    );
  }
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

void _mountedRouterWithOlderSheetHost(int platform) {
  test(
    'mounted RouterDriver and platform sheet options on older host $platform',
    () async {
      final driver = _AlternateDriver();
      late NavigatorState navigator;
      final root =
          NativeControlRoot(
            navigationSessionEpoch: 17,
            child: Navigator(
              router: driver,
              onGenerateInitialRoutes: (owner, _) {
                navigator = owner;
                return [];
              },
            ),
          ).createElement()..updateMeasurementContext(
            ConfiguredButtonMeasurementContext(
              platform: platform,
              mappingVersion: 1,
              metricContextSerial: 1,
              density: 2,
              locale: 'en',
              resourceIdentity: 'old-native-host',
            ),
          );
      final consumer = _Consumer();
      final layout = LayoutOwner();
      final engine = NativelyEngine(layoutOwner: layout, consumer: consumer)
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
      root.mount(null, null);
      root.layoutNode.attach(layout);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });

      engine.flush();
      root.didMountNativeContentRoot();
      await Future<void>.delayed(Duration.zero);
      engine.flush();

      final event = NativeEventDescriptor(
        nodeId: NativeNodeId(consumer.commands.first.identity.navigatorId),
        eventType: 'navigation',
      );
      var revision = 0;
      Future<NativeNavigationPresentation> settleNext(
        List<NativeNavigationPresentation> projection,
        List<int> released,
      ) async {
        await Future<void>.delayed(Duration.zero);
        engine.flush();
        final prepare = consumer.commands.lastWhere(
          (command) => command.action == NativeNavigationAction.prepare,
        );
        final incoming = prepare.edits.last.incoming!;
        root.dispatchEvent(
          event,
          NativeNavigationEvent.metrics(
            prepare.identity,
            incoming.presentationId,
            platform == 1 ? 2 : 1,
            _environment,
          ),
        );
        engine.flush();
        await Future<void>.delayed(Duration.zero);
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.began(prepare.identity),
        );
        root.dispatchEvent(
          event,
          NativeNavigationEvent.settled(
            prepare.identity,
            NavigationOutcome.committed,
            ++revision,
            0,
            [...projection, incoming],
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(prepare.identity, released),
        );
        engine.flush();
        return incoming;
      }

      final home = await settleNext([], []);
      expect(navigator.committedLocation?.path, '/');
      expect(driver.committed.last?.path, '/');

      expect(Navigator.supportsAndroidSheetStopsOf(navigator.context), isFalse);
      expect(
        Navigator.supportsIOSSheetContentDetentOf(navigator.context),
        isFalse,
      );
      final iosContent = IOSSheetOptions(detents: const [.content, .large]);
      final androidStops = AndroidSheetOptions(stops: const [.content, .full]);
      final beforeUnsupported = consumer.commands.length;
      await expectLater(
        () => navigator.push<void>(
          NativePageRoute<void>(
            presentation: platform == 1
                ? NavigationPresentation.sheet(ios: iosContent)
                : NavigationPresentation.sheet(android: androidStops),
            builder: (_) => const _Leaf(),
          ),
        ),
        throwsUnsupportedError,
      );
      engine.flush();
      expect(consumer.commands, hasLength(beforeUnsupported));
      expect(navigator.committedLocation?.path, '/');

      final legacy = platform == 1
          ? NavigationPresentation.sheet(
              ios: IOSSheetOptions(initialDetent: .large),
            )
          : NavigationPresentation.sheet(
              android: AndroidSheetOptions(initialState: .expanded),
            );
      final route = NativePageRoute<void>(
        presentation: platform == 1
            ? NavigationPresentation.sheet(
                ios: legacy.ios,
                android: androidStops,
              )
            : NavigationPresentation.sheet(
                ios: iosContent,
                android: legacy.android,
              ),
        builder: (_) => const _Leaf(),
      );
      final oldHostPush = navigator.push(route);
      final projected = await settleNext([home], []);
      expect(projected.kind, legacy);
      expect(route.presentation, isNot(legacy));

      Future<void> settlePop(NativeNavigationPresentation outgoing) async {
        navigator.pop();
        await Future<void>.delayed(Duration.zero);
        engine.flush();
        final pop = consumer.commands.lastWhere(
          (command) => command.action == NativeNavigationAction.prepare,
        );
        root.dispatchEvent(event, NativeNavigationEvent.began(pop.identity));
        root.dispatchEvent(
          event,
          NativeNavigationEvent.settled(
            pop.identity,
            NavigationOutcome.committed,
            ++revision,
            0,
            [home],
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(pop.identity, [
            outgoing.presentationId,
          ]),
        );
        engine.flush();
      }

      await settlePop(projected);
      await oldHostPush;

      final pushed = navigator.pushNamed<void>('other');
      final other = await settleNext([home], []);
      expect(navigator.committedLocation?.path, '/other');
      expect(driver.committed.last?.path, '/other');

      await settlePop(other);
      await pushed;
      expect(navigator.committedLocation?.path, '/');
      expect(driver.committed.last?.path, '/');

      late Future<void> reentrant;
      driver.onCommit = (snapshot) {
        if (snapshot.committedLocation?.path != '/other') return;
        driver.onCommit = null;
        reentrant = navigator.goNamed('home');
      };
      final goOther = navigator.goNamed('other');
      final nextOther = await settleNext([], [home.presentationId]);
      await goOther;
      expect(navigator.committedLocation?.path, '/other');

      final replacementHome = await settleNext([], [nextOther.presentationId]);
      await reentrant;
      expect(navigator.committedLocation?.path, '/');
      expect(driver.committed.last?.path, '/');

      final pending = Completer<RouterConfiguration>();
      driver.customResolve = (intent, _) => intent.location.path == '/other'
          ? pending.future
          : driver.configuration(intent.location);
      final stale = navigator.goNamed('other');
      final preparesBeforeStale = consumer.commands
          .where((command) => command.action == NativeNavigationAction.prepare)
          .length;
      await navigator.goNamed('home');
      pending.complete(driver.configuration(Uri.parse('/other')));
      await expectLater(stale, throwsA(isA<NavigationFailure>()));
      expect(navigator.committedLocation?.path, '/');
      expect(
        consumer.commands
            .where(
              (command) => command.action == NativeNavigationAction.prepare,
            )
            .length,
        preparesBeforeStale,
      );

      driver.customResolve = (intent, _) => intent.location.path == '/other'
          ? driver.configuration(Uri.parse('/'), redirectedFrom: intent)
          : driver.configuration(intent.location);
      await navigator.goNamed('other');
      expect(navigator.committedLocation?.path, '/');

      driver.customResolve = null;
      final resumed = navigator.reevaluateRoutes();
      await settleNext([], [replacementHome.presentationId]);
      await resumed;
      expect(navigator.committedLocation?.path, '/other');

      final preparesBeforeReevaluation = consumer.commands
          .where((command) => command.action == NativeNavigationAction.prepare)
          .length;
      await navigator.reevaluateRoutes();
      expect(navigator.committedLocation?.path, '/other');
      expect(
        consumer.commands
            .where(
              (command) => command.action == NativeNavigationAction.prepare,
            )
            .length,
        preparesBeforeReevaluation,
      );

      final failure = StateError('alternative driver policy failed');
      driver.customResolve = (_, _) =>
          Future<RouterConfiguration>.error(failure);
      await expectLater(navigator.reevaluateRoutes(), throwsA(same(failure)));
      expect(navigator.committedLocation?.path, '/other');
      expect(
        consumer.commands
            .where(
              (command) => command.action == NativeNavigationAction.prepare,
            )
            .length,
        preparesBeforeReevaluation,
      );
    },
  );
}

void main() {
  for (final platform in [1, 2]) {
    _mountedRouterWithOlderSheetHost(platform);
  }

  test(
    'query-only go updates builder state and retains mounted State',
    () async {
      var creations = 0;
      var productCanImplyBack = false;
      final built = <NativeRouteState>[];
      final router = Router(
        defaultLocation: '/store/42?tag=a',
        routes: [
          NativeRoute<String>(
            path: '/top-sheet',
            presentation: const NavigationPresentation.sheet(),
            builder: (context, state) {
              expect(NavigationActivity.canImplyPageBack(context), isFalse);
              return const _Leaf();
            },
          ),
          NativeRoute<Object?>(
            path: '/store/:storeId',
            name: 'store',
            builder: (context, state) {
              expect(NavigationActivity.canImplyPageBack(context), isFalse);
              return _Page(state, () => creations++, built.add);
            },
            routes: [
              NativeRoute<String>(
                path: 'product/:productId',
                name: 'product',
                builder: (context, state) {
                  productCanImplyBack = NavigationActivity.canImplyPageBack(
                    context,
                  );
                  return const _Leaf();
                },
              ),
              NativeRoute<String>(
                path: 'modal',
                presentation: NavigationPresentation.modal,
                builder: (context, state) {
                  expect(NavigationActivity.canImplyPageBack(context), isFalse);
                  return const _Leaf();
                },
              ),
              NativeRoute<String>(
                path: 'sheet',
                presentation: const NavigationPresentation.sheet(),
                builder: (context, state) {
                  expect(NavigationActivity.canImplyPageBack(context), isFalse);
                  return const _Leaf();
                },
              ),
            ],
          ),
        ],
      );
      late NavigatorState navigator;
      final root = NativeControlRoot(
        navigationSessionEpoch: 7,
        child: Navigator(
          router: router,
          onGenerateInitialRoutes: (owner, _) {
            navigator = owner;
            return [];
          },
        ),
      ).createElement();
      final consumer = _Consumer();
      final layout = LayoutOwner();
      final engine = NativelyEngine(layoutOwner: layout, consumer: consumer)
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
      root.mount(null, null);
      root.layoutNode.attach(layout);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });

      engine.flush();
      root.didMountNativeContentRoot();
      await Future<void>.delayed(Duration.zero);
      engine.flush();

      final initial = consumer.commands.singleWhere(
        (command) => command.action == NativeNavigationAction.prepare,
      );
      final firstPresentation = initial.edits.single.incoming!;
      final event = NativeEventDescriptor(
        nodeId: NativeNodeId(initial.identity.navigatorId),
        eventType: 'navigation',
      );
      root.dispatchEvent(
        event,
        NativeNavigationEvent.metrics(
          initial.identity,
          firstPresentation.presentationId,
          1,
          _environment,
        ),
      );
      engine.flush();
      await Future<void>.delayed(Duration.zero);
      engine.flush();
      root.dispatchEvent(event, NativeNavigationEvent.began(initial.identity));
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          initial.identity,
          NavigationOutcome.committed,
          1,
          0,
          [firstPresentation],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(initial.identity, const []),
      );
      engine.flush();

      expect(navigator.committedLocation.toString(), '/store/42?tag=a');
      expect(creations, 1);
      expect(built.last.queryParameters['tag'], ['a']);

      final operation = navigator.goPath('/store/42?tag=b&tag=c');
      await Future<void>.delayed(Duration.zero);
      engine.flush();
      final next = consumer.commands.lastWhere(
        (command) => command.action == NativeNavigationAction.prepare,
      );
      expect(next.identity, isNot(initial.identity));
      root.dispatchEvent(event, NativeNavigationEvent.began(next.identity));
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          next.identity,
          NavigationOutcome.committed,
          2,
          0,
          [firstPresentation],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(next.identity, const []),
      );
      engine.flush();
      await operation;

      expect(navigator.committedLocation.toString(), '/store/42?tag=b&tag=c');
      expect(creations, 1);

      expect(() => navigator.goPath('/top-sheet'), throwsArgumentError);
      expect(
        () => navigator.replacePath<String>('/top-sheet'),
        throwsArgumentError,
      );
      expect(navigator.committedLocation.toString(), '/store/42?tag=b&tag=c');

      final topSheet = navigator.pushPath<String>('/top-sheet');
      await Future<void>.delayed(Duration.zero);
      engine.flush();
      final topPrepare = consumer.commands.lastWhere(
        (command) => command.action == NativeNavigationAction.prepare,
      );
      final topPresentation = topPrepare.edits.single.incoming!;
      expect(topPresentation.kind, const NavigationPresentation.sheet());
      expect(topPresentation.presenterId, firstPresentation.presentationId);

      root.dispatchEvent(
        event,
        NativeNavigationEvent.metrics(
          topPrepare.identity,
          topPresentation.presentationId,
          1,
          _environment,
        ),
      );
      engine.flush();
      await Future<void>.delayed(Duration.zero);
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.began(topPrepare.identity),
      );
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          topPrepare.identity,
          NavigationOutcome.committed,
          3,
          0,
          [firstPresentation, topPresentation],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(topPrepare.identity, const []),
      );
      engine.flush();
      expect(navigator.committedLocation?.path, '/top-sheet');

      navigator.pop('done');
      await Future<void>.delayed(Duration.zero);
      engine.flush();
      final topPop = consumer.commands.lastWhere(
        (command) => command.action == NativeNavigationAction.prepare,
      );
      root.dispatchEvent(event, NativeNavigationEvent.began(topPop.identity));
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          topPop.identity,
          NavigationOutcome.committed,
          4,
          0,
          [firstPresentation],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(topPop.identity, [
          topPresentation.presentationId,
        ]),
      );
      engine.flush();
      expect(await topSheet, 'done');
      expect(navigator.committedLocation.toString(), '/store/42?tag=b&tag=c');

      var revision = 4;
      for (final (path, kind) in [
        ('modal', NavigationPresentation.modal),
        ('sheet', const NavigationPresentation.sheet()),
      ]) {
        final result = navigator.pushPath<String>('/store/42/$path');
        await Future<void>.delayed(Duration.zero);
        engine.flush();

        final prepare = consumer.commands.lastWhere(
          (command) => command.action == NativeNavigationAction.prepare,
        );
        final incoming = prepare.edits.single.incoming!;
        expect(incoming.kind, kind);
        expect(incoming.presenterId, firstPresentation.presentationId);

        root.dispatchEvent(
          event,
          NativeNavigationEvent.metrics(
            prepare.identity,
            incoming.presentationId,
            1,
            _environment,
          ),
        );
        engine.flush();
        await Future<void>.delayed(Duration.zero);
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.began(prepare.identity),
        );
        root.dispatchEvent(
          event,
          NativeNavigationEvent.settled(
            prepare.identity,
            NavigationOutcome.committed,
            ++revision,
            0,
            [firstPresentation, incoming],
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(prepare.identity, const []),
        );
        engine.flush();
        expect(navigator.committedLocation?.path, '/store/42/$path');

        navigator.pop('done');
        await Future<void>.delayed(Duration.zero);
        engine.flush();
        final pop = consumer.commands.lastWhere(
          (command) => command.action == NativeNavigationAction.prepare,
        );
        root.dispatchEvent(event, NativeNavigationEvent.began(pop.identity));
        root.dispatchEvent(
          event,
          NativeNavigationEvent.settled(
            pop.identity,
            NavigationOutcome.committed,
            ++revision,
            0,
            [firstPresentation],
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(pop.identity, [
            incoming.presentationId,
          ]),
        );
        engine.flush();
        expect(await result, 'done');
        expect(navigator.committedLocation?.path, '/store/42');
      }
      expect(built.last.queryParameters['tag'], ['b', 'c']);

      final pushed = navigator.pushPath<String>('/store/42/product/100');
      await Future<void>.delayed(Duration.zero);
      engine.flush();
      final push = consumer.commands.lastWhere(
        (command) => command.action == NativeNavigationAction.prepare,
      );
      final product = push.edits.single.incoming!;
      expect(navigator.committedLocation.toString(), '/store/42?tag=b&tag=c');
      root.dispatchEvent(
        event,
        NativeNavigationEvent.metrics(
          push.identity,
          product.presentationId,
          1,
          _environment,
        ),
      );
      engine.flush();
      await Future<void>.delayed(Duration.zero);
      engine.flush();
      root.dispatchEvent(event, NativeNavigationEvent.began(push.identity));
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          push.identity,
          NavigationOutcome.committed,
          9,
          0,
          [firstPresentation, product],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(push.identity, const []),
      );
      engine.flush();
      expect(navigator.committedLocation.toString(), '/store/42/product/100');
      expect(productCanImplyBack, isTrue);

      navigator.pop('done');
      await Future<void>.delayed(Duration.zero);
      engine.flush();
      final pop = consumer.commands.lastWhere(
        (command) => command.action == NativeNavigationAction.prepare,
      );
      root.dispatchEvent(event, NativeNavigationEvent.began(pop.identity));
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          pop.identity,
          NavigationOutcome.committed,
          10,
          0,
          [firstPresentation],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(pop.identity, [product.presentationId]),
      );
      engine.flush();
      expect(await pushed, 'done');
      expect(navigator.committedLocation.toString(), '/store/42?tag=b&tag=c');
      expect(creations, 1);

      Future<NativeNavigationCommand> nextPrepare() async {
        await Future<void>.delayed(Duration.zero);
        engine.flush();
        return consumer.commands.lastWhere(
          (command) => command.action == NativeNavigationAction.prepare,
        );
      }

      Future<void> settlePrepared(
        NativeNavigationCommand command,
        int revision,
        List<NativeNavigationPresentation> projection,
        List<int> released,
      ) async {
        for (final edit in command.edits) {
          final incoming = edit.incoming;
          if (incoming == null) continue;
          root.dispatchEvent(
            event,
            NativeNavigationEvent.metrics(
              command.identity,
              incoming.presentationId,
              1,
              _environment,
            ),
          );
        }
        engine.flush();
        await Future<void>.delayed(Duration.zero);
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.began(command.identity),
        );
        root.dispatchEvent(
          event,
          NativeNavigationEvent.settled(
            command.identity,
            NavigationOutcome.committed,
            revision,
            0,
            projection,
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(command.identity, released),
        );
        engine.flush();
      }

      final namedGo = navigator.goNamed(
        'store',
        pathParameters: {'storeId': '42'},
      );
      await settlePrepared(await nextPrepare(), 11, [firstPresentation], []);
      await namedGo;
      expect(navigator.committedLocation.toString(), '/store/42');
      expect(creations, 1);

      final namedPush = navigator.pushNamed<String>(
        'product',
        pathParameters: {'storeId': '42', 'productId': '100'},
      );
      final namedPushCommand = await nextPrepare();
      final namedProduct = namedPushCommand.edits.single.incoming!;
      await settlePrepared(namedPushCommand, 12, [
        firstPresentation,
        namedProduct,
      ], []);
      expect(navigator.committedLocation?.path, '/store/42/product/100');

      final namedReplacement = navigator.replaceNamed<String>(
        'product',
        pathParameters: {'storeId': '42', 'productId': '101'},
      );
      final namedReplaceCommand = await nextPrepare();
      final replacementProduct = namedReplaceCommand.edits.last.incoming!;
      await settlePrepared(
        namedReplaceCommand,
        13,
        [firstPresentation, replacementProduct],
        [namedProduct.presentationId],
      );
      expect(await namedPush, isNull);
      expect(navigator.committedLocation?.path, '/store/42/product/101');

      navigator.pop('named result');
      await settlePrepared(
        await nextPrepare(),
        14,
        [firstPresentation],
        [replacementProduct.presentationId],
      );
      expect(await namedReplacement, 'named result');
      expect(navigator.committedLocation.toString(), '/store/42');

      final interactiveResult = navigator.pushPath<String>(
        '/store/42/product/200',
      );
      final interactivePush = await nextPrepare();
      final interactiveProduct = interactivePush.edits.single.incoming!;
      await settlePrepared(interactivePush, 15, [
        firstPresentation,
        interactiveProduct,
      ], []);
      expect(navigator.committedLocation?.path, '/store/42/product/200');

      final cancelledBack = NavigationTransactionIdentity(
        interactivePush.identity.epoch,
        interactivePush.identity.navigatorId,
        1000,
        15,
      );
      root.dispatchEvent(
        event,
        NativeNavigationEvent.start(
          cancelledBack,
          interactiveProduct.lifetimeId,
          interactiveProduct.presentationId,
        ),
      );
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          cancelledBack,
          NavigationOutcome.cancelled,
          15,
          0,
          [firstPresentation, interactiveProduct],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(cancelledBack, const []),
      );
      engine.flush();
      expect(navigator.committedLocation?.path, '/store/42/product/200');

      final committedBack = NavigationTransactionIdentity(
        interactivePush.identity.epoch,
        interactivePush.identity.navigatorId,
        1002,
        15,
      );
      root.dispatchEvent(
        event,
        NativeNavigationEvent.start(
          committedBack,
          interactiveProduct.lifetimeId,
          interactiveProduct.presentationId,
        ),
      );
      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          committedBack,
          NavigationOutcome.committed,
          16,
          0,
          [firstPresentation],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(committedBack, [
          interactiveProduct.presentationId,
        ]),
      );
      engine.flush();
      expect(await interactiveResult, isNull);
      expect(navigator.committedLocation?.path, '/store/42');

      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          cancelledBack,
          NavigationOutcome.committed,
          16,
          0,
          [firstPresentation],
        ),
      );
      engine.flush();
      expect(navigator.committedLocation?.path, '/store/42');

      var overlayRevision = 16;
      var nativeTransactionId = 2000;
      for (final path in ['modal', 'sheet']) {
        final overlayResult = navigator.pushPath<String>('/store/42/$path');
        var resultCompletions = 0;
        unawaited(overlayResult.then((_) => resultCompletions++));

        final overlayPrepare = await nextPrepare();
        final overlay = overlayPrepare.edits.single.incoming!;
        root.dispatchEvent(
          event,
          NativeNavigationEvent.metrics(
            overlayPrepare.identity,
            overlay.presentationId,
            1,
            _environment,
          ),
        );
        engine.flush();
        await Future<void>.delayed(Duration.zero);
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.began(overlayPrepare.identity),
        );
        root.dispatchEvent(
          event,
          NativeNavigationEvent.settled(
            overlayPrepare.identity,
            NavigationOutcome.committed,
            ++overlayRevision,
            0,
            [firstPresentation, overlay],
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(overlayPrepare.identity, const []),
        );
        engine.flush();

        final cancelledDismissal = NavigationTransactionIdentity(
          overlayPrepare.identity.epoch,
          overlayPrepare.identity.navigatorId,
          nativeTransactionId,
          overlayRevision,
        );
        nativeTransactionId += 2;
        root.dispatchEvent(
          event,
          NativeNavigationEvent.start(
            cancelledDismissal,
            overlay.lifetimeId,
            overlay.presentationId,
          ),
        );
        root.dispatchEvent(
          event,
          NativeNavigationEvent.settled(
            cancelledDismissal,
            NavigationOutcome.cancelled,
            overlayRevision,
            0,
            [firstPresentation, overlay],
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(cancelledDismissal, const []),
        );
        engine.flush();
        expect(navigator.committedLocation?.path, '/store/42/$path');
        expect(resultCompletions, 0);

        final committedDismissal = NavigationTransactionIdentity(
          overlayPrepare.identity.epoch,
          overlayPrepare.identity.navigatorId,
          nativeTransactionId,
          overlayRevision,
        );
        nativeTransactionId += 2;
        root.dispatchEvent(
          event,
          NativeNavigationEvent.start(
            committedDismissal,
            overlay.lifetimeId,
            overlay.presentationId,
          ),
        );
        root.dispatchEvent(
          event,
          NativeNavigationEvent.settled(
            committedDismissal,
            NavigationOutcome.committed,
            ++overlayRevision,
            0,
            [firstPresentation],
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(committedDismissal, [
            overlay.presentationId,
          ]),
        );
        engine.flush();
        expect(await overlayResult, isNull);
        expect(resultCompletions, 1);
        expect(navigator.committedLocation?.path, '/store/42');
      }
    },
  );

  test(
    'the page a native dismissal reveals accepts actions before settlement',
    () async {
      // UIKit delivers input to the revealed page while its own dismissal
      // animation finishes. Natively must not drop those actions until
      // settlement (ADR-0023 amendment, 2026-11-17).
      final driver = _CapturingDriver();
      late NavigatorState navigator;
      final root = NativeControlRoot(
        navigationSessionEpoch: 17,
        child: Navigator(
          router: driver,
          onGenerateInitialRoutes: (owner, _) {
            navigator = owner;
            return [];
          },
        ),
      ).createElement();
      final consumer = _Consumer();
      final layout = LayoutOwner();
      final engine = NativelyEngine(layoutOwner: layout, consumer: consumer)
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
      root.mount(null, null);
      root.layoutNode.attach(layout);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });

      engine.flush();
      root.didMountNativeContentRoot();
      await Future<void>.delayed(Duration.zero);
      engine.flush();

      final navigatorId = consumer.commands.first.identity.navigatorId;
      final event = NativeEventDescriptor(
        nodeId: NativeNodeId(navigatorId),
        eventType: 'navigation',
      );
      var revision = 0;

      Future<NativeNavigationPresentation> settleNext(
        List<NativeNavigationPresentation> projection,
      ) async {
        await Future<void>.delayed(Duration.zero);
        engine.flush();

        final prepare = consumer.commands.lastWhere(
          (command) => command.action == NativeNavigationAction.prepare,
        );
        final incoming = prepare.edits.last.incoming!;
        root.dispatchEvent(
          event,
          NativeNavigationEvent.metrics(
            prepare.identity,
            incoming.presentationId,
            1,
            _environment,
          ),
        );
        engine.flush();
        await Future<void>.delayed(Duration.zero);
        engine.flush();

        root.dispatchEvent(
          event,
          NativeNavigationEvent.began(prepare.identity),
        );
        root.dispatchEvent(
          event,
          NativeNavigationEvent.settled(
            prepare.identity,
            NavigationOutcome.committed,
            ++revision,
            0,
            [...projection, incoming],
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(prepare.identity, const []),
        );
        engine.flush();

        return incoming;
      }

      bool accepts(String path) =>
          NavigationActivity.acceptsNativeAction(driver.contexts[path]!);

      final home = await settleNext([]);
      unawaited(navigator.pushNamed<void>('other'));
      final other = await settleNext([home]);
      expect(accepts('/'), isFalse);
      expect(accepts('/other'), isTrue);

      // A native dismissal that UIKit later cancels: both pages may act while
      // it runs, and the covered page stops accepting once it is cancelled.
      final cancelled = NavigationTransactionIdentity(
        17,
        navigatorId,
        2,
        revision,
      );
      root.dispatchEvent(
        event,
        NativeNavigationEvent.start(
          cancelled,
          other.lifetimeId,
          other.presentationId,
        ),
      );
      expect(accepts('/'), isTrue);
      expect(accepts('/other'), isTrue);

      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          cancelled,
          NavigationOutcome.cancelled,
          revision,
          0,
          [home, other],
        ),
      );
      engine.flush();
      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(cancelled, const []),
      );
      engine.flush();
      expect(accepts('/'), isFalse);
      expect(accepts('/other'), isTrue);

      final dismissal = NavigationTransactionIdentity(
        17,
        navigatorId,
        4,
        revision,
      );
      root.dispatchEvent(
        event,
        NativeNavigationEvent.start(
          dismissal,
          other.lifetimeId,
          other.presentationId,
        ),
      );
      expect(accepts('/'), isTrue);

      // A push from the revealed page applies to the settled stack; a repeated
      // press during the same transition is the same request.
      Object? pushFailure;
      final pushed = navigator.pushNamed<void>('other');
      unawaited(pushed.catchError((Object error) => pushFailure = error));
      expect(identical(navigator.pushNamed<void>('other'), pushed), isTrue);

      root.dispatchEvent(
        event,
        NativeNavigationEvent.settled(
          dismissal,
          NavigationOutcome.committed,
          ++revision,
          0,
          [home],
        ),
      );
      engine.flush();
      expect(accepts('/'), isTrue);
      expect(navigator.committedLocation?.path, '/');

      root.dispatchEvent(
        event,
        NativeNavigationEvent.released(dismissal, [other.presentationId]),
      );
      engine.flush();

      await settleNext([home]);
      expect(navigator.committedLocation?.path, '/other');
      expect(pushFailure, isNull);
      expect(accepts('/'), isFalse);
      expect(accepts('/other'), isTrue);
    },
  );
}
