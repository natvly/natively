import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/presentation_root.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';
import 'package:natively_widgets/src/navigation/transaction_commit.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

class _Consumer implements MutationConsumer {
  void Function(MutationBatch)? onConsume;
  @override
  void consume(MutationBatch batch) => onConsume?.call(batch);
}

void main() {
  test(
    'one engine flush lays out content and submits ready then begin',
    () async {
      NativeControlRoot configuration(MediaQueryData? metrics) =>
          NativeControlRoot(
            child: Stack(
              alignment: Alignment.topLeft,
              children: [
                NavigationPresentationRoot(
                  key: const ValueKey('home'),
                  environment: metrics,
                  textDirection: TextDirection.ltr,
                  content: metrics == null
                      ? null
                      : FixedActionLeaf(label: 'Home', onPressed: () {}),
                ),
              ],
            ),
          );
      final root = configuration(null).createElement();
      final layout = LayoutOwner();
      final consumer = _Consumer();
      final engine = NativelyEngine(layoutOwner: layout, consumer: consumer);
      engine.rootElement = root;
      root.mount(null, null);
      root.layoutNode.attach(layout);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      engine.materializer = DelegateNativeTreeMaterializer(
        root.materialise,
        hasPendingNativeChanges: () => root.hasPendingNativeChanges,
        materialiseIncrementalCallback: (_, previous) =>
            NativeMaterializationResult(
              snapshot: root.materialiseIncremental(previous),
              changeSet: root.changeSet,
              additionalMutations: root.stagePendingMutations(),
              onCommitSuccess: root.acknowledgePendingMutations,
              onCommitFailure: root.rollbackPendingMutations,
            ),
      );
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });
      engine.flush();
      final routeRoot = engine.committedSnapshot.presentationRootIds.single;
      late NavigationTransactions nav;
      late NavigationTransactionCommit binding;
      nav = NavigationTransactions(
        epoch: 7,
        navigatorId: 11,
        prepare: (tx) {
          binding = NavigationTransactionCommit(root, nav, tx);
          binding.prepare((_) => routeRoot.value);
        },
        acknowledge: (_) => binding.acknowledge(),
        dispose: (_) {},
        diagnostic: (_) {},
      );
      nav.push(
        const NavigationRouteSpec<void>(
          key: ValueKey('home'),
          compatibility: String,
          presentation: NavigationPresentation.page,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      engine.flush();
      final tx = nav.active!;
      const metrics = MediaQueryData(size: Size(280, 320));
      nav.measured(tx.identity, 1, 1, metrics);
      root.update(configuration(metrics));
      binding.contentReady(1, 1);
      const descriptor = NativeEventDescriptor(
        nodeId: NativeNodeId(11),
        eventType: 'navigation',
      );
      var beganObserved = false;
      engine.registerEventCallback(descriptor, (_) {
        expect(tx.isContentReady, isTrue);
        nav.began(tx.identity);
        beganObserved = true;
      });
      var commits = 0;
      consumer.onConsume = (batch) {
        commits++;
        expect(tx.isContentReady, isFalse);
        final mutations = batch.mutations;
        final frame = mutations.indexWhere(
          (m) => m is SetFrameMutation && m.id == routeRoot,
        );
        final ready = mutations.indexWhere((m) => m is NavigationMutation);
        expect(frame, greaterThanOrEqualTo(0));
        expect(frame, lessThan(ready));
        expect(
          mutations
              .skip(ready)
              .cast<NavigationMutation>()
              .map((m) => m.command),
          [
            NativeNavigationCommand.contentReady(tx.identity, 1, 1),
            NativeNavigationCommand.begin(tx.identity),
          ],
        );
        engine.dispatchEvent(descriptor);
        expect(beganObserved, isFalse);
      };
      engine.flush();
      expect(commits, 1);
      expect(beganObserved, isTrue);
      expect(nav.isFaulted, isFalse);
      expect(nav.committed, isEmpty);
      expect(
        engine.committedSnapshot[routeRoot]!.frame,
        const Rect.fromLTWH(0, 0, 280, 320),
      );
      expect(root.hasPendingNativeChanges, isFalse);

      // Settlement ends the transaction, not the container's environment stream.
      consumer.onConsume = (_) {};
      nav.settle(
        tx.identity,
        NavigationOutcome.committed,
        actualRevision: 1,
        actualPresentations: [1],
      );
      engine.flush();
      nav.released(tx.identity, []);
      final previous = engine.committedSnapshot;
      const resized = MediaQueryData(
        size: Size(320, 280),
        viewInsets: EdgeInsets.only(bottom: 100),
      );
      expect(nav.measured(tx.identity, 1, 2, resized), isTrue);
      root.update(configuration(nav.measuredEnvironment(1)));
      binding.contentReady(1, 2);
      consumer.onConsume = (batch) {
        expect(batch.mutations.whereType<NavigationMutation>(), isEmpty);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      };
      engine.flush();
      expect(engine.committedSnapshot.nodes.keys, previous.nodes.keys);
      expect(
        engine.committedSnapshot[routeRoot]!.children,
        previous[routeRoot]!.children,
      );
      expect(
        engine.committedSnapshot[routeRoot]!.frame,
        const Rect.fromLTWH(0, 0, 320, 280),
      );
      expect(nav.revision, 1);
      expect(nav.active, isNull);
      expect(root.hasPendingNativeChanges, isFalse);
    },
  );
}
