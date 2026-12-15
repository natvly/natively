import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:natively_widgets/src/navigation/transaction.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

class _Leaf extends NativeControl {
  const _Leaf();
  @override
  NativeViewType get viewType => const NativeViewType('UIView');
  @override
  Map<String, NativeValue> get properties => const {};
}

class _Consumer implements MutationConsumer {
  final commands = <NativeNavigationCommand>[];
  int batches = 0;
  @override
  void consume(MutationBatch batch) {
    batches++;
    commands.addAll(
      batch.mutations.whereType<NavigationMutation>().map((m) => m.command),
    );
  }
}

class _TrackedPageRoute<T extends Object?> extends NativePageRoute<T> {
  _TrackedPageRoute({required super.builder});

  int disposals = 0;

  @override
  void dispose() {
    disposals++;
    super.dispose();
  }
}

class _TrackedEditor extends StatefulWidget {
  const _TrackedEditor(this.onDispose, {this.onSubmitted, this.onChanged});

  final void Function() onDispose;
  final void Function(String)? onSubmitted;
  final void Function(String)? onChanged;

  @override
  State<_TrackedEditor> createState() => _TrackedEditorState();
}

class _TrackedEditorState extends State<_TrackedEditor> {
  final focus = FocusNode();
  final controller = TextEditingController(text: 'retained');

  @override
  void dispose() {
    widget.onDispose();
    focus.dispose();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 200,
    height: 50,
    child: TextField(
      focusNode: focus,
      controller: controller,
      onSubmitted: widget.onSubmitted,
      onChanged: widget.onChanged,
    ),
  );
}

Uint8List _editPayload(String value) {
  final text = utf8.encode(value);
  final bytes = Uint8List(20 + text.length);
  final data = ByteData.sublistView(bytes)
    ..setUint32(0, text.length, Endian.little);
  bytes.setRange(4, 4 + text.length, text);
  for (final (index, offset) in [text.length, text.length, -1, -1].indexed) {
    data.setInt32(4 + text.length + index * 4, offset, Endian.little);
  }
  return bytes;
}

Uint8List _submitPayload(String value) {
  final text = utf8.encode(value);
  final bytes = Uint8List(4 + text.length);
  ByteData.sublistView(bytes).setUint32(0, text.length, Endian.little);
  bytes.setRange(4, bytes.length, text);
  return bytes;
}

