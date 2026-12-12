// ADR-0026 lazy-viewport entry amendment (accepted 2026-10-18).
//
// Fixture geometry is reasoned independently: a 200-unit viewport with zero
// cache extent shows four 50-unit rows. Removing one 50-unit child from the
// third item shifts later rows up by 50, so exactly one further row enters.
import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:test/test.dart';

class _Leaf extends NativeControl {
  const _Leaf({this.navigation = false});

  final bool navigation;

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};

  @override
  Map<String, Function> get callbacks =>
      navigation ? {'navigation': () {}} : const {};
}

class _Row extends StatelessWidget {
  const _Row({super.key, this.navigation = false});

  final bool navigation;

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 100, height: 50, child: _Leaf(navigation: navigation));
}

class _Page extends StatelessWidget {
  const _Page({required this.remove, this.navigationEntry = false});

  final bool remove;
  final bool navigationEntry;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: ListView(
      cacheExtent: 0,
      children: [
        const _Row(key: ValueKey('a0')),
        const _Row(key: ValueKey('a1')),
        Column(
          key: const ValueKey('item'),
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!remove) const _Row(key: ValueKey('removed')),
            const _Row(key: ValueKey('retained')),
          ],
        ),
        _Row(key: const ValueKey('b0'), navigation: navigationEntry),
        const _Row(key: ValueKey('b1')),
        const _Row(key: ValueKey('b2')),
      ],
    ),
  );
}

class _Harness {
  _Harness({bool navigationEntry = false})
    : _navigationEntry = navigationEntry,
      root = NativeControlRoot(
        navigationSessionEpoch: 33,
        child: _Page(remove: false, navigationEntry: navigationEntry),
      ).createElement() {
    root.mount(null, null);
    root.layoutNode.attach(layout);
    root.layoutNode.layout(constraints);
    before = root.materialiseIncremental(const NativeTreeSnapshot.empty());
    root.acknowledgePendingMutations(snapshot: before);
  }

  static const constraints = BoxConstraints.tightFor(width: 100, height: 200);

  final bool _navigationEntry;
  final NativeControlRootElement root;
  final LayoutOwner layout = LayoutOwner();
  late final NativeTreeSnapshot before;

  NativeNode get boundary => before.nodes.values.singleWhere(
    (node) => node.viewType == const NativeViewType('UIScrollView'),
  );

  NativeTreeSnapshot remove() {
    root.update(
      NativeControlRoot(
        navigationSessionEpoch: 33,
        child: _Page(remove: true, navigationEntry: _navigationEntry),
      ),
    );
    root.layoutNode.markNeedsLayout();
    root.layoutNode.layout(constraints);
    layout.flushLayout();
    return root.materialiseIncremental(before);
  }

  void dispose() {
    root.deactivate();
    root.unmount();
  }
}

