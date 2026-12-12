import 'package:natively_engine/natively_engine.dart';
import 'package:natively_foundation/natively_foundation.dart'
    show FrameworkErrorDetails, setFrameworkErrorObserver;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

import 'support/fake_native_host.dart';

class _MockConsumer implements MutationConsumer {
  final List<MutationBatch> committedBatches = [];
  bool shouldThrow = false;
  void Function()? onConsume;

  @override
  void consume(MutationBatch batch) {
    onConsume?.call();
    if (shouldThrow) {
      throw StateError('Simulated transport/commit failure');
    }
    committedBatches.add(batch);
  }
}

class _EventDuringCommitConsumer implements MutationConsumer {
  _EventDuringCommitConsumer({
    required this.engine,
    required this.descriptor,
    this.shouldThrowAfterEvent = false,
  });

  final NativelyEngine engine;
  final NativeEventDescriptor descriptor;
  final bool shouldThrowAfterEvent;

  @override
  void consume(MutationBatch batch) {
    engine.dispatchEvent(descriptor, 42.0);
    if (shouldThrowAfterEvent) {
      throw StateError('Simulated commit failure after synchronous event');
    }
  }
}

class _TestElement extends Element {
  _TestElement({required Widget widget}) : super(widget);

  int buildCount = 0;
  void Function()? onRebuildCallback;

  void simulateMount(ElementScheduler scheduler) {
    assignScheduler(scheduler);
    mount(null, null);
    performRebuild();
    buildCount = 0;
  }

  @override
  void performRebuild() {
    super.performRebuild();
    buildCount++;
    onRebuildCallback?.call();
  }
}

class _AlwaysPendingLayoutOwner extends LayoutOwner {
  @override
  bool get hasPendingLayout => true;

  @override
  int flushLayout({int maxIterations = 1000, LayoutNode? scope}) => 0;
}

class _BuildDuringLayoutOwner extends LayoutOwner {
  void Function()? onFlush;

  @override
  int flushLayout({int maxIterations = 1000, LayoutNode? scope}) {
    onFlush?.call();
    return 0;
  }
}

class _ToggleFailureLayoutNode extends LayoutNode {
  bool shouldThrow = false;
  int layoutCount = 0;
  void Function()? onLayout;

  @override
  void performLayout() {
    layoutCount++;
    onLayout?.call();
    if (shouldThrow) {
      throw StateError('simulated layout failure');
    }
    size = constraints!.smallest;
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {}
}

class _TestWidget extends Widget {
  const _TestWidget();

