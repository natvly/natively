import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:test/test.dart';

class _View extends NativeControl {
  const _View({super.key, super.child});

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

class _Results extends StatelessWidget {
  const _Results({required this.loading});

  final bool loading;

  @override
  Widget build(BuildContext context) => _View(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 20, child: _View(key: ValueKey('query'))),
        const SizedBox(height: 20, child: _View(key: ValueKey('submission'))),
        if (loading) const SizedBox(height: 20, child: _View()),
        Expanded(
          child: ListView(
            children: [
              if (loading)
                const SizedBox(
                  key: ValueKey('old'),
                  width: 200,
                  height: 40,
                  child: _View(),
                ),
              const SizedBox(
                key: ValueKey('kept'),
                width: 200,
                height: 40,
                child: _View(),
              ),
              if (!loading)
                const SizedBox(
                  key: ValueKey('new'),
                  width: 200,
                  height: 40,
                  child: _View(),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Harness {
  _Harness() {
    root.mount(null, null);
    root.layoutNode.attach(layout);
    before = materialise(const NativeTreeSnapshot.empty());
    root.acknowledgePendingMutations(snapshot: before);
    root.update(
      const NativeControlRoot(
        navigationSessionEpoch: 71,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: _Results(loading: false),
        ),
      ),
    );
    desired = materialise(before);
  }

  final root = const NativeControlRoot(
    navigationSessionEpoch: 71,
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: _Results(loading: true),
    ),
  ).createElement();
  final layout = LayoutOwner();
  late final NativeTreeSnapshot before;
  late final NativeTreeSnapshot desired;

  NativeNode get scroll => before.nodes.values.singleWhere(
    (node) => node.viewType.value == 'UIScrollView',
  );

  NativeTreeSnapshot materialise(NativeTreeSnapshot previous) {
    root.layoutNode.markNeedsLayout();
    root.layoutNode.layout(
      const BoxConstraints.tightFor(width: 200, height: 300),
    );
    layout.flushLayout();
    return root.materialiseIncremental(previous);
  }

  void dispose() {
    root.deactivate();
    root.unmount();
  }
}

void main() {
  test('Column suffix shift stays a coupled removal, not a fresh refill', () {
    final h = _Harness();
    addTearDown(h.dispose);
    final scroll = h.scroll;
    final survivor = scroll.children.last;
    final fresh = h.desired[scroll.id]!.children.last;
    final resolved = h.root.resolvePublicationBoundaries(h.before, h.desired)!;
    final open = resolved.opens.single;

    // Two 20-unit headers remain. Removing the 20-unit loading label moves
    // the same scroll view from y=60 to y=40 and increases its height by 20.
    expect(h.before[scroll.id]!.frame, const Rect.fromLTWH(0, 60, 200, 240));
    expect(h.desired[scroll.id]!.frame, const Rect.fromLTWH(0, 40, 200, 260));
    expect(open.identity.candidateRootId.value, 0);
    expect(open.additionalExitRootIds, [scroll.children.first]);
    h.root.confirmPublicationOpen(open);
    final held = h.root.resolvePublicationBoundaries(h.before, h.desired)!;
    expect(held.published, h.before);
    expect(held.excludedIds, contains(fresh));
    h.root.confirmPublicationStage(
      PublicationStageMutation(
        identity: open.identity,
        stageRevision: 1,
        requiredPresentations: const [],
        mutations: const [],
      ),
      const NativeTreeSnapshot.empty(),
    );
    h.root.observePublicationDrawable(open.identity, 1);
    final target = h.root.publicationScopedSnapshot(
      open.identity,
      h.before,
      h.desired,
    );
    expect(target[scroll.id]!.children, [survivor, fresh]);
    expect(target[survivor]!.parentId, scroll.id);
    h.root.confirmPublicationPublishSubmitted(open.identity, 1);
    expect(
      h.root.confirmPublicationPublished(open.identity, 2, target),
      isFalse,
    );
    expect(
      h.root.confirmPublicationPublished(open.identity, 1, target),
      isTrue,
    );
    expect(
      h.root.confirmPublicationPublished(open.identity, 1, target),
      isFalse,
    );
  });

  for (final corruption in ['retained reorder', 'retained reparent']) {
    test('retained slot classification does not admit $corruption', () {
      final h = _Harness();
      addTearDown(h.dispose);
      final boundary = h.desired[h.scroll.parentId!]!;
      final invalid = corruption == 'retained reorder'
          ? h.desired.update(
              upsertNodes: [
                boundary.copyWith(
                  children: boundary.children.reversed.toList(),
                ),
              ],
            )
          : h.desired.update(
              upsertNodes: [
                h.desired[h.scroll.id]!.copyWith(parentId: h.desired.rootId),
                boundary.copyWith(
                  children: boundary.children
                      .where((id) => id != h.scroll.id)
                      .toList(),
                ),
                h.desired.rootNode!.copyWith(
                  children: [...h.desired.rootNode!.children, h.scroll.id],
                ),
              ],
            );
      expect(
        () => h.root.resolvePublicationBoundaries(h.before, invalid),
        throwsStateError,
      );
      expect(h.root.openPublicationIdentity, isNull);
      expect(
        h.root.resolvePublicationBoundaries(h.before, h.desired)!.opens,
        hasLength(1),
      );
    });
  }

  test(
    'aborted Column update holds the old tree and rejects late PUBLISHED',
    () {
      final h = _Harness();
      addTearDown(h.dispose);
      final open = h.root
          .resolvePublicationBoundaries(h.before, h.desired)!
          .opens
          .single;
      h.root.confirmPublicationOpen(open);
      h.root.confirmPublicationStage(
        PublicationStageMutation(
          identity: open.identity,
          stageRevision: 1,
          requiredPresentations: const [],
          mutations: const [],
        ),
        const NativeTreeSnapshot.empty(),
      );
      expect(h.root.observePublicationTerminal(open.identity, 1, 5), isTrue);
      expect(
        h.root.confirmPublicationPublished(open.identity, 1, h.desired),
        isFalse,
      );
      expect(h.root.hasPublicationRecoveryObligation, isTrue);
      expect(
        h.root.resolvePublicationBoundaries(h.before, h.desired)!.published,
        h.before,
      );
    },
  );
}