void main() {
  test('removal publishes the revealed lazy entry in the same handoff', () {
    final harness = _Harness();
    addTearDown(harness.dispose);
    final before = harness.before;
    final boundary = harness.boundary;
    expect(boundary.children, hasLength(4));
    final [a0, a1, removedId, retainedId] = boundary.children;

    final desired = harness.remove();
    final root = harness.root;
    final entryId = desired[boundary.id]!.children.last;
    expect(before.contains(entryId), isFalse);
    expect(desired[boundary.id]!.children, [a0, a1, retainedId, entryId]);
    expect(desired[entryId]!.frame, const Rect.fromLTWH(0, 150, 100, 50));

    final resolved = root.resolvePublicationBoundaries(before, desired)!;
    final open = resolved.opens.single;
    expect(open.identity.boundaryNodeId, boundary.id);
    expect(open.identity.candidateRootId.value, 0);
    expect(open.oldRootId, removedId);
    root.confirmPublicationOpen(open);

    // Held projection: no entry, retained geometry and order unchanged.
    final held = root.resolvePublicationBoundaries(before, desired)!;
    expect(held.published.contains(entryId), isFalse);
    expect(held.excludedIds, contains(entryId));
    expect(held.published[boundary.id]!.children, boundary.children);
    expect(held.published[retainedId]!.frame, before[retainedId]!.frame);
    expect(held.candidates.single.candidateIds, isEmpty);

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
    final target = root.publicationScopedSnapshot(
      open.identity,
      before,
      desired,
    );
    expect(target[boundary.id]!.children, [a0, a1, retainedId, entryId]);
    expect(target[retainedId]!.frame, const Rect.fromLTWH(0, 100, 100, 50));
    expect(target[entryId], desired[entryId]);
    expect(target[removedId], isNull);

    final diff = const NativeDiffer().diff(previous: before, next: target);
    expect(diff.mutations.whereType<CreateNodeMutation>().map((m) => m.id), [
      entryId,
    ]);
    expect(
      diff.mutations.whereType<InsertChildMutation>().map(
        (m) => (m.parentId, m.childId, m.index),
      ),
      [(boundary.id, entryId, 3)],
    );
    expect(diff.mutations.whereType<DeleteNodeMutation>().map((m) => m.id), [
      removedId,
    ]);
    expect(diff.mutations.whereType<MoveChildMutation>(), isEmpty);

    // Exact PUBLISHED promotes the frozen entry with the scoped baseline.
    root.confirmPublicationPublishSubmitted(open.identity, 1);
    final entries = root.publicationEntryNodes(open.identity);
    expect(entries.roots, [entryId]);
    final promoted = root.publicationScopedSnapshotFromProjection(
      open.identity,
      before,
      targetBoundary: target[boundary.id]!,
      candidateNodes: const {},
      candidatePresentationRoots: const {},
      coupledNodes: root.publicationCoupledNodes(open.identity),
      entries: entries,
    );
    expect(promoted, target);
    expect(
      root.confirmPublicationPublished(open.identity, 1, promoted),
      isTrue,
    );
  });

  test('an entry containing a navigation owner fails explicitly', () {
    final harness = _Harness(navigationEntry: true);
    addTearDown(harness.dispose);
    final desired = harness.remove();
    expect(
      () => harness.root.resolvePublicationBoundaries(harness.before, desired),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('not ordinary current lazy content'),
        ),
      ),
    );
  });

  test('retained exits, reorders and interleaved entries fail explicitly', () {
    final harness = _Harness();
    addTearDown(harness.dispose);
    final before = harness.before;
    final boundaryId = harness.boundary.id;
    final desired = harness.remove();
    final [a0, a1, retainedId, entryId] = desired[boundaryId]!.children;

    NativeTreeSnapshot withChildren(List<NativeNodeId> children) =>
        desired.update(
          upsertNodes: [desired[boundaryId]!.copyWith(children: children)],
        );

    for (final children in [
      [a1, retainedId, entryId], // retained exit
      [a1, a0, retainedId, entryId], // reorder
      [a0, entryId, a1, retainedId], // interleaved entry
      [entryId, a0, a1, retainedId], // leading entry
    ]) {
      expect(
        () => harness.root.resolvePublicationBoundaries(
          before,
          withChildren(children),
        ),
        throwsStateError,
        reason: '$children',
      );
    }
  });

  test('a new child under a non-lazy boundary still fails explicitly', () {
    final root = const NativeControlRoot(
      navigationSessionEpoch: 33,
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _Row(key: ValueKey('removed')),
              _Row(key: ValueKey('retained')),
            ],
          ),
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
    const constraints = BoxConstraints.tightFor(width: 100, height: 200);
    root.layoutNode.layout(constraints);
    final before = root.materialiseIncremental(
      const NativeTreeSnapshot.empty(),
    );
    root.acknowledgePendingMutations(snapshot: before);

    root.update(
      const NativeControlRoot(
        navigationSessionEpoch: 33,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [_Row(key: ValueKey('retained'))],
            ),
          ),
        ),
      ),
    );
    root.layoutNode.markNeedsLayout();
    root.layoutNode.layout(constraints);
    layout.flushLayout();
    final desired = root.materialiseIncremental(before);
    final boundary = desired.nodes.values.singleWhere(
      (node) => node.viewType == const NativeViewType('UIScrollView'),
    );
    const fabricated = NativeNodeId(9000);
    final withEntry = desired.update(
      upsertNodes: [
        boundary.copyWith(children: [...boundary.children, fabricated]),
        NativeNode(
          id: fabricated,
          viewType: const NativeViewType('UIView'),
          parentId: boundary.id,
          frame: const Rect.fromLTWH(0, 50, 100, 50),
        ),
      ],
    );
    expect(root.resolvePublicationBoundaries(before, desired), isNotNull);
    expect(
      () => root.resolvePublicationBoundaries(before, withEntry),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          contains('changed retained native structure'),
        ),
      ),
    );
  });
}