  @override
  Element createElement() => throw UnimplementedError();
}

void main() {
  group('status-top visible range transaction', () {
    late LayoutOwner owner;
    late _ToggleFailureLayoutNode layout;
    late NativelyEngine engine;
    late _TestElement element;
    late _MockConsumer consumer;
    var value = 'before';
    final errors = <Object>[];
    const id = NativeNodeId(0);
    NativeTreeSnapshot snapshot() => NativeTreeSnapshot(
      rootId: id,
      nodes: {
        id: NativeNode(
          id: id,
          viewType: const NativeViewType('label'),
          properties: {'text': NativeValue.string(value)},
        ),
      },
    );

    setUp(() {
      value = 'before';
      errors.clear();
      owner = LayoutOwner();
      layout = _ToggleFailureLayoutNode();
      owner.rootNode = layout;
      layout.layout(const BoxConstraints.tightFor(width: 100, height: 200));
      owner.flushLayout();
      consumer = _MockConsumer();
      engine = NativelyEngine(
        layoutOwner: owner,
        consumer: consumer,
        materializer: DelegateNativeTreeMaterializer((_) => snapshot()),
      );
      element = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = element;
      engine.flush();
      consumer.committedBatches.clear();
    });

    RangePreparationResult request({
      void Function()? prepare,
      NativeTreeSnapshot Function()? desired,
      bool ready = true,
      void Function()? acknowledge,
      void Function(FrameworkFlushFailure)? onFlushFailure,
    }) => engine.prepareVisibleRange(
      scope: element,
      layoutScope: layout,
      nativeScope: id,
      prepare:
          prepare ??
          () {
            value = 'after';
          },
      isReady: () => ready,
      materialise: (_) => NativeMaterializationResult(
        snapshot: (desired ?? snapshot)(),
        onCommitSuccess: acknowledge,
      ),
      onError: (error, _) => errors.add(error),
      onFlushFailure: onFlushFailure,
    );

    test('complete follows canonical commit and acknowledgement', () {
      var acknowledged = false;
      expect(
        request(
          acknowledge: () {
            expect(consumer.committedBatches, hasLength(1));
            acknowledged = true;
          },
        ),
        RangePreparationResult.complete,
      );
      expect(acknowledged, isTrue);
      expect(
        engine.committedSnapshot[id]!.properties['text'],
        const NativeValue.string('after'),
      );
      expect(consumer.committedBatches.single.mutations, hasLength(1));
    });

    test('busy event and recursive preparation cannot publish', () {
      const event = NativeEventDescriptor(nodeId: id, eventType: 'test');
      engine.registerEventCallback(event, (_) {
        expect(request(), RangePreparationResult.busy);
      });
      engine.dispatchEvent(event, null);
      expect(
        request(
          prepare: () {
            expect(request(), RangePreparationResult.busy);
            value = 'after';
          },
        ),
        RangePreparationResult.complete,
      );
      expect(consumer.committedBatches, hasLength(1));
    });

    test('not ready or escaped native scope preserves committed identity', () {
      final before = engine.committedSnapshot;
      expect(request(ready: false), RangePreparationResult.scope);
      expect(identical(engine.committedSnapshot, before), isTrue);
      expect(
        request(
          desired: () => NativeTreeSnapshot(
            rootId: const NativeNodeId(7),
            nodes: {
              id: snapshot()[id]!.copyWith(parentId: const NativeNodeId(7)),
              const NativeNodeId(7): NativeNode(
                id: const NativeNodeId(7),
                viewType: const NativeViewType('unrelated'),
                children: const [id],
              ),
            },
          ),
        ),
        RangePreparationResult.scope,
      );
      expect(consumer.committedBatches, isEmpty);
      expect(identical(engine.committedSnapshot, before), isTrue);
    });

    test(
      'throw reports once and unresolved build prevents another attempt',
      () {
        var attempts = 0;
        expect(
          request(
            prepare: () {
              attempts++;
              throw StateError('builder');
            },
          ),
          RangePreparationResult.failed,
        );
        expect(errors, hasLength(1));
        expect(
          request(
            prepare: () {
              attempts++;
            },
          ),
          RangePreparationResult.failureBarrier,
        );
        expect(attempts, 1);
        expect(consumer.committedBatches, isEmpty);
      },
    );

    test('failed native commit is not complete and retains barrier', () {
      final before = engine.committedSnapshot;
      consumer.shouldThrow = true;
      expect(request(), RangePreparationResult.failed);
      expect(errors, hasLength(1));
      expect(identical(engine.committedSnapshot, before), isTrue);
      expect(request(), RangePreparationResult.failureBarrier);
    });

    test(
      'scoped layout waits for owned failure and ignores a detached node',
      () {
        final before = engine.committedSnapshot;
        final failedNode = layout;
        engine.blocksFailedLayoutRetry = (node) => identical(node, failedNode);
        final reports = <FrameworkFlushFailure>[];
        expect(
          request(
            prepare: () {
              layout.shouldThrow = true;
              layout.markNeedsLayout();
            },
            onFlushFailure: reports.add,
          ),
          RangePreparationResult.failed,
        );
        expect(reports.single.layoutNode, same(failedNode));
        final attempts = failedNode.layoutCount;
        expect(request(), RangePreparationResult.failureBarrier);
        expect(failedNode.layoutCount, attempts);
        expect(consumer.committedBatches, isEmpty);
        expect(engine.committedSnapshot, same(before));

        layout = _ToggleFailureLayoutNode();
        owner.rootNode = layout;
        layout.layout(const BoxConstraints.tightFor(width: 100, height: 200));
        expect(owner.failedNode, same(failedNode));
        expect(request(), RangePreparationResult.complete);
        expect(consumer.committedBatches, hasLength(1));
        expect(failedNode.layoutCount, attempts);
      },
    );

    test(
      'native commit refuses recursive preparation without another batch',
      () {
        consumer.onConsume = () {
          expect(engine.state, EngineState.committingNative);
          expect(request(), RangePreparationResult.busy);
        };
        expect(request(), RangePreparationResult.complete);
        expect(consumer.committedBatches, hasLength(1));
      },
    );

    test('unrelated scheduled build is not drained by range preparation', () {
      final unrelated = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      unrelated.markNeedsBuild();
      final before = engine.committedSnapshot;
      expect(request(), RangePreparationResult.scope);
      expect(unrelated.buildCount, 0);
      expect(engine.dirtyQueue.hasLiveScheduledWork, isTrue);
      expect(identical(engine.committedSnapshot, before), isTrue);
      expect(consumer.committedBatches, isEmpty);
      engine.flush();
      expect(unrelated.buildCount, 1);
    });

    test('layout recursion is not admitted and does not publish', () {
      final before = engine.committedSnapshot;
      layout.onLayout = () {
        expect(request(), RangePreparationResult.scope);
      };
      layout.markNeedsLayout();
      owner.flushLayout();
      expect(consumer.committedBatches, isEmpty);
      expect(identical(engine.committedSnapshot, before), isTrue);
    });

    test('observed diff baseline cannot publish outside the native scope', () {
      final before = engine.committedSnapshot;
      expect(
        engine.prepareVisibleRange(
          scope: element,
          layoutScope: layout,
          nativeScope: const NativeNodeId(99),
          prepare: () {},
          isReady: () => true,
          materialise: (_) => NativeMaterializationResult(
            snapshot: before,
            observedDiffBase: NativeTreeSnapshot(
              rootId: id,
              nodes: {
                id: before[id]!.copyWith(
                  properties: {
                    'text': const NativeValue.string('external observation'),
                  },
                ),
              },
            ),
          ),
          onError: (error, _) => errors.add(error),
        ),
        RangePreparationResult.scope,
      );
      expect(consumer.committedBatches, isEmpty);
      expect(identical(engine.committedSnapshot, before), isTrue);
    });

    test('closed root is not prepared', () {
      engine.rootElement = null;
      expect(request(), RangePreparationResult.closed);
      expect(consumer.committedBatches, isEmpty);
    });
  });

  test(
    'unresolved layout-time build rejects materialisation then ordinary retry',
    () {
      var materializations = 0;
      final owner = _BuildDuringLayoutOwner();
      final engine = NativelyEngine(
        layoutOwner: owner,
        materializer: DelegateNativeTreeMaterializer((_) {
          materializations++;
          return const NativeTreeSnapshot.empty();
        }),
      );
      final root = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = root;
      owner.onFlush = root.markNeedsBuild;
      expect(engine.flush, throwsStateError);
      expect(materializations, 0);
      expect(engine.state, EngineState.idle);
      expect(engine.dirtyQueue.scheduledCount, 1);
      owner.onFlush = null;
      engine.flush();
      expect(materializations, 1);
      expect(root.buildCount, 1);
    },
  );

  test(
    'recursive engine flush during scoped completion aborts before materialisation',
    () {
      var materializations = 0;
      final owner = _BuildDuringLayoutOwner();
      final engine = NativelyEngine(
        layoutOwner: owner,
        materializer: DelegateNativeTreeMaterializer((_) {
          materializations++;
          return const NativeTreeSnapshot.empty();
        }),
      );
      final root = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = root;
      owner.onFlush = () =>
          engine.dirtyQueue.runLayoutConfiguration(root, engine.flush);
      expect(engine.flush, throwsStateError);
      expect(materializations, 0);
      expect(engine.state, EngineState.idle);
      owner.onFlush = null;
      engine.flush();
      expect(materializations, 0);
      root.markNeedsBuild();
      engine.flush();
      expect(materializations, 1);
    },
  );
  test(
    'exact native publication evidence may promote during event delivery',
    () {
      const descriptor = NativeEventDescriptor(
        nodeId: NativeNodeId(1),
        eventType: 'publication',
      );
      final engine = NativelyEngine();
      final baseline = engine.committedSnapshot;
      final candidate = NativeTreeSnapshot(
        rootId: const NativeNodeId(1),
        nodes: {
          const NativeNodeId(1): NativeNode(
            id: const NativeNodeId(1),
            viewType: const NativeViewType('UIView'),
          ),
        },
      );
      var promoted = false;

      engine.registerEventCallback(descriptor, (_) {
        promoted = engine.promotePublishedSnapshot(baseline, candidate);
      });
      engine.dispatchEvent(descriptor);

      expect(promoted, isTrue);
      expect(engine.committedSnapshot, same(candidate));
      expect(engine.promotePublishedSnapshot(baseline, candidate), isFalse);
    },
  );

  test('publication OPEN precedes destructive diff and holds old snapshot', () {
    const boundaryId = NativeNodeId(1);
    const oldId = NativeNodeId(2);
    const candidateId = NativeNodeId(3);
    final oldSnapshot = NativeTreeSnapshot(
      rootId: boundaryId,
      nodes: {
        boundaryId: NativeNode(
          id: boundaryId,
          viewType: const NativeViewType('group'),
          children: const [oldId],
        ),
        oldId: NativeNode(
          id: oldId,
          parentId: boundaryId,
          viewType: const NativeViewType('label'),
        ),
      },
    );
    final candidateSnapshot = NativeTreeSnapshot(
      rootId: boundaryId,
      nodes: {
        boundaryId: oldSnapshot[boundaryId]!.copyWith(
          children: const [candidateId],
        ),
        candidateId: NativeNode(
          id: candidateId,
          parentId: boundaryId,
          viewType: const NativeViewType('label'),
        ),
      },
    );
    final open = PublicationOpenMutation(
      identity: const NativePublicationIdentity(
        sessionEpoch: 7,
        boundaryNodeId: boundaryId,
        publicationId: 1,
        expectedPublishedGeneration: 0,
        candidateRootId: candidateId,
      ),
      oldRootId: oldId,
      scopeKind: 0,
    );
    var desired = oldSnapshot;
    var isOpening = false;
    final consumer = _MockConsumer();
    final engine = NativelyEngine(
      consumer: consumer,
      materializer: DelegateNativeTreeMaterializer(
        (_) => desired,
        materialiseIncrementalCallback: (_, previous) =>
            NativeMaterializationResult(
              snapshot: desired,
              preCommitMutations: isOpening ? [open] : const [],
              promoteSnapshotOnCommit: !isOpening,
            ),
      ),
    );
    engine.rootElement = _TestElement(widget: const _TestWidget())
      ..simulateMount(engine.dirtyQueue);
    engine.flush();

    desired = candidateSnapshot;
    isOpening = true;
    final batch = engine.flush();
    expect(batch.mutations.first, open);
    expect(
      batch.mutations.skip(1),
      contains(const DeleteNodeMutation(id: oldId)),
    );
    expect(engine.committedSnapshot, same(oldSnapshot));
    expect(consumer.committedBatches.last, same(batch));
  });

  test('staged commit retains the published baseline until publication', () {
    const rootId = NativeNodeId(10);
    final oldSnapshot = NativeTreeSnapshot(
      rootId: rootId,
      nodes: {
        rootId: NativeNode(
          id: rootId,
          viewType: const NativeViewType('label'),
          properties: const {'text': NativeStringValue('old')},
        ),
      },
    );
    final candidateSnapshot = oldSnapshot.update(
      upsertNodes: [
        oldSnapshot[rootId]!.copyWith(
          properties: const {'text': NativeStringValue('candidate')},
        ),
      ],
    );
    var desired = oldSnapshot;
    var staged = false;
    var published = false;
    final consumer = _MockConsumer();
    final engine = NativelyEngine(
      consumer: consumer,
      materializer: DelegateNativeTreeMaterializer(
        (_) => desired,
        materialiseIncrementalCallback: (_, previous) =>
            NativeMaterializationResult(
              snapshot: desired,
              promoteSnapshotOnCommit: !staged || published,
              buildCommitBatch: staged && !published
                  ? (ordinary) {
                      expect(
                        ordinary.mutations
                            .whereType<SetPropertyMutation>()
                            .single
                            .value,
                        const NativeStringValue('candidate'),
                      );
                      return MutationBatch([
                        const DeleteNodeMutation(id: NativeNodeId(99)),
                      ]);
                    }
                  : null,
            ),
      ),
    );
    engine.rootElement = _TestElement(widget: const _TestWidget())
      ..simulateMount(engine.dirtyQueue);

    engine.flush();
    expect(engine.committedSnapshot, same(oldSnapshot));

    desired = candidateSnapshot;
    staged = true;
    final stagedBatch = engine.flush();
    expect(stagedBatch.mutations, [
      const DeleteNodeMutation(id: NativeNodeId(99)),
    ]);
    expect(engine.committedSnapshot, same(oldSnapshot));

    published = true;
    final publishedBatch = engine.flush();
    expect(
      publishedBatch.mutations.whereType<SetPropertyMutation>().single.value,
      const NativeStringValue('candidate'),
    );
    expect(engine.committedSnapshot, same(candidateSnapshot));
    expect(consumer.committedBatches, hasLength(3));
  });

  test(
    'zero-mutation adoption commits desired state and acknowledges capture',
    () {
      const id = NativeNodeId(10);
      var desired = NativeTreeSnapshot(
        rootId: id,
        nodes: {
          id: NativeNode(
            id: id,
            viewType: const NativeViewType('editor'),
            properties: const {'text': NativeStringValue('12')},
          ),
        },
      );
      NativeTreeSnapshot? observed;
      var acknowledgments = 0;
      final consumer = _MockConsumer();
      final engine = NativelyEngine(
        consumer: consumer,
        materializer: DelegateNativeTreeMaterializer(
          (_) => desired,
          materialiseIncrementalCallback: (_, previous) =>
              NativeMaterializationResult(
                snapshot: desired,
                observedDiffBase: observed,
                onCommitSuccess: () {
                  acknowledgments++;
                },
              ),
        ),
      );
      engine.rootElement = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.flush();
      desired = desired.update(
        upsertNodes: [
          desired[id]!.copyWith(
            properties: const {'text': NativeStringValue('123')},
          ),
        ],
      );
      observed = desired;
      expect(engine.flush().mutations, isEmpty);
      expect(consumer.committedBatches, hasLength(1));
      expect(acknowledgments, 2);
      expect(engine.committedSnapshot, same(desired));
    },
  );

  test(
    'observed diff baseline corrects rejection and survives failed flush',
    () {
      const id = NativeNodeId(10);
      final desired = NativeTreeSnapshot(
        rootId: id,
        nodes: {
          id: NativeNode(
            id: id,
            viewType: const NativeViewType('editor'),
            properties: const {'text': NativeStringValue('12')},
          ),
        },
      );
      NativeTreeSnapshot? observed;
      var acknowledgments = 0;
      final consumer = _MockConsumer();
      final engine = NativelyEngine(
        consumer: consumer,
        materializer: DelegateNativeTreeMaterializer(
          (_) => desired,
          materialiseIncrementalCallback: (_, previous) =>
              NativeMaterializationResult(
                snapshot: desired,
                observedDiffBase: observed,
                onCommitSuccess: () {
                  acknowledgments++;
                  observed = null;
                },
              ),
        ),
      );
      engine.rootElement = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.flush();
      observed = desired.update(
        upsertNodes: [
          desired[id]!.copyWith(
            properties: const {'text': NativeStringValue('12a')},
          ),
        ],
      );
      consumer.shouldThrow = true;
      expect(engine.flush, throwsStateError);
      expect(acknowledgments, 1);
      expect(observed, isNotNull);
      consumer.shouldThrow = false;
      final batch = engine.flush();
      expect(
        batch.mutations.whereType<SetPropertyMutation>().single.value,
        const NativeStringValue('12'),
      );
      expect(acknowledgments, 2);
      expect(observed, isNull);
    },
  );

  group('NativelyEngine flush lifecycle & coordination', () {
    test(
      'execution order: dirty elements -> layout -> materialise -> diff -> commit',
      () {
        final log = <String>[];
        final fakeHost = FakeNativeHost();
        final layoutOwner = LayoutOwner();

        const rootNodeId = NativeNodeId(0);
        var currentText = 'initial';

        final materializer = DelegateNativeTreeMaterializer((element) {
          log.add('materialise');
          return NativeTreeSnapshot(
            rootId: rootNodeId,
            nodes: {
              rootNodeId: NativeNode(
                id: rootNodeId,
                viewType: const NativeViewType('label'),
                properties: {'text': NativeValue.string(currentText)},
              ),
            },
          );
        });

        final engine = NativelyEngine(
          layoutOwner: layoutOwner,
          materializer: materializer,
          consumer: fakeHost,
        );

        final element = _TestElement(widget: const _TestWidget())
          ..simulateMount(engine.dirtyQueue)
          ..onRebuildCallback = () {
            log.add('element-rebuild');
          };

        engine.rootElement = element;

        // First flush: initial tree creation
        final batch1 = engine.flush();
        expect(batch1.isNotEmpty, isTrue);
        expect(fakeHost.toTreeSnapshot(), equals(engine.committedSnapshot));
        expect(log, equals(['materialise']));

        log.clear();

        // Trigger dirty element: element rebuilds, then materialises, diffs, and commits
        currentText = 'updated';
        element.markNeedsBuild();

        final batch2 = engine.flush();
        expect(log, equals(['element-rebuild', 'materialise']));
        expect(element.buildCount, equals(1));
        expect(fakeHost.toTreeSnapshot(), equals(engine.committedSnapshot));
        expect(
          fakeHost[rootNodeId]?.properties['text'],
          equals(const NativeValue.string('updated')),
        );

        // Verify batch2 was only a property update, NOT recreate
        expect(batch2.length, equals(1));
        expect(batch2[0], isA<SetPropertyMutation>());
      },
    );

    test('pending layout guard blocks native materialisation', () {
      var materialiseCalls = 0;
      final engine = NativelyEngine(
        layoutOwner: _AlwaysPendingLayoutOwner(),
        materializer: DelegateNativeTreeMaterializer((_) {
          materialiseCalls++;
          return const NativeTreeSnapshot.empty();
        }),
      );
      final element = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = element;

      expect(
        () => engine.flush(),
        throwsA(
          isA<StateError>().having(
            (error) => error.toString(),
            'message',
            contains('layout work remains pending'),
          ),
        ),
      );
      expect(materialiseCalls, 0);
      expect(engine.state, EngineState.idle);
    });

    test('layout failure aborts materialisation and remains retryable', () {
      final layoutOwner = LayoutOwner();
      final layoutNode = _ToggleFailureLayoutNode();
      layoutNode.attach(layoutOwner);
      layoutNode.layout(
        const BoxConstraints.tightFor(width: 10.0, height: 10.0),
      );

      var materialiseCalls = 0;
      final engine = NativelyEngine(
        layoutOwner: layoutOwner,
        materializer: DelegateNativeTreeMaterializer((_) {
          materialiseCalls++;
          return const NativeTreeSnapshot.empty();
        }),
      );
      final element = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = element;

      layoutNode.shouldThrow = true;
      layoutNode.markNeedsLayout();

      expect(() => engine.flush(), throwsStateError);
      expect(materialiseCalls, 0);
      expect(layoutOwner.hasPendingLayout, isTrue);
      expect(layoutNode.needsLayout, isTrue);
      expect(engine.state, EngineState.idle);

      layoutNode.shouldThrow = false;
      engine.flush();

      expect(layoutOwner.hasPendingLayout, isFalse);
      expect(layoutNode.needsLayout, isFalse);
      expect(materialiseCalls, 1);
    });

    test('no-op flush produces no mutations and does not call consumer', () {
      final consumer = _MockConsumer();
      const rootId = NativeNodeId(0);
      final snapshot = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {
          rootId: NativeNode(
            id: rootId,
            viewType: const NativeViewType('view'),
          ),
        },
      );

      final engine = NativelyEngine(
        materializer: DelegateNativeTreeMaterializer((_) => snapshot),
        consumer: consumer,
      );

      final element = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = element;

      final batch1 = engine.flush();
      expect(batch1.isNotEmpty, isTrue);
      expect(consumer.committedBatches.length, equals(1));

      // Second flush without state changes
      final batch2 = engine.flush();
      expect(batch2.isEmpty, isTrue);
      expect(consumer.committedBatches.length, equals(1)); // Still 1
    });

    test(
      'non-empty batch without consumer does not advance committed state',
      () {
        const rootId = NativeNodeId(0);
        final snapshot = NativeTreeSnapshot(
          rootId: rootId,
          nodes: {
            rootId: NativeNode(
              id: rootId,
              viewType: const NativeViewType('view'),
            ),
          },
        );

        final engine = NativelyEngine(
          materializer: DelegateNativeTreeMaterializer((_) => snapshot),
        );
        final element = _TestElement(widget: const _TestWidget())
          ..simulateMount(engine.dirtyQueue);
        engine.rootElement = element;

        expect(() => engine.flush(), throwsA(isA<StateError>()));
        expect(
          engine.committedSnapshot,
          equals(const NativeTreeSnapshot.empty()),
        );
        expect(engine.hasPendingFailedCommit, isTrue);

        final consumer = _MockConsumer();
        engine.consumer = consumer;
        final retry = engine.flush();

        expect(retry.isNotEmpty, isTrue);
        expect(engine.committedSnapshot, equals(snapshot));
        expect(consumer.committedBatches, hasLength(1));
        expect(engine.hasPendingFailedCommit, isFalse);
      },
    );

    test(
      'commit failure retains its original cause when cleanup also fails',
      () {
        final nativeError = StateError('native transport rejected the batch');
        final nativeStack = StackTrace.current;
        final cleanupError = StateError('failed commit cleanup');
        final cleanupStack = StackTrace.fromString('cleanup original stack');
        const id = NativeNodeId(1);
        final desired = NativeTreeSnapshot(
          rootId: id,
          nodes: {
            id: NativeNode(id: id, viewType: const NativeViewType('view')),
          },
        );
        final consumer = _MockConsumer()
          ..onConsume = () =>
              Error.throwWithStackTrace(nativeError, nativeStack);
        final engine = NativelyEngine(
          consumer: consumer,
          materializer: DelegateNativeTreeMaterializer(
            (_) => desired,
            materialiseIncrementalCallback: (_, _) =>
                NativeMaterializationResult(
                  snapshot: desired,
                  onCommitFailure: () =>
                      Error.throwWithStackTrace(cleanupError, cleanupStack),
                ),
          ),
        );
        engine.rootElement = _TestElement(widget: const _TestWidget())
          ..simulateMount(engine.dirtyQueue);

        final managed = <FrameworkFlushFailure>[];
        engine.flush(onFlushFailure: managed.add);
        expect(managed.map((failure) => failure.error), [
          nativeError,
          cleanupError,
        ]);
        expect(managed.map((failure) => failure.stack.toString()), [
          nativeStack.toString(),
          cleanupStack.toString(),
        ]);
        expect(managed.map((failure) => failure.phase), [
          'native commit',
          'native commit cleanup',
        ]);
        expect(engine.committedSnapshot.nodeCount, 0);

        final direct = <FrameworkErrorDetails>[];
        setFrameworkErrorObserver(direct.add);
        addTearDown(() => setFrameworkErrorObserver(null));
        expect(() => engine.flush(), throwsA(same(nativeError)));
        expect(direct.single.exception, same(cleanupError));
        expect(direct.single.stack.toString(), cleanupStack.toString());
        expect(engine.hasPendingFailedCommit, isTrue);

        consumer.onConsume = null;
        expect(engine.flush().isNotEmpty, isTrue);
        expect(engine.committedSnapshot, same(desired));
      },
    );

    test(
      'non-null root without materializer fails before destructive diffing',
      () {
        final consumer = _MockConsumer();
        final engine = NativelyEngine(consumer: consumer);
        final element = _TestElement(widget: const _TestWidget())
          ..simulateMount(engine.dirtyQueue);
        engine.rootElement = element;

        expect(() => engine.flush(), throwsA(isA<StateError>()));
        expect(
          engine.committedSnapshot,
          equals(const NativeTreeSnapshot.empty()),
        );
        expect(consumer.committedBatches, isEmpty);
        expect(engine.hasPendingFailedCommit, isFalse);
      },
    );

    test('reentrancy guards: reject nested flush during flush or commit', () {
      late NativelyEngine engine;
      final element = _TestElement(widget: const _TestWidget());

      engine = NativelyEngine(
        materializer: DelegateNativeTreeMaterializer((_) {
          // Attempting nested flush during flushingFramework
          engine.flush();
          return const NativeTreeSnapshot.empty();
        }),
      );

      element.simulateMount(engine.dirtyQueue);
      engine.rootElement = element;
      element.markNeedsBuild();

      expect(() => engine.flush(), throwsA(isA<StateError>()));
    });

    test('commit failure does not advance committed snapshot', () {
      final consumer = _MockConsumer();
      const rootId = NativeNodeId(0);

      var version = 1;
      final engine = NativelyEngine(
        materializer: DelegateNativeTreeMaterializer((_) {
          return NativeTreeSnapshot(
            rootId: rootId,
            nodes: {
              rootId: NativeNode(
                id: rootId,
                viewType: const NativeViewType('view'),
                properties: {'v': NativeValue.int(version)},
              ),
            },
          );
        }),
        consumer: consumer,
      );

      final element = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = element;

      // Successful first commit
      engine.flush();
      expect(engine.committedSnapshot.nodeCount, equals(1));
      expect(
        engine.committedSnapshot[rootId]?.properties['v'],
        equals(const NativeValue.int(1)),
      );

      // Now configure consumer to fail on second commit
      version = 2;
      consumer.shouldThrow = true;
      element.markNeedsBuild();

      expect(() => engine.flush(), throwsA(isA<StateError>()));

      // Invariant: committedSnapshot remains at version 1!
      expect(
        engine.committedSnapshot[rootId]?.properties['v'],
        equals(const NativeValue.int(1)),
      );
      expect(engine.hasPendingFailedCommit, isTrue);

      // Fix failure and retry
      consumer.shouldThrow = false;
      element.markNeedsBuild();
      engine.flush();

      expect(
        engine.committedSnapshot[rootId]?.properties['v'],
        equals(const NativeValue.int(2)),
      );
      expect(engine.hasPendingFailedCommit, isFalse);
    });

    test(
      'event dispatch schedules work without synchronous framework commit',
      () {
        final fakeHost = FakeNativeHost();
        const buttonId = NativeNodeId(0);
        const tapDescriptor = NativeEventDescriptor(
          nodeId: buttonId,
          eventType: 'tap',
        );

        var counter = 0;
        final engine = NativelyEngine(
          materializer: DelegateNativeTreeMaterializer((_) {
            return NativeTreeSnapshot(
              rootId: buttonId,
              nodes: {
                buttonId: NativeNode(
                  id: buttonId,
                  viewType: const NativeViewType('button'),
                  properties: {'count': NativeValue.int(counter)},
                  eventTypes: const {'tap'},
                ),
              },
            );
          }),
          consumer: fakeHost,
        );

        final element = _TestElement(widget: const _TestWidget())
          ..simulateMount(engine.dirtyQueue);
        engine.rootElement = element;

        // Initial commit
        engine.flush();
        expect(
          fakeHost[buttonId]?.properties['count'],
          equals(const NativeValue.int(0)),
        );

        // Register callback that increments state
        engine.registerEventCallback(tapDescriptor, (_) {
          counter++;
          element.markNeedsBuild();
        });

        // Dispatch event
        engine.dispatchEvent(tapDescriptor);

        // Invariant: Event dispatch MUST NOT synchronously commit native changes!
        expect(
          fakeHost[buttonId]?.properties['count'],
          equals(const NativeValue.int(0)),
        );
        expect(engine.dirtyQueue.hasScheduledWork, isTrue);

        // Calling flush afterwards commits the work
        engine.flush();
        expect(
          fakeHost[buttonId]?.properties['count'],
          equals(const NativeValue.int(1)),
        );
      },
    );

    test(
      'events emitted synchronously during native commit are deferred until commit acknowledgement',
      () {
        const nodeId = NativeNodeId(91);
        const descriptor = NativeEventDescriptor(
          nodeId: nodeId,
          eventType: 'scrollAnimationEnd',
        );

        late NativelyEngine engine;
        final observedStates = <EngineState>[];
        var observedPayload = 0.0;

        final materializer = DelegateNativeTreeMaterializer((_) {
          return NativeTreeSnapshot(
            rootId: nodeId,
            nodes: {
              nodeId: NativeNode(
                id: nodeId,
                viewType: const NativeViewType('UIScrollView'),
              ),
            },
          );
        });

        engine = NativelyEngine(materializer: materializer);
        engine.consumer = _EventDuringCommitConsumer(
          engine: engine,
          descriptor: descriptor,
        );
        engine.registerEventCallback(descriptor, (payload) {
          observedStates.add(engine.state);
          observedPayload = payload! as double;
        });

        final element = _TestElement(widget: const _TestWidget())
          ..simulateMount(engine.dirtyQueue);
        engine.rootElement = element;

        engine.flush();

        expect(observedPayload, equals(42.0));
        expect(observedStates, equals([EngineState.dispatchingEvent]));
        expect(engine.state, equals(EngineState.idle));
      },
    );

    test('events emitted by a failed native commit are discarded', () {
      const nodeId = NativeNodeId(92);
      const descriptor = NativeEventDescriptor(
        nodeId: nodeId,
        eventType: 'scrollAnimationEnd',
      );

      late NativelyEngine engine;
      var callbackCount = 0;
      final materializer = DelegateNativeTreeMaterializer((_) {
        return NativeTreeSnapshot(
          rootId: nodeId,
          nodes: {
            nodeId: NativeNode(
              id: nodeId,
              viewType: const NativeViewType('UIScrollView'),
            ),
          },
        );
      });

      engine = NativelyEngine(materializer: materializer);
      engine.consumer = _EventDuringCommitConsumer(
        engine: engine,
        descriptor: descriptor,
        shouldThrowAfterEvent: true,
      );
      engine.registerEventCallback(descriptor, (_) => callbackCount++);

      final element = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = element;

      expect(() => engine.flush(), throwsStateError);
      expect(callbackCount, equals(0));
      expect(engine.state, equals(EngineState.idle));
    });

    test('calling flush during event dispatch is rejected', () {
      late NativelyEngine engine;
      const desc = NativeEventDescriptor(
        nodeId: NativeNodeId(1),
        eventType: 'click',
      );

      engine = NativelyEngine();
      engine.registerEventCallback(desc, (_) {
        engine.flush();
      });

      expect(() => engine.dispatchEvent(desc), throwsA(isA<StateError>()));
    });

    test('engine reset clears trees, queues, and state cleanly', () {
      final engine = NativelyEngine();
      final element = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = element;

      element.markNeedsBuild();
      expect(engine.dirtyQueue.hasScheduledWork, isTrue);

      engine.reset();

      expect(engine.dirtyQueue.hasScheduledWork, isFalse);
      expect(engine.rootElement, isNull);
      expect(engine.committedSnapshot.isEmpty, isTrue);
      expect(engine.state, equals(EngineState.idle));
    });

    test('additionalMutations from materializer are committed in flush', () {
      final fakeHost = _MockConsumer();
      const nodeId = NativeNodeId(10);
      const scrollTo = ScrollToMutation(
        id: nodeId,
        offset: 150.0,
        animated: false,
      );

      final snapshot = NativeTreeSnapshot(
        rootId: nodeId,
        nodes: {
          nodeId: NativeNode(
            id: nodeId,
            viewType: const NativeViewType('scroll'),
          ),
        },
      );

      var hasPending = true;
      final materializer = DelegateNativeTreeMaterializer(
        (_) => snapshot,
        hasPendingNativeChanges: () => hasPending,
        materialiseIncrementalCallback: (_, previous) {
          return NativeMaterializationResult(
            snapshot: snapshot,
            changeSet: NativeChangeSet.empty,
            materializedNodeCount: 0,
            additionalMutations: const [scrollTo],
          );
        },
      );

      final engine = NativelyEngine(
        materializer: materializer,
        consumer: fakeHost,
      );
      final element = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);
      engine.rootElement = element;

      // Initial flush establishes snapshot
      engine.flush();

      // Now with no tree diff, incremental materializer supplies additionalMutations
      final batch = engine.flush();
      expect(batch.mutations, contains(scrollTo));
    });

    test('pre-commit mutations precede the ordinary diff and queued work', () {
      const nodeId = NativeNodeId(10);
      const beforeDiff = ScrollToMutation(
        id: nodeId,
        offset: 1,
        animated: false,
      );
      const afterDiff = ScrollToMutation(
        id: nodeId,
        offset: 2,
        animated: false,
      );
      final snapshot = NativeTreeSnapshot(
        rootId: nodeId,
        nodes: {
          nodeId: NativeNode(
            id: nodeId,
            viewType: const NativeViewType('scroll'),
          ),
        },
      );
      final consumer = _MockConsumer();
      final materializer = DelegateNativeTreeMaterializer(
        (_) => snapshot,
        materialiseIncrementalCallback: (_, previous) =>
            NativeMaterializationResult(
              snapshot: snapshot,
              preCommitMutations: const [beforeDiff],
              additionalMutations: const [afterDiff],
            ),
      );
      final engine = NativelyEngine(
        materializer: materializer,
        consumer: consumer,
      );
      engine.rootElement = _TestElement(widget: const _TestWidget())
        ..simulateMount(engine.dirtyQueue);

      final batch = engine.flush();

      expect(batch.mutations.first, same(beforeDiff));
      expect(batch.mutations, contains(isA<CreateNodeMutation>()));
      expect(batch.mutations.last, same(afterDiff));
      expect(consumer.committedBatches.single.mutations, batch.mutations);
    });

    test(
      'transaction failure triggers onCommitFailure, preserves staged mutations for retry, and onCommitSuccess acknowledged on retry',
      () {
        final fakeHost = _MockConsumer();
        const nodeId = NativeNodeId(10);
        const scrollTo = ScrollToMutation(
          id: nodeId,
          offset: 150.0,
          animated: false,
        );

        final snapshot = NativeTreeSnapshot(
          rootId: nodeId,
          nodes: {
            nodeId: NativeNode(
              id: nodeId,
              viewType: const NativeViewType('scroll'),
            ),
          },
        );

        var successCalls = 0;
        var failureCalls = 0;
        var additional = <NativeMutation>[];

        final materializer = DelegateNativeTreeMaterializer(
          (_) => snapshot,
          hasPendingNativeChanges: () => additional.isNotEmpty,
          materialiseIncrementalCallback: (_, previous) {
            final toSend = List<NativeMutation>.from(additional);
            return NativeMaterializationResult(
              snapshot: snapshot,
              changeSet: NativeChangeSet.empty,
              materializedNodeCount: 0,
              additionalMutations: toSend,
              onCommitSuccess: () {
                successCalls++;
                additional.clear();
              },
              onCommitFailure: () {
                failureCalls++;
              },
            );
          },
        );

        final engine = NativelyEngine(
          materializer: materializer,
          consumer: fakeHost,
        );
        final element = _TestElement(widget: const _TestWidget())
          ..simulateMount(engine.dirtyQueue);
        engine.rootElement = element;

        // 1. Initial flush succeeds and establishes native state.
        engine.flush();

        // The callbacks above also describe the initial structural commit. Reset
        // the counters so the assertions below measure only the imperative
        // ScrollTo transaction and its retry lifecycle.
        successCalls = 0;
        failureCalls = 0;

        // Queue the imperative command only after the initial state is committed.
        additional = [scrollTo];

        // 2. Simulate failure during command commit.
        fakeHost.shouldThrow = true;
        expect(() => engine.flush(), throwsA(isA<StateError>()));
        expect(failureCalls, equals(1));
        expect(successCalls, equals(0));
        expect(additional, contains(scrollTo));

        // 3. Retry succeeds cleanly
        fakeHost.shouldThrow = false;
        final retryBatch = engine.flush();
        expect(retryBatch.mutations, contains(scrollTo));
        expect(successCalls, equals(1));
        expect(additional, isEmpty);
      },
    );
  });
}
