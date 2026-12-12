import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:natively_widgets/src/navigation/presentation_root.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';
import 'package:natively_widgets/src/navigation/transaction_commit.dart';
import 'package:test/test.dart';

class _Container extends NativeControl {
  const _Container();
  @override
  NativeViewType get viewType => const NativeViewType('UIView');
  @override
  Map<String, NativeValue> get properties => const {};
}

class _Consumer implements MutationConsumer {
  bool fail = false;
  final batches = <MutationBatch>[];
  @override
  void consume(MutationBatch batch) {
    if (fail) throw StateError('rejected batch');
    batches.add(batch);
  }
}

class _Harness {
  final consumer = _Consumer();
  final layout = LayoutOwner();
  late final NativelyEngine engine;
  late final NativeControlRootElement root;
  late final NativeNodeId container;
  late final NativeNodeId presentation;
  NativeNodeId? nestedContainer;
  _Harness({bool nested = false}) {
    root = NativeControlRoot(
      navigationSessionEpoch: 7,
      child: Stack(
        alignment: Alignment.topLeft,
        children: [
          const SizedBox(width: 400, height: 800, child: _Container()),
          NavigationPresentationRoot(
            key: const ValueKey('route'),
            environment: nested
                ? const MediaQueryData(size: Size(400, 800))
                : null,
            textDirection: TextDirection.ltr,
            content: nested ? const _Container() : null,
          ),
        ],
      ),
    ).createElement();
    root.mount(null, null);
    root.layoutNode.attach(layout);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final tree = root.materialise(root);
    container = tree.rootNode!.children.single;
    presentation = tree.presentationRootIds.single;
    if (nested) nestedContainer = tree[presentation]!.children.single;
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
  void close() {
    root.deactivate();
    root.unmount();
  }
}

void main() {
  test('an attached pane waits for its matching committed geometry', () {
    final h = _Harness();
    addTearDown(h.close);
    h.engine.flush();
    h.root.didMountNativeContentRoot();

    final snapshot = h.engine.committedSnapshot;
    final pane = snapshot[h.presentation]!;
    const viewport = Size(390, 714);
    var ready = 0;
    h.root.whenNativeNodeMounted(
      h.presentation,
      () => ready++,
      committedGeometry: (node) => node.dartFrame?.size == viewport,
    );

    h.root.didAttachNativePresentationRoot(h.presentation);
    expect(ready, 0);
    final measured = snapshot.update(
      upsertNodes: [pane.copyWith(frame: const Rect.fromLTWH(0, 0, 390, 714))],
    );
    h.root.acknowledgePendingMutations(snapshot: measured);
    h.root.acknowledgePendingMutations(snapshot: measured);
    expect(ready, 1);
  });

  test('nested container waits for its parent route content attachment', () {
    final h = _Harness(nested: true);
    addTearDown(h.close);
    var ready = 0;
    h.root.whenNativeNodeMounted(h.nestedContainer!, () => ready++);

    h.engine.flush();
    h.root.didMountNativeContentRoot();
    expect(ready, 0);

    // This is the successful native contentReady boundary. A committed
    // registry node alone does not attach the route root to its presenter.
    h.root.didAttachNativePresentationRoot(h.presentation);
    expect(ready, 1);
    h.root.didAttachNativePresentationRoot(h.presentation);
    expect(ready, 1);
  });

  test('commit and application mount are both required, exactly once', () {
    final h = _Harness();
    addTearDown(h.close);
    var ready = 0, detached = 0;
    h.root.whenNativeNodeMounted(h.container, () => ready++);
    h.root.whenNativeNodeMounted(h.presentation, () => detached++);
    expect(h.root.didMountNativeContentRoot, throwsStateError);
    h.engine.flush();
    expect(ready, 0);
    h.root.didMountNativeContentRoot();
    expect(ready, 1);
    expect(detached, 0);
    h.root.didMountNativeContentRoot();
    h.engine.flush();
    expect(ready, 1);
    h.root.whenNativeNodeMounted(h.container, () => ready++);
    expect(ready, 2);
  });

  test('a later container waits for its own successful native commit', () {
    final h = _Harness();
    addTearDown(h.close);
    h.engine.flush();
    h.root.didMountNativeContentRoot();
    h.root.update(
      const NativeControlRoot(
        navigationSessionEpoch: 7,
        child: SizedBox(width: 400, height: 800, child: _Container()),
      ),
    );
    h.root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final incoming = h.root.materialise(h.root).rootNode!.children.single;
    expect(incoming, isNot(h.container));
    var ready = 0;
    h.root.whenNativeNodeMounted(incoming, () => ready++);
    expect(ready, 0);
    h.consumer.fail = true;
    expect(h.engine.flush, throwsStateError);
    expect(ready, 0);
    h.consumer.fail = false;
    h.engine.flush();
    expect(ready, 1);
  });

  test('failed commit does not authorize mounting; successful retry does', () {
    final h = _Harness();
    addTearDown(h.close);
    var ready = 0;
    h.root.whenNativeNodeMounted(h.container, () => ready++);
    h.consumer.fail = true;
    expect(h.engine.flush, throwsStateError);
    expect(h.root.didMountNativeContentRoot, throwsStateError);
    expect(ready, 0);
    h.consumer.fail = false;
    h.engine.flush();
    h.root.didMountNativeContentRoot();
    expect(ready, 1);
  });

  test('cancellation, control removal and root disposal discard waiters', () {
    final h = _Harness();
    var ready = 0;
    final cancel = h.root.whenNativeNodeMounted(h.container, () => ready++);
    cancel();
    cancel();
    h.root.whenNativeNodeMounted(h.container, () => ready++);
    h.engine.flush();
    h.root.unregisterControl(h.container);
    h.root.didMountNativeContentRoot();
    expect(ready, 0);
    h.root.whenNativeNodeMounted(h.presentation, () => ready++);
    h.close();
    expect(h.root.didMountNativeContentRoot, throwsStateError);
    expect(ready, 0);
  });

  test('a mount callback can cancel a later callback before notification', () {
    final h = _Harness();
    addTearDown(h.close);
    var ready = 0;
    late void Function() cancel;
    h.root.whenNativeNodeMounted(h.container, () => cancel());
    cancel = h.root.whenNativeNodeMounted(h.container, () => ready++);
    h.engine.flush();
    h.root.didMountNativeContentRoot();
    expect(ready, 0);
  });

  test(
    'transaction preparation waits until the native container is mounted',
    () async {
      final h = _Harness();
      addTearDown(h.close);
      late NavigationTransactions nav;
      nav = NavigationTransactions(
        epoch: 7,
        navigatorId: h.container.value,
        prepare: (tx) => NavigationTransactionCommit(
          h.root,
          nav,
          tx,
        ).prepareAfterMount((_) => h.presentation.value),
        acknowledge: (_) {},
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
      h.engine.flush();
      expect(
        h.consumer.batches
            .expand((b) => b.mutations)
            .whereType<NavigationMutation>(),
        isEmpty,
      );
      expect(nav.active!.needsPreparation, isTrue);
      h.root.didMountNativeContentRoot();
      h.engine.flush();
      final commands = h.consumer.batches.last.mutations
          .whereType<NavigationMutation>();
      expect(commands.length, 1);
      expect(
        commands.single.command,
        nav.active!.preparationCommand((_) => h.presentation.value),
      );
      expect(nav.active!.isPreparing, isTrue);
      expect(nav.committed, isEmpty);
    },
  );
}
