import 'dart:async';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart'
    show ChangeNotifier;
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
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

class _Refresh extends ChangeNotifier {
  void signal() => notifyListeners();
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

void main() {
  test(
    'redirected original go retries automatically after auth notification',
    () async {
      var signedIn = false;
      final refresh = _Refresh();
      addTearDown(refresh.dispose);
      Completer<String?>? pendingPolicy;
      final router = Router(
        defaultLocation: '/',
        refreshListenable: refresh,
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
          NativeRoute<void>(
            path: '/account',
            guard: (_) => pendingPolicy?.future ?? (signedIn ? null : '/login'),
            builder: (_, _) => const _Leaf(),
          ),
          NativeRoute<void>(
            path: '/login',
            guard: (_) => signedIn ? '/' : null,
            builder: (_, _) => const _Leaf(),
          ),
        ],
      );
      late NavigatorState navigator;
      final root = NativeControlRoot(
        navigationSessionEpoch: 17,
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

      final event = NativeEventDescriptor(
        nodeId: NativeNodeId(consumer.commands.first.identity.navigatorId),
        eventType: 'navigation',
      );
      var revision = 0;
      var previous = <NativeNavigationPresentation>[];
      Future<void> settleNext() async {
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
            [incoming],
          ),
        );
        engine.flush();
        root.dispatchEvent(
          event,
          NativeNavigationEvent.released(
            prepare.identity,
            previous.map((entry) => entry.presentationId).toList(),
          ),
        );
        previous = [incoming];
        engine.flush();
      }

      await settleNext();
      expect(navigator.committedLocation?.path, '/');

      final go = navigator.goPath('/account');
      await settleNext();
      await go;
      expect(navigator.committedLocation?.path, '/login');

      final preparesBeforeRetry = consumer.commands
          .where((command) => command.action == NativeNavigationAction.prepare)
          .length;
      await navigator.reevaluateRoutes();
      expect(navigator.committedLocation?.path, '/login');
      expect(
        consumer.commands
            .where(
              (command) => command.action == NativeNavigationAction.prepare,
            )
            .length,
        preparesBeforeRetry,
      );

      final beforeRefresh = consumer.commands.length;
      refresh.signal();
      refresh.signal();
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);
      expect(consumer.commands.length, beforeRefresh);

      signedIn = true;
      refresh.signal();
      await settleNext();
      expect(navigator.committedLocation?.path, '/account');

      final preparesBeforeNoop = consumer.commands
          .where((command) => command.action == NativeNavigationAction.prepare)
          .length;
      await navigator.reevaluateRoutes();
      expect(navigator.committedLocation?.path, '/account');
      expect(
        consumer.commands
            .where(
              (command) => command.action == NativeNavigationAction.prepare,
            )
            .length,
        preparesBeforeNoop,
      );

      signedIn = false;
      final reevaluation = navigator.reevaluateRoutes();
      await settleNext();
      await reevaluation;
      expect(navigator.committedLocation?.path, '/login');

      pendingPolicy = Completer<String?>();
      final stale = navigator.goPath('/account');
      await Future<void>.delayed(Duration.zero);
      expect(navigator.committedLocation?.path, '/login');
      final later = navigator.goPath('/');
      await settleNext();
      await later;
      pendingPolicy.complete(null);
      await expectLater(stale, throwsA(isA<NavigationFailure>()));
      expect(navigator.committedLocation?.path, '/');

      pendingPolicy = null;
      final redirectedAgain = navigator.goPath('/account');
      await settleNext();
      await redirectedAgain;
      expect(navigator.committedLocation?.path, '/login');

      signedIn = true;
      refresh.signal();
      await settleNext();
      expect(navigator.committedLocation?.path, '/account');
    },
  );
}