void main() {
  test('child Navigator retires before its parent native owner', () async {
    var childActions = 0;
    var editorDisposals = 0;
    final submitted = <String>[];
    final changes = <String>[];
    final pendingChildPolicy = Completer<String?>();
    final childRouter = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const _Leaf()),
        NativeRoute<void>(
          path: '/held',
          guard: (_) => pendingChildPolicy.future,
          builder: (_, _) => const _Leaf(),
        ),
        NativeRoute<String>(
          path: '/redirected',
          guard: (_) => '/login',
          builder: (_, _) => const _Leaf(),
        ),
        NativeRoute<void>(path: '/login', builder: (_, _) => const _Leaf()),
      ],
    );
    final childRoute = _TrackedPageRoute<String>(
      builder: (_) => Column(
        children: [
          SizedBox(
            width: 200,
            height: 50,
            child: FixedActionLeaf(
              label: 'Child action',
              onPressed: () => childActions++,
            ),
          ),
          _TrackedEditor(
            () => editorDisposals++,
            onSubmitted: submitted.add,
            onChanged: changes.add,
          ),
        ],
      ),
    );
    final parentRoute = _TrackedPageRoute<String>(
      builder: (_) => Navigator(
        router: childRouter,
        onGenerateInitialRoutes: (_, _) => [childRoute],
      ),
    );
    unawaited(parentRoute.popped.then<void>((_) {}, onError: (Object _) {}));
    unawaited(childRoute.popped.then<void>((_) {}, onError: (Object _) {}));
    final root = NativeControlRoot(
      navigationSessionEpoch: 7,
      child: Navigator(onGenerateInitialRoutes: (_, _) => [parentRoute]),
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
    final prepare = consumer.commands.singleWhere(
      (c) => c.action == NativeNavigationAction.prepare,
    );
    final parentId = prepare.identity.navigatorId;
    final presentation = prepare.edits.single.incoming!;
    final event = NativeEventDescriptor(
      nodeId: NativeNodeId(parentId),
      eventType: 'navigation',
    );
    root.dispatchEvent(
      event,
      NativeNavigationEvent.metrics(
        prepare.identity,
        presentation.presentationId,
        1,
        const NativeEnvironmentSnapshot(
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
        ),
      ),
    );
    engine.flush();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    root.dispatchEvent(event, NativeNavigationEvent.began(prepare.identity));
    root.dispatchEvent(
      event,
      NativeNavigationEvent.settled(
        prepare.identity,
        NavigationOutcome.committed,
        1,
        0,
        [presentation],
      ),
    );
    engine.flush();
    root.dispatchEvent(
      event,
      NativeNavigationEvent.released(prepare.identity, const []),
    );
    engine.flush();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    final childPrepare = consumer.commands.where(
      (c) =>
          c.action == NativeNavigationAction.prepare &&
          c.identity.navigatorId != parentId,
    );
    expect(childPrepare, hasLength(1));
    final childId = childPrepare.single.identity.navigatorId;
    final childPresentation = childPrepare.single.edits.single.incoming!;
    final childEvent = NativeEventDescriptor(
      nodeId: NativeNodeId(childId),
      eventType: 'navigation',
    );
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.metrics(
        childPrepare.single.identity,
        childPresentation.presentationId,
        1,
        const NativeEnvironmentSnapshot(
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
        ),
      ),
    );
    engine.flush();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.began(childPrepare.single.identity),
    );
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.settled(
        childPrepare.single.identity,
        NavigationOutcome.committed,
        1,
        0,
        [childPresentation],
      ),
    );
    engine.flush();
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.released(childPrepare.single.identity, const []),
    );
    engine.flush();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    List<NavigatorState> mountedNavigatorStates() {
      final states = <NavigatorState>[];
      void visit(Element element) {
        if (element is StatefulElement && element.state is NavigatorState) {
          states.add(element.state as NavigatorState);
        }
        element.visitChildren(visit);
      }

      visit(root);
      return states;
    }

    final retainedStates = mountedNavigatorStates();
    expect(retainedStates, hasLength(2));
    expect(engine.committedSnapshot[NativeNodeId(parentId)], isNotNull);
    expect(engine.committedSnapshot[NativeNodeId(childId)], isNotNull);
    final commandsBeforeReassembly = consumer.commands.length;
    void reassemble(Element element) {
      element.markNeedsBuild();
      element.visitChildren(reassemble);
    }

    // This is the same Element walk installed by bootstrap's hot-reload hook.
    reassemble(root);
    engine.flush();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    final statesAfterReassembly = mountedNavigatorStates();
    expect(statesAfterReassembly, hasLength(2));
    for (var index = 0; index < retainedStates.length; index++) {
      expect(
        identical(statesAfterReassembly[index], retainedStates[index]),
        isTrue,
      );
    }
    expect(engine.committedSnapshot[NativeNodeId(parentId)], isNotNull);
    expect(engine.committedSnapshot[NativeNodeId(childId)], isNotNull);
    expect(
      consumer.commands
          .skip(commandsBeforeReassembly)
          .where(
            (command) =>
                command.action == NativeNavigationAction.retireNavigator,
          ),
      isEmpty,
    );
    final childButton = engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType == const NativeViewType('UIButton'),
    );
    final childEditor = engine.committedSnapshot.nodes.values.singleWhere(
      (node) => node.viewType == const NativeViewType('UITextField'),
    );
    _TrackedEditorState? editorState;
    void findEditor(Element element) {
      if (element is StatefulElement && element.state is _TrackedEditorState) {
        editorState = element.state as _TrackedEditorState;
      }
      element.visitChildren(findEditor);
    }

    findEditor(root);
    expect(editorState, isNotNull);
    editorState!.focus.requestFocus();
    expect(editorState!.focus.hasFocus, isTrue);
    final childAction = NativeEventDescriptor(
      nodeId: childButton.id,
      eventType: 'onPressed',
    );
    root.dispatchEvent(childAction);
    expect(childActions, 1);
    final editEvent = NativeEventDescriptor(
      nodeId: childEditor.id,
      eventType: 'edit',
    );
    final submitEvent = NativeEventDescriptor(
      nodeId: childEditor.id,
      eventType: 'submit',
    );
    final focusEvent = NativeEventDescriptor(
      nodeId: childEditor.id,
      eventType: 'focusChange',
    );
    root.dispatchEvent(editEvent, _editPayload('before'));
    expect(editorState!.controller.text, 'before');
    expect(changes, ['before']);
    final redirectedResult = retainedStates.last.pushPath<String>(
      '/redirected',
    );
    var redirectedResultCompleted = false;
    unawaited(redirectedResult.then((_) => redirectedResultCompleted = true));
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    final redirectedPrepare = consumer.commands
        .where(
          (command) =>
              command.action == NativeNavigationAction.prepare &&
              command.identity.navigatorId == childId,
        )
        .last;
    final loginPresentation = redirectedPrepare.edits.single.incoming!;
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.metrics(
        redirectedPrepare.identity,
        loginPresentation.presentationId,
        1,
        const NativeEnvironmentSnapshot(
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
        ),
      ),
    );
    engine.flush();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.began(redirectedPrepare.identity),
    );
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.settled(
        redirectedPrepare.identity,
        NavigationOutcome.committed,
        2,
        0,
        [childPresentation, loginPresentation],
      ),
    );
    engine.flush();
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.released(redirectedPrepare.identity, const []),
    );
    engine.flush();
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    expect(redirectedResultCompleted, isFalse);
    final pendingOperation = retainedStates.last.goPath('/held');
    final staleOperation = expectLater(
      pendingOperation,
      throwsA(isA<NavigationFailure>()),
    );
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    expect(
      consumer.commands.where(
        (command) =>
            command.action == NativeNavigationAction.prepare &&
            command.identity.navigatorId == childId,
      ),
      hasLength(2),
    );
    root.update(
      const NativeControlRoot(
        navigationSessionEpoch: 7,
        child: SizedBox(width: 400, height: 800),
      ),
    );
    pendingChildPolicy.completeError(StateError('retired child policy'));
    await staleOperation;
    engine.flush();
    // The native projection remains leased, but its old application action
    // has no logical route authority after parent reconciliation.
    expect(engine.committedSnapshot[childButton.id], isNotNull);
    root.dispatchEvent(childAction);
    expect(childActions, 1);
    root.dispatchEvent(focusEvent, Uint8List.fromList([0]));
    expect(editorState!.focus.hasFocus, isFalse);
    root.dispatchEvent(focusEvent, Uint8List.fromList([1]));
    root.dispatchEvent(editEvent, _editPayload('stale'));
    root.dispatchEvent(submitEvent, _submitPayload('stale'));
    expect(editorState!.focus.hasFocus, isFalse);
    expect(editorState!.controller.text, 'before');
    expect(changes, ['before']);
    expect(submitted, isEmpty);
    expect(childRoute.disposals, 0);
    expect(parentRoute.disposals, 0);
    expect(editorDisposals, 0);
    final retirement = consumer.commands.where(
      (c) => c.action == NativeNavigationAction.retireNavigator,
    );
    expect(retirement.map((c) => c.identity.navigatorId), [childId]);
    final childRetirement = retirement.single.identity;
    engine.flush();
    final leasedBatchCount = consumer.batches;
    for (var frame = 0; frame < 20; frame++) {
      engine.flush();
    }
    expect(consumer.batches, leasedBatchCount);
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.navigatorReleased(childRetirement, [
        childPresentation.presentationId,
        loginPresentation.presentationId,
      ]),
    );
    await Future<void>.delayed(Duration.zero);
    engine.flush();
    expect(childRoute.disposals, 1);
    expect(parentRoute.disposals, 0);
    expect(editorDisposals, 1);
    final ordered = consumer.commands
        .where((c) => c.action == NativeNavigationAction.retireNavigator)
        .toList();
    expect(ordered.map((c) => c.identity.navigatorId), [childId, parentId]);
    root.dispatchEvent(
      event,
      NativeNavigationEvent.navigatorReleased(ordered.last.identity, [
        presentation.presentationId,
      ]),
    );
    engine.flush();
    root.dispatchEvent(
      childEvent,
      NativeNavigationEvent.navigatorReleased(childRetirement, [
        childPresentation.presentationId,
        loginPresentation.presentationId,
      ]),
    );
    root.dispatchEvent(
      event,
      NativeNavigationEvent.navigatorReleased(ordered.last.identity, [
        presentation.presentationId,
      ]),
    );
    root.dispatchEvent(childAction);
    expect(childActions, 1);
    expect(await childRoute.popped, isNull);
    expect(await redirectedResult, isNull);
    expect(redirectedResultCompleted, isTrue);
    expect(await parentRoute.popped, isNull);
    expect(engine.committedSnapshot[NativeNodeId(childId)], isNull);
    expect(engine.committedSnapshot[NativeNodeId(parentId)], isNull);
    expect(childRoute.disposals, 1);
    expect(parentRoute.disposals, 1);
    expect(editorDisposals, 1);
    final settledBatchCount = consumer.batches;
    for (var frame = 0; frame < 20; frame++) {
      engine.flush();
    }
    expect(consumer.batches, settledBatchCount);
  });

  test('never-committed Navigator retires without a native command', () async {
    final initial = NativePageRoute<void>(builder: (_) => const _Leaf());
    final failure = expectLater(
      initial.popped,
      throwsA(isA<NavigationFailure>()),
    );
    final root = NativeControlRoot(
      navigationSessionEpoch: 7,
      child: Navigator(onGenerateInitialRoutes: (_, _) => [initial]),
    ).createElement();
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    root.update(
      const NativeControlRoot(
        navigationSessionEpoch: 7,
        child: SizedBox(width: 400, height: 800),
      ),
    );
    await failure;
    expect(
      root.stagePendingMutations().whereType<NavigationMutation>(),
      isEmpty,
    );
  });

  test('retired Navigator acknowledgement precedes other queued work', () {
    final initial = NativePageRoute<void>(builder: (_) => const _Leaf());
    unawaited(initial.popped.then<void>((_) {}, onError: (Object _) {}));
    final root = NativeControlRoot(
      navigationSessionEpoch: 7,
      child: Navigator(onGenerateInitialRoutes: (_, _) => [initial]),
    ).createElement();
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    root.layoutNode.attach(LayoutOwner());
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final before = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.acknowledgePendingMutations(snapshot: before);
    final navigatorId = before.rootNode!.children.single.value;

    root.update(
      const NativeControlRoot(
        navigationSessionEpoch: 7,
        child: SizedBox(width: 400, height: 800),
      ),
    );
    final identity = NavigationTransactionIdentity(7, navigatorId, 91, 1);
    final ordinary = NavigationMutation(
      NativeNavigationCommand.query(identity),
    );
    final acknowledgement = NavigationMutation(
      NativeNavigationCommand.acknowledge(
        identity,
        NavigationOutcome.committed,
        2,
      ),
    );
    root.queueMutation(ordinary);
    root.queueMutation(acknowledgement);

    expect(root.stageRetiredNavigationAcknowledgements(), [acknowledgement]);
    root.acknowledgePendingMutations();
    expect(root.stagePendingMutations(), contains(ordinary));
  });

  test(
    'retiring one sibling keeps the other native owner and identity',
    () async {
      final aRoute = NativePageRoute<void>(builder: (_) => const _Leaf());
      final bRoute = NativePageRoute<void>(builder: (_) => const _Leaf());
      unawaited(aRoute.popped.then<void>((_) {}, onError: (Object _) {}));
      unawaited(bRoute.popped.then<void>((_) {}, onError: (Object _) {}));
      NavigatorState? aState;
      NavigatorState? bState;
      final a = Navigator(
        key: const ValueKey('a'),
        onGenerateInitialRoutes: (state, _) {
          aState = state;
          return [aRoute];
        },
      );
      final b = Navigator(
        key: const ValueKey('b'),
        onGenerateInitialRoutes: (state, _) {
          bState = state;
          return [bRoute];
        },
      );
      final root = NativeControlRoot(
        navigationSessionEpoch: 7,
        child: Stack(alignment: Alignment.topLeft, children: [a, b]),
      ).createElement();
      root.mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.acknowledgePendingMutations(snapshot: before);
      expect(before.rootNode!.children, hasLength(2));
      final aOwner = before.rootNode!.children.first;
      final bOwner = before.rootNode!.children.last;
      final originalB = bState;

      root.update(
        NativeControlRoot(
          navigationSessionEpoch: 7,
          child: Stack(alignment: Alignment.topLeft, children: [b]),
        ),
      );
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final leased = root.materialise(root);
      expect(aState!.canPop(), isFalse);
      expect(
        () =>
            aState!.push(NativePageRoute<void>(builder: (_) => const _Leaf())),
        throwsStateError,
      );
      expect(bState, same(originalB));
      expect(leased[aOwner], isNotNull);
      expect(leased[bOwner], isNotNull);
      expect(leased.rootNode!.children, [aOwner, bOwner]);
      expect(leased.rootNode!.id, before.rootNode!.id);
      expect(leased[bOwner], before[bOwner]);
      expect(
        const NativeDiffer().diff(previous: before, next: leased).mutations,
        isEmpty,
      );

      await Future<void>.delayed(Duration.zero);
      final retirement = root
          .stagePendingMutations()
          .whereType<NavigationMutation>()
          .singleWhere(
            (mutation) =>
                mutation.command.action ==
                NativeNavigationAction.retireNavigator,
          )
          .command
          .identity;
      expect(retirement.navigatorId, aOwner.value);
      NavigatorState? replacementState;
      final replacement = Navigator(
        key: const ValueKey('a'),
        onGenerateInitialRoutes: (state, _) {
          replacementState = state;
          return [NativePageRoute<void>(builder: (_) => const _Leaf())];
        },
      );
      root.update(
        NativeControlRoot(
          navigationSessionEpoch: 7,
          child: Stack(
            alignment: Alignment.topLeft,
            children: [replacement, b],
          ),
        ),
      );
      root.layoutNode.markNeedsLayout();
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final overlapping = root.materialise(root);
      final replacementOwner = overlapping.rootNode!.children.singleWhere(
        (id) => id != aOwner && id != bOwner,
      );
      expect(replacementState, isNotNull);
      expect(replacementOwner, isNot(aOwner));
      expect(overlapping[aOwner], isNotNull);
      expect(overlapping[replacementOwner], isNotNull);
      expect(bState, same(originalB));

      final oldSink = NativeEventDescriptor(
        nodeId: aOwner,
        eventType: 'navigation',
      );
      root.dispatchEvent(
        oldSink,
        NativeNavigationEvent.navigatorReleased(
          NavigationTransactionIdentity(
            retirement.epoch,
            replacementOwner.value,
            retirement.transactionId,
            retirement.baseRevision,
          ),
          const [],
        ),
      );
      root.dispatchEvent(
        oldSink,
        NativeNavigationEvent.navigatorReleased(
          NavigationTransactionIdentity(
            retirement.epoch + 1,
            retirement.navigatorId,
            retirement.transactionId,
            retirement.baseRevision,
          ),
          const [],
        ),
      );
      expect(root.materialise(root)[aOwner], isNotNull);
      expect(root.materialise(root)[replacementOwner], isNotNull);

      root.dispatchEvent(
        oldSink,
        NativeNavigationEvent.navigatorReleased(retirement, const []),
      );
      final after = root.materialise(root);
      expect(after[aOwner], isNull);
      expect(after[bOwner], isNotNull);
      expect(after[replacementOwner], isNotNull);
      expect(after.rootNode!.children, [replacementOwner, bOwner]);
      expect(bState, same(originalB));
      expect(replacementState!.canPop(), isFalse);
      root.dispatchEvent(
        oldSink,
        NativeNavigationEvent.navigatorReleased(retirement, const []),
      );
      expect(root.materialise(root)[replacementOwner], isNotNull);
    },
  );
  test(
    'Navigator removal leases its native branch until terminal release',
    () async {
      final initial = NativePageRoute<void>(builder: (_) => const _Leaf());
      unawaited(initial.popped.then<void>((_) {}, onError: (Object _) {}));
      final root = NativeControlRoot(
        navigationSessionEpoch: 7,
        child: Navigator(onGenerateInitialRoutes: (_, _) => [initial]),
      ).createElement();
      root.mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.acknowledgePendingMutations(snapshot: before);
      expect(before.rootNode!.children, hasLength(1));
      final container = before.rootNode!.children.single;

      root.update(
        const NativeControlRoot(
          navigationSessionEpoch: 7,
          child: SizedBox(width: 400, height: 800),
        ),
      );
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final leased = root.materialise(root);
      expect(leased[container], isNotNull);
      expect(leased.rootNode!.children, contains(container));

      await Future<void>.delayed(Duration.zero);
      final requests = root
          .stagePendingMutations()
          .whereType<NavigationMutation>()
          .where(
            (mutation) =>
                mutation.command.action ==
                NativeNavigationAction.retireNavigator,
          )
          .toList();
      expect(requests, hasLength(1));
      final request = requests.single.command.identity;
      root.dispatchEvent(
        NativeEventDescriptor(nodeId: container, eventType: 'navigation'),
        NativeNavigationEvent.navigatorReleased(request, const []),
      );
      final released = root.materialise(root);
      expect(released[container], isNull);
      expect(released.rootNode!.children, isEmpty);

      // A replayed terminal event has no live sink and cannot resurrect content.
      root.dispatchEvent(
        NativeEventDescriptor(nodeId: container, eventType: 'navigation'),
        NativeNavigationEvent.navigatorReleased(request, const []),
      );
      expect(root.materialise(root)[container], isNull);
    },
  );
  test('incremental materialization freezes dirty leased native nodes', () {
    final initial = NativePageRoute<void>(builder: (_) => const _Leaf());
    unawaited(initial.popped.then<void>((_) {}, onError: (Object _) {}));
    final root = NativeControlRoot(
      navigationSessionEpoch: 7,
      child: Navigator(onGenerateInitialRoutes: (_, _) => [initial]),
    ).createElement();
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    root.layoutNode.attach(LayoutOwner());
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final before = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.acknowledgePendingMutations(snapshot: before);
    final container = before.rootNode!.children.single;

    root.update(
      const NativeControlRoot(
        navigationSessionEpoch: 7,
        child: SizedBox(width: 400, height: 800),
      ),
    );
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final leased = root.materialiseIncremental(before);
    expect(leased[container], isNotNull);

    // Native leaf measurement can invalidate every registered frame while a
    // removed Navigator still owns a retained native projection.
    root.markNativeGeometryChanged();
    root.markPropertyChanged(container);
    root.markEventsChanged(container);
    final unchanged = root.materialiseIncremental(leased);
    expect(unchanged.nodes, leased.nodes);
    expect(root.changeSet.frameChangedNodeIds, isEmpty);
    expect(root.changeSet.propertyChangedNodeIds, isEmpty);
    expect(root.changeSet.eventChangedNodeIds, isEmpty);
  });

  test(
    'ordinary detached native content is not retained by geometry invalidation',
    () {
      final root = const NativeControlRoot(child: _Leaf()).createElement();
      root.mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });
      root.layoutNode.attach(LayoutOwner());
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.acknowledgePendingMutations(snapshot: before);
      final detached = before.rootNode!.children.single;

      root.update(
        const NativeControlRoot(child: SizedBox(width: 400, height: 800)),
      );
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final removed = root.materialiseIncremental(before);
      expect(removed[detached], isNull);

      root.markNativeGeometryChanged();
      final afterInvalidation = root.materialiseIncremental(removed);
      expect(afterInvalidation[detached], isNull);
      expect(afterInvalidation.nodes, removed.nodes);
    },
  );
}
