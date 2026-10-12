import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:test/test.dart';

class _Group extends NativeControl {
  const _Group({required super.child});

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

class _Leaf extends NativeControl {
  const _Leaf();

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

class _CoupledRemovalContent extends StatelessWidget {
  const _CoupledRemovalContent({required this.remove});

  final bool remove;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topLeft,
    child: _Group(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!remove)
            const SizedBox(
              key: ValueKey('removed'),
              width: 100,
              height: 50,
              child: _Leaf(),
            ),

          const SizedBox(
            key: ValueKey('retained'),
            width: 100,
            height: 50,
            child: _Leaf(),
          ),
        ],
      ),
    ),
  );
}

void main() {
  for (final epoch in <int?>[null, 33]) {
    test(
      'ordinary coupled removal retains native identities: epoch=$epoch',
      () {
        final root = NativeControlRoot(
          navigationSessionEpoch: epoch,
          child: const _CoupledRemovalContent(remove: false),
        ).createElement();
        root.mount(null, null);
        addTearDown(() {
          root.deactivate();
          root.unmount();
        });
        final layout = LayoutOwner();
        root.layoutNode.attach(layout);
        const constraints = BoxConstraints.tightFor(width: 100, height: 200);
        root.layoutNode.layout(constraints);
        final before = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        root.acknowledgePendingMutations(snapshot: before);
        final parent = before[before[before.rootId!]!.children.single]!;
        final removedId = parent.children.first;
        final retainedId = parent.children.last;
        expect(parent.frame, const Rect.fromLTWH(0, 0, 100, 100));
        expect(before[retainedId]!.frame, const Rect.fromLTWH(0, 50, 100, 50));

        root.update(
          NativeControlRoot(
            navigationSessionEpoch: epoch,
            child: const _CoupledRemovalContent(remove: true),
          ),
        );
        root.layoutNode.markNeedsLayout();
        root.layoutNode.layout(constraints);
        layout.flushLayout();
        final desired = root.materialiseIncremental(before);
        expect(desired[parent.id]!.frame, const Rect.fromLTWH(0, 0, 100, 50));
        expect(desired[retainedId]!.frame, const Rect.fromLTWH(0, 0, 100, 50));

        NativeTreeSnapshot after = desired;
        if (epoch != null) {
          final changedAncestor = desired.update(
            upsertNodes: [
              desired[desired.rootId!]!.copyWith(
                frame: const Rect.fromLTWH(0, 0, 100, 190),
              ),
            ],
          );
          expect(
            () => root.resolvePublicationBoundaries(before, changedAncestor),
            throwsStateError,
          );
          final fabricatedSibling = desired.update(
            upsertNodes: [
              desired[retainedId]!.copyWith(
                frame: const Rect.fromLTWH(0, 1, 100, 50),
              ),
            ],
          );
          expect(
            () => root.resolvePublicationBoundaries(before, fabricatedSibling),
            throwsStateError,
          );
          final open = root
              .resolvePublicationBoundaries(before, desired)!
              .opens
              .single;
          expect(open.identity.boundaryNodeId, parent.id);
          expect(open.oldRootId, removedId);
          root.confirmPublicationOpen(open);
          final held = root
              .resolvePublicationBoundaries(before, desired)!
              .published;
          expect(held[parent.id]!.frame, parent.frame);
          expect(held[retainedId]!.frame, before[retainedId]!.frame);
          expect(held[removedId], same(before[removedId]));
          root.confirmPublicationStage(
            PublicationStageMutation(
              identity: open.identity,
              stageRevision: 1,
              requiredPresentations: const [],
              mutations: const [],
            ),
            const NativeTreeSnapshot.empty(),
          );
          root.observePublicationDrawable(open.identity, 1);
          after = root.publicationScopedSnapshot(
            open.identity,
            before,
            desired,
          );
        } else {
          expect(root.resolvePublicationBoundaries(before, desired), isNull);
        }

        final diff = const NativeDiffer().diff(previous: before, next: after);
        expect(after[removedId], isNull);
        expect(after[parent.id]!.children, [retainedId]);
        expect(after[parent.id]!.frame, const Rect.fromLTWH(0, 0, 100, 50));
        expect(after[retainedId]!.frame, const Rect.fromLTWH(0, 0, 100, 50));
        expect(diff.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(diff.mutations.whereType<MoveChildMutation>(), isEmpty);
        expect(
          diff.mutations.whereType<DeleteNodeMutation>().map((m) => m.id),
          [removedId],
        );
      },
    );
  }

  test('no-slot removes one child without changing same-parent sibling', () {
    NativeControlRoot app(Widget? first) => NativeControlRoot(
      navigationSessionEpoch: 33,
      child: _Group(
        child: Row(
          textDirection: TextDirection.ltr,
          children: [
            SizedBox(width: 200, height: 800, child: first),
            const SizedBox(width: 200, height: 800, child: _Leaf()),
          ],
        ),
      ),
    );

    final root = app(const _Leaf()).createElement();
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    final layout = LayoutOwner();
    root.layoutNode.attach(layout);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final previous = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.acknowledgePendingMutations(snapshot: previous);
    final appRoot = previous[previous.rootId!]!;
    final parent = previous[appRoot.children.single]!;
    expect(parent.children, hasLength(2));
    final siblingId = parent.children.last;
    final sibling = previous[siblingId];

    root.update(app(null));
    root.layoutNode.markNeedsLayout();
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    layout.flushLayout();
    final desired = root.materialiseIncremental(previous);
    final movedSibling = desired.update(
      upsertNodes: [
        desired[siblingId]!.copyWith(
          frame: const Rect.fromLTWH(1, 0, 200, 800),
        ),
      ],
    );
    expect(
      () => root.resolvePublicationBoundaries(previous, movedSibling),
      throwsStateError,
    );
    final open = root
        .resolvePublicationBoundaries(previous, desired)!
        .opens
        .single;
    expect(open.identity.candidateRootId.value, 0);
    root.confirmPublicationOpen(open);
    root.confirmPublicationStage(
      PublicationStageMutation(
        identity: open.identity,
        stageRevision: 1,
        requiredPresentations: const [],
        mutations: const [],
      ),
      const NativeTreeSnapshot.empty(),
    );
    root.observePublicationDrawable(open.identity, 1);
    final published = root.publicationScopedSnapshot(
      open.identity,
      previous,
      desired,
    );
    final diff = const NativeDiffer().diff(previous: previous, next: published);
    expect(published[open.oldRootId], isNull);
    expect(published[siblingId], same(sibling));
    expect(published[parent.id]!.children, [siblingId]);
    expect(diff.mutations.whereType<DeleteNodeMutation>().map((m) => m.id), [
      open.oldRootId,
    ]);
    expect(diff.mutations.whereType<CreateNodeMutation>(), isEmpty);
    expect(diff.mutations.whereType<MoveChildMutation>(), isEmpty);
  });

  for (final removeFirst in [true, false]) {
    test(
      'no-slot and independent sibling publish in either order: $removeFirst',
      () {
        Navigator route() => Navigator(
          onGenerateInitialRoutes: (_, _) => [
            NativePageRoute<void>(builder: (_) => const _Leaf()),
          ],
        );

        NativeControlRoot app(
          Widget? first,
          Widget second,
        ) => NativeControlRoot(
          navigationSessionEpoch: 31,
          child: _Group(
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                SizedBox(width: 200, height: 800, child: _Group(child: first)),
                SizedBox(width: 200, height: 800, child: _Group(child: second)),
              ],
            ),
          ),
        );

        final root = app(const _Leaf(), const _Leaf()).createElement();
        root.mount(null, null);
        addTearDown(() {
          root.deactivate();
          root.unmount();
        });
        final layout = LayoutOwner();
        root.layoutNode.attach(layout);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        final previous = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        root.acknowledgePendingMutations(snapshot: previous);

        root.update(app(null, route()));
        root.layoutNode.markNeedsLayout();
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        layout.flushLayout();
        final desired = root.materialiseIncremental(previous);
        final opens = root
            .resolvePublicationBoundaries(previous, desired)!
            .opens;
        expect(opens, hasLength(2));
        final removal = opens.singleWhere(
          (open) => open.identity.candidateRootId.value == 0,
        );
        final replacement = opens.singleWhere(
          (open) => open.identity.candidateRootId.value != 0,
        );
        expect(
          removal.identity.boundaryNodeId,
          isNot(replacement.identity.boundaryNodeId),
        );

        for (final open in opens) {
          root.confirmPublicationOpen(open);
        }
        final candidates = root
            .resolvePublicationBoundaries(previous, desired)!
            .candidates;
        final projections =
            <
              NativePublicationIdentity,
              (NativeNode, Map<NativeNodeId, NativeNode>, Set<NativeNodeId>)
            >{};
        for (final request in candidates) {
          final identity = request.identity;
          projections[identity] = (
            desired[identity.boundaryNodeId]!,
            {for (final id in request.candidateIds) id: desired[id]!},
            desired.presentationRootIds.intersection(request.candidateIds),
          );
          root.confirmPublicationStage(
            PublicationStageMutation(
              identity: identity,
              stageRevision: 1,
              requiredPresentations: identity.candidateRootId.value == 0
                  ? const []
                  : [
                      PublicationRequiredPresentation(
                        navigatorNodeId: identity.candidateRootId,
                        presentationId: 1,
                        contentRootId: identity.candidateRootId,
                        metricsGeneration: 1,
                      ),
                    ],
              mutations: const [],
            ),
            root.publicationCandidateSnapshot(
              desired,
              request.candidateIds,
              identity: identity,
            ),
          );
          root.observePublicationDrawable(identity, 1);
        }

        var current = previous;
        for (final open
            in removeFirst ? [removal, replacement] : [replacement, removal]) {
          final identity = open.identity;
          final (boundary, nodes, presentationRoots) = projections[identity]!;
          final next = root.publicationScopedSnapshotFromProjection(
            identity,
            current,
            targetBoundary: boundary,
            candidateNodes: nodes,
            candidatePresentationRoots: presentationRoots,
          );
          final diff = const NativeDiffer().diff(previous: current, next: next);
          final otherBoundary =
              identity.boundaryNodeId == removal.identity.boundaryNodeId
              ? replacement.identity.boundaryNodeId
              : removal.identity.boundaryNodeId;
          expect(next[otherBoundary], same(current[otherBoundary]));
          expect(
            diff.mutations.every(
              (mutation) => switch (mutation) {
                CreateNodeMutation(:final id) ||
                DeleteNodeMutation(:final id) => id != otherBoundary,
                MoveChildMutation(:final childId) ||
                InsertChildMutation(:final childId) ||
                RemoveChildMutation(:final childId) => childId != otherBoundary,
                _ => true,
              },
            ),
            isTrue,
          );
          root.confirmPublicationPublishSubmitted(identity, 1);
          expect(root.confirmPublicationPublished(identity, 1, next), isTrue);
          current = next;
        }

        expect(current[removal.oldRootId], isNull);
        expect(current[replacement.oldRootId], isNull);
        expect(current[replacement.identity.candidateRootId], isNotNull);
        expect(current.rootId, previous.rootId);
      },
    );
  }

  for (final insert in [false, true]) {
    test(
      insert
          ? 'zero-old insertion publishes without an old view'
          : 'no-slot removal publishes without a candidate view',
      () {
        NativeControlRoot app(Widget? child) => NativeControlRoot(
          navigationSessionEpoch: 19,
          child: _Group(child: _Group(child: child)),
        );

        final root = app(
          insert ? const SizedBox.shrink() : const _Leaf(),
        ).createElement();
        root.mount(null, null);
        addTearDown(() {
          root.deactivate();
          root.unmount();
        });

        final layout = LayoutOwner();
        root.layoutNode.attach(layout);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        final previous = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        root.acknowledgePendingMutations(snapshot: previous);

        root.update(
          app(
            insert
                ? Navigator(
                    onGenerateInitialRoutes: (_, _) => [
                      NativePageRoute<void>(builder: (_) => const _Leaf()),
                    ],
                  )
                : null,
          ),
        );
        root.layoutNode.markNeedsLayout();
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        layout.flushLayout();
        final desired = root.materialiseIncremental(previous);
        final resolved = root.resolvePublicationBoundaries(previous, desired)!;
        expect(resolved.opens, hasLength(1));
        final open = resolved.opens.single;
        expect(open.oldRootId.value == 0, insert);
        expect(open.identity.candidateRootId.value == 0, !insert);
        root.confirmPublicationOpen(open);

        final candidateIds = root
            .resolvePublicationBoundaries(previous, desired)!
            .candidates
            .single
            .candidateIds;
        final staged = root.publicationCandidateSnapshot(
          desired,
          candidateIds,
          identity: open.identity,
        );
        root.confirmPublicationStage(
          PublicationStageMutation(
            identity: open.identity,
            stageRevision: 1,
            requiredPresentations: insert
                ? [
                    PublicationRequiredPresentation(
                      navigatorNodeId: open.identity.candidateRootId,
                      presentationId: 1,
                      contentRootId: open.identity.candidateRootId,
                      metricsGeneration: 1,
                    ),
                  ]
                : const [],
            mutations: const [],
          ),
          staged,
        );
        root.observePublicationDrawable(open.identity, 1);
        final published = root.publicationScopedSnapshot(
          open.identity,
          previous,
          desired,
        );
        root.confirmPublicationPublishSubmitted(open.identity, 1);
        expect(
          root.confirmPublicationPublished(open.identity, 1, published),
          isTrue,
        );
        if (!insert) {
          expect(published[open.oldRootId], isNull);
        }
        if (insert) {
          expect(published[open.identity.candidateRootId], isNotNull);
        }
        expect(published.rootId, previous.rootId);
      },
    );
  }

  for (final firstBoundary in [0, 1]) {
    for (final outcome in [
      'published',
      'lost terminal',
      'aborted',
      'faulted',
    ]) {
      test('independent siblings: boundary $firstBoundary $outcome first', () {
        Navigator route() => Navigator(
          onGenerateInitialRoutes: (_, _) => [
            NativePageRoute<void>(builder: (_) => const _Leaf()),
          ],
        );

        NativeControlRoot app(Widget first, Widget second) => NativeControlRoot(
          navigationSessionEpoch: 17,
          child: _Group(
            child: Row(
              textDirection: TextDirection.ltr,
              children: [
                SizedBox(width: 200, height: 800, child: _Group(child: first)),
                SizedBox(width: 200, height: 800, child: _Group(child: second)),
              ],
            ),
          ),
        );

        final root = app(const _Leaf(), const _Leaf()).createElement();
        root.mount(null, null);
        addTearDown(() {
          root.deactivate();
          root.unmount();
        });
        final layout = LayoutOwner();
        root.layoutNode.attach(layout);
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        final previous = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        root.acknowledgePendingMutations(snapshot: previous);

        root.update(app(route(), route()));
        root.layoutNode.markNeedsLayout();
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        layout.flushLayout();
        final desired = root.materialiseIncremental(previous);
        final admissions = root.resolvePublicationBoundaries(
          previous,
          desired,
        )!;
        expect(admissions.opens, hasLength(2));
        expect(admissions.published, same(previous));

        for (final open in admissions.opens) {
          root.confirmPublicationOpen(open);
        }
        final held = root.resolvePublicationBoundaries(previous, desired)!;
        expect(held.opens, isEmpty);
        expect(held.candidates, hasLength(2));

        final opens = admissions.opens;
        for (final candidate in held.candidates.reversed) {
          final identity = candidate.identity;
          final snapshot = root.publicationCandidateSnapshot(
            desired,
            candidate.candidateIds,
            identity: identity,
          );
          root.confirmPublicationStage(
            PublicationStageMutation(
              identity: identity,
              stageRevision: 1,
              requiredPresentations: [
                PublicationRequiredPresentation(
                  navigatorNodeId: identity.candidateRootId,
                  presentationId: 1,
                  contentRootId: identity.candidateRootId,
                  metricsGeneration: 1,
                ),
              ],
              mutations: const [],
            ),
            snapshot,
          );
        }
        for (final candidate in held.candidates) {
          root.observePublicationDrawable(candidate.identity, 1);
        }

        var current = previous;
        final first = opens[firstBoundary].identity;
        final second = opens[1 - firstBoundary].identity;
        if (outcome == 'aborted' || outcome == 'faulted') {
          expect(
            root.observePublicationTerminal(
              first,
              1,
              outcome == 'aborted' ? 6 : 7,
            ),
            isTrue,
          );
          expect(root.isPublicationCandidateDrawableFor(second), isTrue);
        } else {
          root.confirmPublicationPublishSubmitted(first, 1);
          if (outcome == 'published') {
            final next = root.publicationScopedSnapshot(
              first,
              current,
              desired,
            );
            expect(root.confirmPublicationPublished(first, 1, next), isTrue);
            current = next;
            expect(current[opens[firstBoundary].oldRootId], isNull);
            expect(current[opens[1 - firstBoundary].oldRootId], isNotNull);
          } else {
            // Native PUBLISH completed, but the exact PUBLISHED event was lost.
            root.requestPublicationStatus(first);
            expect(root.matchesPublicationPublished(first, 1), isTrue);
          }
        }

        final secondNext = root.publicationScopedSnapshot(
          second,
          current,
          desired,
        );
        root.confirmPublicationPublishSubmitted(second, 1);
        expect(root.confirmPublicationPublished(second, 1, secondNext), isTrue);
        current = secondNext;
        expect(current[opens[1 - firstBoundary].oldRootId], isNull);
        expect(
          current[opens[1 - firstBoundary].identity.candidateRootId],
          isNotNull,
        );

        if (outcome == 'lost terminal') {
          final recovered = root.publicationScopedSnapshot(
            first,
            current,
            desired,
          );
          expect(root.confirmPublicationPublished(first, 1, recovered), isTrue);
          expect(
            root.confirmPublicationPublished(first, 1, recovered),
            isFalse,
          );
          current = recovered;
        }

        expect(
          current[opens[1 - firstBoundary].identity.candidateRootId],
          isNotNull,
        );
        if (outcome == 'aborted' || outcome == 'faulted') {
          expect(current[opens[firstBoundary].oldRootId], isNotNull);
          expect(
            current[opens[firstBoundary].identity.candidateRootId],
            isNull,
          );
        } else {
          expect(current[opens[firstBoundary].oldRootId], isNull);
          expect(
            current[opens[firstBoundary].identity.candidateRootId],
            isNotNull,
          );
        }
        expect(current.rootId, previous.rootId);
      });
    }
  }

  test('nested candidate is subordinate while independent sibling opens', () {
    Navigator route(Widget child) => Navigator(
      onGenerateInitialRoutes: (_, _) => [
        NativePageRoute<void>(builder: (_) => child),
      ],
    );

    NativeControlRoot app(Widget first, Widget second) => NativeControlRoot(
      navigationSessionEpoch: 23,
      child: _Group(
        child: Stack(
          alignment: Alignment.topLeft,
          fit: StackFit.expand,
          children: [
            _Group(child: first),
            _Group(child: second),
          ],
        ),
      ),
    );

    final root = app(const _Leaf(), const _Leaf()).createElement();
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    final layout = LayoutOwner();
    root.layoutNode.attach(layout);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final previous = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.acknowledgePendingMutations(snapshot: previous);

    root.update(
      app(route(_Group(child: route(const _Leaf()))), route(const _Leaf())),
    );
    root.layoutNode.markNeedsLayout();
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    layout.flushLayout();
    final desired = root.materialiseIncremental(previous);
    final resolved = root.resolvePublicationBoundaries(previous, desired)!;
    expect(resolved.opens, hasLength(2));

    final firstBoundary =
        previous[previous.rootNode!.children.single]!.children.first;
    final a = resolved.opens.singleWhere(
      (open) => open.identity.boundaryNodeId == firstBoundary,
    );
    final b = resolved.opens.singleWhere(
      (open) => open.identity.boundaryNodeId != firstBoundary,
    );
    root.confirmPublicationOpen(a);
    root.confirmPublicationOpen(b);
    expect(root.observePublicationTerminal(a.identity, 0, 6), isTrue);
    expect(
      root.resolvePublicationBoundaries(previous, desired)!.opens,
      isEmpty,
    );
    expect(root.isPublicationCandidateTerminalFor(b.identity), isFalse);
  });

  test('publication stages contentReady after other candidate changes', () {
    final root = const NativeControlRoot(child: _Leaf()).createElement();
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });

    final layout = LayoutOwner();
    root.layoutNode.attach(layout);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final candidateId = root
        .materialiseIncremental(const NativeTreeSnapshot.empty())
        .rootNode!
        .id;
    final identity = NavigationTransactionIdentity(1, candidateId.value, 1, 0);
    final prepare = NavigationMutation(
      NativeNavigationCommand.prepare(identity, const []),
    );
    final readyOne = NavigationMutation(
      NativeNavigationCommand.contentReady(identity, 1, 1),
    );
    final readyTwo = NavigationMutation(
      NativeNavigationCommand.contentReady(identity, 2, 1),
    );
    final candidateIds = <NativeNodeId>{candidateId};

    root.queueMutation(prepare);
    root.queueMutation(readyOne);
    root.queueMutation(readyTwo);

    expect(root.stagePublicationMutations(candidateIds), [prepare]);
    root.acknowledgePendingMutations();
    expect(
      root.stagePublicationMutations(candidateIds, deferContentReady: true),
      isEmpty,
    );
    root.acknowledgePendingMutations();
    expect(root.stagePublicationMutations(candidateIds), [readyOne]);
    root.acknowledgePendingMutations();
    expect(root.stagePublicationMutations(candidateIds), [readyTwo]);
  });

  test('recreated Navigator admits OPEN at the native replacement slot', () {
    const b = _Leaf();
    final root = const NativeControlRoot(
      navigationSessionEpoch: 7,
      child: _Group(
        child: Stack(
          alignment: Alignment.topLeft,
          fit: StackFit.expand,
          children: [
            SizedBox(width: 400, height: 400, child: _Leaf()),
            b,
          ],
        ),
      ),
    ).createElement();
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });
    final layout = LayoutOwner();
    root.layoutNode.attach(layout);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));

    final previous = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.acknowledgePendingMutations(snapshot: previous);
    final boundaryId = previous.rootNode!.children.single;
    final boundary = previous[boundaryId]!;
    final oldRootId = boundary.children.first;
    final bId = boundary.children.last;
    Element? oldElement;
    void findOld(Element element) {
      if (element is NativeControlElement && element.nativeId == oldRootId) {
        oldElement = element;
      }
      element.visitChildren(findOld);
    }

    findOld(root);
    expect(oldElement, isNotNull);

    final replacement = Navigator(
      onGenerateInitialRoutes: (_, _) => [
        NativePageRoute<void>(builder: (_) => const _Leaf()),
      ],
    );
    root.update(
      NativeControlRoot(
        navigationSessionEpoch: 7,
        child: _Group(
          child: Stack(
            alignment: Alignment.topLeft,
            fit: StackFit.expand,
            children: [
              SizedBox(width: 400, height: 400, child: replacement),
              b,
            ],
          ),
        ),
      ),
    );
    expect(oldElement!.mounted, isFalse);
    root.layoutNode.markNeedsLayout();
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    layout.flushLayout();

    final desired = root.materialiseIncremental(previous);
    final admission = root.resolvePublicationOpen(previous, desired)!;
    final open = admission.open!;
    expect(open.identity.sessionEpoch, 7);
    expect(open.identity.boundaryNodeId, boundaryId);
    expect(open.identity.publicationId, 1);
    expect(open.identity.expectedPublishedGeneration, 0);
    expect(open.oldRootId, oldRootId);
    expect(open.identity.candidateRootId, isNot(oldRootId));
    expect(desired[open.identity.candidateRootId], isNotNull);
    expect(admission.published, same(previous));
    expect(previous[oldRootId], isNotNull);
    expect(previous[bId], isNotNull);

    // A retirement lease can leave the old native child in the desired tree
    // immediately after its staged successor. Removing the candidate still
    // reproduces the exact published sibling order.
    final retainedDesired = desired.update(
      upsertNodes: [
        previous[oldRootId]!,
        desired[boundaryId]!.copyWith(
          children: [open.identity.candidateRootId, oldRootId, bId],
        ),
      ],
    );
    expect(
      root.resolvePublicationOpen(previous, retainedDesired)!.open!.identity,
      open.identity,
    );
    final reorderedDesired = retainedDesired.update(
      upsertNodes: [
        retainedDesired[boundaryId]!.copyWith(
          children: [open.identity.candidateRootId, bId, oldRootId],
        ),
      ],
    );
    expect(
      () => root.resolvePublicationOpen(previous, reorderedDesired),
      throwsStateError,
    );

    root.confirmPublicationOpen(open);
    final held = root.resolvePublicationOpen(previous, desired)!;
    expect(held.open, isNull);
    expect(held.published[oldRootId], isNotNull);
    expect(held.published[bId], previous[bId]);
    expect(held.published[open.identity.candidateRootId], isNull);
    expect(held.published[boundaryId]!.children, [oldRootId, bId]);

    final candidate = root.publicationCandidateSnapshot(
      desired,
      held.candidateIds,
    );
    final required = [
      PublicationRequiredPresentation(
        navigatorNodeId: open.identity.candidateRootId,
        presentationId: 1,
        contentRootId: open.identity.candidateRootId,
        metricsGeneration: 1,
      ),
    ];
    final firstStage = PublicationStageMutation(
      identity: open.identity,
      stageRevision: 1,
      requiredPresentations: required,
      mutations: const [],
    );
    root.confirmPublicationStage(firstStage, candidate);
    var publicationNotifications = 0;
    root.whenStagedNativeNodePublished(
      open.identity.candidateRootId,
      () => publicationNotifications++,
    );
    root.observePublicationDrawable(open.identity, 1);
    expect(root.isPublicationCandidateDrawable, isTrue);

    final revisedStage = PublicationStageMutation(
      identity: open.identity,
      stageRevision: 2,
      requiredPresentations: required,
      mutations: const [],
    );
    root.confirmPublicationStage(revisedStage, candidate);
    expect(root.isPublicationCandidateDrawable, isFalse);
    root.observePublicationDrawable(open.identity, 1);
    expect(root.isPublicationCandidateDrawable, isFalse);
    root.observePublicationDrawable(open.identity, 2);
    expect(root.isPublicationCandidateDrawable, isTrue);

    // Native submission is not publication evidence. Only the exact terminal
    // identity and current stage revision may release the held projection.
    root.confirmPublicationPublishSubmitted(open.identity, 2);
    expect(root.isPublicationPublishPending, isTrue);
    expect(
      root.resolvePublicationOpen(previous, desired)!.published[oldRootId],
      isNotNull,
    );
    expect(root.matchesPublicationPublished(open.identity, 1), isFalse);
    expect(
      root.confirmPublicationPublished(open.identity, 1, desired),
      isFalse,
    );
    expect(publicationNotifications, 0);
    final wrongPublication = NativePublicationIdentity(
      sessionEpoch: open.identity.sessionEpoch,
      boundaryNodeId: open.identity.boundaryNodeId,
      publicationId: open.identity.publicationId + 1,
      expectedPublishedGeneration: open.identity.expectedPublishedGeneration,
      candidateRootId: open.identity.candidateRootId,
    );
    expect(root.matchesPublicationPublished(wrongPublication, 2), isFalse);
    expect(
      root.confirmPublicationPublished(wrongPublication, 2, desired),
      isFalse,
    );
    expect(publicationNotifications, 0);
    expect(root.isPublicationPublishPending, isTrue);
    expect(
      root.resolvePublicationOpen(previous, desired)!.published[oldRootId],
      isNotNull,
    );
    final oldEpoch = NativePublicationIdentity(
      sessionEpoch: open.identity.sessionEpoch - 1,
      boundaryNodeId: open.identity.boundaryNodeId,
      publicationId: open.identity.publicationId,
      expectedPublishedGeneration: open.identity.expectedPublishedGeneration,
      candidateRootId: open.identity.candidateRootId,
    );
    expect(root.matchesPublicationPublished(oldEpoch, 2), isFalse);
    expect(root.confirmPublicationPublished(oldEpoch, 2, desired), isFalse);
    expect(publicationNotifications, 0);
    expect(root.matchesPublicationPublished(open.identity, 2), isTrue);
    expect(root.confirmPublicationPublished(open.identity, 2, desired), isTrue);
    expect(publicationNotifications, 1);
    expect(root.openPublicationIdentity, isNull);
    expect(root.isPublicationPublishPending, isFalse);
    expect(
      root.confirmPublicationPublished(open.identity, 2, desired),
      isFalse,
    );
    expect(publicationNotifications, 1);
  });

  test(
    'terminal evidence revokes the candidate and leaves a recovery owner',
    () {
      final root = const NativeControlRoot(
        navigationSessionEpoch: 7,
        child: _Group(child: _Leaf()),
      ).createElement();
      root.mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });

      final layout = LayoutOwner();
      root.layoutNode.attach(layout);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final previous = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.acknowledgePendingMutations(snapshot: previous);

      root.update(
        NativeControlRoot(
          navigationSessionEpoch: 7,
          child: _Group(
            child: Navigator(
              onGenerateInitialRoutes: (_, _) => [
                NativePageRoute<void>(builder: (_) => const _Leaf()),
              ],
            ),
          ),
        ),
      );
      root.layoutNode.markNeedsLayout();
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      layout.flushLayout();

      final desired = root.materialiseIncremental(previous);
      final open = root.resolvePublicationOpen(previous, desired)!.open!;
      root.confirmPublicationOpen(open);

      root.requestPublicationStatus();
      root.requestPublicationStatus();
      expect(root.takePendingMutations(), [
        isA<PublicationQueryStatusMutation>().having(
          (query) => query.identity,
          'identity',
          open.identity,
        ),
      ]);
      root.acknowledgePendingMutations();
      root.observePublicationStatus(open.identity, 0);

      expect(root.observePublicationTerminal(open.identity, 0, 6), isTrue);
      expect(root.observePublicationTerminal(open.identity, 0, 6), isFalse);
      expect(root.hasPublicationRecoveryObligation, isTrue);
      expect(root.isPublicationCandidateDrawable, isFalse);
      expect(root.matchesPublicationPublished(open.identity, 0), isFalse);
      expect(
        root
            .resolvePublicationOpen(previous, desired)!
            .published[open.oldRootId],
        isNotNull,
      );

      final stale = NativePublicationIdentity(
        sessionEpoch: 7,
        boundaryNodeId: open.identity.boundaryNodeId,
        publicationId: 2,
        expectedPublishedGeneration: 0,
        candidateRootId: open.identity.candidateRootId,
      );
      expect(root.observePublicationTerminal(stale, 0, 7), isFalse);
      expect(root.hasPublicationRecoveryObligation, isTrue);
    },
  );

  test(
    'a staged Navigator can be superseded without publishing its identity',
    () {
      final root = const NativeControlRoot(
        navigationSessionEpoch: 7,
        child: _Group(child: _Leaf()),
      ).createElement();
      root.mount(null, null);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });

      final layout = LayoutOwner();
      root.layoutNode.attach(layout);
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      final published = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.acknowledgePendingMutations(snapshot: published);

      Navigator candidate(String key) => Navigator(
        key: ValueKey(key),
        onGenerateInitialRoutes: (_, _) {
          final route = NativePageRoute<void>(builder: (_) => const _Leaf());
          route.popped.then<void>((_) {}, onError: (Object _) {});
          return [route];
        },
      );

      void replaceWith(String key) {
        root.update(
          NativeControlRoot(
            navigationSessionEpoch: 7,
            child: _Group(child: candidate(key)),
          ),
        );
        root.layoutNode.markNeedsLayout();
        root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
        layout.flushLayout();
      }

      replaceWith('B');
      final desiredB = root.materialiseIncremental(published);
      final openB = root.resolvePublicationOpen(published, desiredB)!.open!;
      root.confirmPublicationOpen(openB);

      replaceWith('C');
      final desiredC = root.materialiseIncremental(published);
      final held = root.resolvePublicationOpen(published, desiredC)!;
      expect(held.open, isNull);
      expect(held.published, same(published));
      expect(root.isPublicationCandidateTerminal, isTrue);
      expect(root.takePendingMutations(), [
        isA<PublicationAbortMutation>()
            .having((abort) => abort.identity, 'identity', openB.identity)
            .having((abort) => abort.reason, 'reason', 1),
      ]);
      root.acknowledgePendingMutations();

      expect(root.observePublicationTerminal(openB.identity, 0, 6), isTrue);
      final openC = root.resolvePublicationOpen(published, desiredC)!.open!;
      expect(openC.identity.publicationId, openB.identity.publicationId + 1);
      expect(openC.identity.expectedPublishedGeneration, 0);
      expect(openC.oldRootId, openB.oldRootId);
      expect(
        openC.identity.candidateRootId,
        isNot(openB.identity.candidateRootId),
      );
      root.confirmPublicationOpen(openC);

      root.observePublicationDrawable(openB.identity, 1);
      expect(root.openPublicationIdentity, openC.identity);
      expect(root.isPublicationCandidateDrawable, isFalse);
    },
  );

  test('a terminal candidate admits a successor against the held baseline', () {
    final root = const NativeControlRoot(
      navigationSessionEpoch: 7,
      child: _Group(child: _Leaf()),
    ).createElement();
    root.mount(null, null);
    addTearDown(() {
      root.deactivate();
      root.unmount();
    });

    final layout = LayoutOwner();
    root.layoutNode.attach(layout);
    root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
    final published = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.acknowledgePendingMutations(snapshot: published);

    void replaceWith(String key) {
      root.update(
        NativeControlRoot(
          navigationSessionEpoch: 7,
          child: _Group(
            child: Navigator(
              key: ValueKey(key),
              onGenerateInitialRoutes: (_, _) {
                final route = NativePageRoute<void>(
                  builder: (_) => const _Leaf(),
                );
                route.popped.then<void>((_) {}, onError: (Object _) {});
                return [route];
              },
            ),
          ),
        ),
      );
      root.layoutNode.markNeedsLayout();
      root.layoutNode.layout(BoxConstraints.tight(const Size(400, 800)));
      layout.flushLayout();
    }

    replaceWith('B');
    final desiredB = root.materialiseIncremental(published);
    final openB = root.resolvePublicationOpen(published, desiredB)!.open!;
    root.confirmPublicationOpen(openB);

    expect(root.observePublicationTerminal(openB.identity, 0, 7), isTrue);
    expect(root.hasPublicationRecoveryObligation, isTrue);

    replaceWith('C');
    final desiredC = root.materialiseIncremental(published);
    final openC = root.resolvePublicationOpen(published, desiredC)!.open!;
    expect(openC.identity.publicationId, openB.identity.publicationId + 1);
    expect(openC.identity.expectedPublishedGeneration, 0);
    expect(openC.oldRootId, openB.oldRootId);
    expect(
      openC.identity.candidateRootId,
      isNot(openB.identity.candidateRootId),
    );
    expect(root.observePublicationTerminal(openB.identity, 0, 7), isFalse);
  });
}
