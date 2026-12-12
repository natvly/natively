import 'dart:async';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:test/test.dart';

class _Boundary extends NativeControl {
  const _Boundary({required super.child});

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

class _CaptureConsumer implements MutationConsumer {
  final batches = <MutationBatch>[];

  @override
  void consume(MutationBatch batch) => batches.add(batch);
}

void main() {
  test('ordinary retired A to fresh Navigator A sequence', () async {
    final b = Navigator(
      key: const ValueKey('B'),
      onGenerateInitialRoutes: (_, _) => [
        NativePageRoute<void>(builder: (_) => const Text('B live')),
      ],
    );
    final measurement = FakeIntrinsicMeasurementService()
      ..setHandler((_) => const MeasurementResult(size: Size(100, 20)));
    final root = NativeControlRoot(
      navigationSessionEpoch: 7,
      measurementService: measurement,
      child: _Boundary(
        child: Stack(
          alignment: Alignment.topLeft,
          children: [
            const SizedBox(
              width: 200,
              height: 400,
              child: Center(child: Text('A retired')),
            ),
            Positioned(
              left: 200,
              top: 0,
              child: SizedBox(width: 200, height: 400, child: b),
            ),
          ],
        ),
      ),
    ).createElement();
    final layout = LayoutOwner();
    final consumer = _CaptureConsumer();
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
    final old = engine.committedSnapshot;
    expect(old.nodes[const NativeNodeId(2)]?.viewType.value, 'NativeParagraph');
    expect(old.nodes[const NativeNodeId(3)]?.viewType.value, 'UIView');
    root.didMountNativeContentRoot();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    final bPrepare = consumer.batches.last.mutations
        .whereType<NavigationMutation>()
        .single
        .command;
    expect(bPrepare.action, NativeNavigationAction.prepare);
    expect(bPrepare.identity.navigatorId, 3);
    expect(bPrepare.edits.single.incoming!.rootNodeId, 4);
    final bPresentation = bPrepare.edits.single.incoming!;
    final bEvent = NativeEventDescriptor(
      nodeId: NativeNodeId(bPrepare.identity.navigatorId),
      eventType: 'navigation',
    );
    root.dispatchEvent(
      bEvent,
      NativeNavigationEvent.metrics(
        bPrepare.identity,
        bPresentation.presentationId,
        1,
        const NativeEnvironmentSnapshot(
          logicalWidth: 200,
          logicalHeight: 400,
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
        ),
      ),
    );
    engine.flush();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    expect(
      consumer.batches.last.mutations.whereType<NavigationMutation>().map(
        (mutation) => mutation.command.action,
      ),
      contains(NativeNavigationAction.contentReady),
    );
    root.dispatchEvent(bEvent, NativeNavigationEvent.began(bPrepare.identity));
    root.dispatchEvent(
      bEvent,
      NativeNavigationEvent.settled(
        bPrepare.identity,
        NavigationOutcome.committed,
        1,
        0,
        [bPresentation],
      ),
    );
    engine.flush();
    root.dispatchEvent(
      bEvent,
      NativeNavigationEvent.released(bPrepare.identity, const []),
    );
    engine.flush();

    final a = Navigator(
      key: const ValueKey('A-1'),
      onGenerateInitialRoutes: (_, _) => [
        NativePageRoute<void>(builder: (_) => const Text('A fresh')),
      ],
    );
    root.update(
      NativeControlRoot(
        navigationSessionEpoch: 7,
        measurementService: measurement,
        child: _Boundary(
          child: Stack(
            alignment: Alignment.topLeft,
            children: [
              SizedBox(width: 200, height: 400, child: a),
              Positioned(
                left: 200,
                top: 0,
                child: SizedBox(width: 200, height: 400, child: b),
              ),
            ],
          ),
        ),
      ),
    );
    root.layoutNode.markNeedsLayout();
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    layout.flushLayout();

    engine.flush();
    expect(consumer.batches.last.mutations, [
      const RemoveChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(2),
      ),
      const DeleteNodeMutation(id: NativeNodeId(2)),
      const CreateNodeMutation(
        id: NativeNodeId(6),
        viewType: NativeViewType('UIView'),
      ),
      const SetFrameMutation(
        id: NativeNodeId(6),
        frame: Rect.fromLTWH(0, 0, 200, 400),
      ),
      const RegisterEventMutation(id: NativeNodeId(6), eventType: 'navigation'),
      const InsertChildMutation(
        parentId: NativeNodeId(1),
        childId: NativeNodeId(6),
        index: 0,
      ),
    ]);
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    final aPrepare = consumer.batches.last.mutations
        .whereType<NavigationMutation>()
        .single
        .command;
    expect(aPrepare.action, NativeNavigationAction.prepare);
    expect(aPrepare.identity.navigatorId, 6);
    expect(aPrepare.edits.single.incoming!.rootNodeId, 7);
    root.dispatchEvent(
      const NativeEventDescriptor(
        nodeId: NativeNodeId(6),
        eventType: 'navigation',
      ),
      NativeNavigationEvent.metrics(
        aPrepare.identity,
        1,
        1,
        const NativeEnvironmentSnapshot(
          logicalWidth: 200,
          logicalHeight: 400,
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
        ),
      ),
    );
    engine.flush();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    expect(
      consumer.batches.last.mutations.whereType<NavigationMutation>().map(
        (mutation) => mutation.command.action,
      ),
      containsAllInOrder([
        NativeNavigationAction.contentReady,
        NativeNavigationAction.begin,
      ]),
    );
    expect(
      consumer.batches.expand((batch) => batch.mutations),
      isNot(contains(isA<PublicationOpenMutation>())),
    );
    expect(
      consumer.batches.expand((batch) => batch.mutations),
      isNot(contains(isA<PublicationStageMutation>())),
    );
    expect(
      consumer.batches.expand((batch) => batch.mutations),
      isNot(contains(isA<PublicationPublishMutation>())),
    );
  });
}
