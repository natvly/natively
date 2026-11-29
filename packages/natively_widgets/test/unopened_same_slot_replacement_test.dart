import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:natively_widgets/src/presentation_root.dart';
import 'package:test/test.dart';

class _View extends NativeControl {
  const _View({super.key, super.child});

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

class _SlotHarness {
  _SlotHarness({bool refill = true}) {
    root = configuration(const _View(child: _View())).createElement();
    root.mount(null, null);
    root.layoutNode.attach(layout);
    before = materialise(const NativeTreeSnapshot.empty());
    root.acknowledgePendingMutations(snapshot: before);
    root.update(configuration(null));
    if (refill) root.update(configuration(const _View(child: _View())));
    desired = materialise(before);
  }

  final layout = LayoutOwner();
  late final NativeControlRootElement root;
  late final NativeTreeSnapshot before;
  late final NativeTreeSnapshot desired;

  NativeControlRoot configuration(Widget? child) => NativeControlRoot(
    navigationSessionEpoch: 71,
    child: _View(child: SizedBox.expand(child: child)),
  );

  NativeTreeSnapshot materialise(NativeTreeSnapshot baseline) {
    root.layoutNode.markNeedsLayout();
    root.layoutNode.layout(
      const BoxConstraints.tightFor(width: 200, height: 300),
    );
    layout.flushLayout();
    return root.materialiseIncremental(baseline);
  }

  void dispose() {
    root.deactivate();
    root.unmount();
  }
}

void main() {
  test(
    'ordinary same-slot refill uses one existing replacement and exact proof',
    () {
      final h = _SlotHarness();
      addTearDown(h.dispose);
      final resolved = h.root.resolvePublicationBoundaries(
        h.before,
        h.desired,
      )!;
      final open = resolved.opens.single;
      final old = open.oldRootId;
      final fresh = open.identity.candidateRootId;
      expect(old.value, greaterThan(0));
      expect(fresh.value, greaterThan(0));
      expect(h.before.contains(fresh), isFalse);
      expect(h.desired.contains(old), isFalse);
      expect(open.additionalExitRootIds, isEmpty);
      expect(resolved.published[old], h.before[old]);
      h.root.confirmPublicationOpen(open);
      final candidate = h.root.publicationCandidateSnapshot(
        h.desired,
        h.root
            .resolvePublicationBoundaries(h.before, h.desired)!
            .candidates
            .single
            .candidateIds,
      );
      final stage = PublicationStageMutation(
        identity: open.identity,
        stageRevision: 1,
        requiredPresentations: const [],
        mutations: const [],
      );
      h.root.confirmPublicationStage(stage, candidate);
      h.root.observePublicationDrawable(open.identity, 1);
      final target = h.root.publicationScopedSnapshot(
        open.identity,
        h.before,
        h.desired,
      );
      h.root.confirmPublicationPublishSubmitted(open.identity, 1);
      expect(
        h.root.confirmPublicationPublished(open.identity, 2, target),
        isFalse,
      );
      expect(
        h.root
            .resolvePublicationBoundaries(h.before, h.desired)!
            .published
            .contains(old),
        isTrue,
      );
      expect(
        h.root.confirmPublicationPublished(open.identity, 1, target),
        isTrue,
      );
      expect(target.contains(old), isFalse);
      expect(target.contains(fresh), isTrue);
      expect(
        h.root.confirmPublicationPublished(open.identity, 1, target),
        isFalse,
      );
    },
  );

  test('ordinary refill after cleanup OPEN remains rejected', () {
    final h = _SlotHarness(refill: false);
    addTearDown(h.dispose);
    final cleanup = h.root.resolvePublicationBoundaries(h.before, h.desired)!;
    final open = cleanup.opens.single;
    expect(open.identity.candidateRootId.value, 0);
    h.root.confirmPublicationOpen(open);

    h.root.update(h.configuration(const _View(child: _View())));
    final reopened = h.materialise(h.before);
    expect(
      () => h.root.resolvePublicationBoundaries(h.before, reopened),
      throwsStateError,
    );
    expect(h.root.openPublicationIdentity, open.identity);
  });

  test('an unmeasured presentation root is not a layout-only refill', () {
    final h = _SlotHarness(refill: false);
    addTearDown(h.dispose);
    h.root.update(
      h.configuration(
        Align(
          alignment: Alignment.topLeft,

          child: NativePresentationRoot(
            key: const ValueKey('presentation'),
            environment: null,
            textDirection: TextDirection.ltr,
            content: null,
          ),
        ),
      ),
    );
    final desired = h.materialise(h.before);
    expect(
      () => h.root.resolvePublicationBoundaries(h.before, desired),
      throwsA(
        isA<StateError>().having(
          (error) => h.root.takeRefillFailureDiagnostic(error)?.context,
          'publication diagnostic',
          contains('Expected one native root in the refill branch; found 0.'),
        ),
      ),
    );
    expect(h.root.openPublicationIdentity, isNull);
  });

  for (final corruption in [
    'boundary frame',
    'boundary properties',
    'foreign entry',
    'stale candidate',
    'reparent',
  ]) {
    test('same-slot normalization rejects $corruption before OPEN', () {
      final h = _SlotHarness();
      addTearDown(h.dispose);
      final boundary = h.before[h.before.rootNode!.children.single]!;
      final candidate = h.desired[boundary.id]!.children.single;
      var invalid = h.desired;
      switch (corruption) {
        case 'boundary frame':
          invalid = invalid.update(
            upsertNodes: [
              invalid[boundary.id]!.copyWith(
                frame: const Rect.fromLTWH(0, 0, 199, 300),
              ),
            ],
          );
        case 'boundary properties':
          invalid = invalid.update(
            upsertNodes: [
              invalid[boundary.id]!.copyWith(
                properties: {'opacity': const NativeValue.double(0.5)},
              ),
            ],
          );
        case 'foreign entry':
          final foreign = const NativeNodeId(999999);
          final root = invalid.rootNode!;
          invalid = invalid.update(
            upsertNodes: [
              NativeNode(
                id: foreign,
                parentId: root.id,
                viewType: const NativeViewType('UIView'),
              ),
              root.copyWith(children: [...root.children, foreign]),
            ],
          );
        case 'stale candidate':
          final old = h.before[boundary.children.single]!;
          final root = invalid.rootNode!;
          invalid = invalid.update(
            upsertNodes: [
              old.copyWith(parentId: root.id, children: const []),
              root.copyWith(children: [...root.children, old.id]),
            ],
          );
        case 'reparent':
          final root = invalid.rootNode!;
          invalid = invalid.update(
            upsertNodes: [
              invalid[candidate]!.copyWith(parentId: root.id),
              invalid[boundary.id]!.copyWith(children: const []),
              root.copyWith(children: [...root.children, candidate]),
            ],
          );
      }
      expect(
        () => h.root.resolvePublicationBoundaries(h.before, invalid),
        throwsStateError,
      );
      expect(h.root.openPublicationIdentity, isNull);
      // A rejected proof did not alter admission or the published projection.
      expect(
        h.root.resolvePublicationBoundaries(h.before, h.desired)!.opens,
        hasLength(1),
      );
      expect(h.before.contains(boundary.children.single), isTrue);
    });
  }

  test(
    'aborted normalized candidate stays unpublished and cannot accept stale proof',
    () {
      final h = _SlotHarness();
      addTearDown(h.dispose);
      final admission = h.root.resolvePublicationBoundaries(
        h.before,
        h.desired,
      )!;
      final open = admission.opens.single;
      h.root.confirmPublicationOpen(open);
      final candidate = h.root.publicationCandidateSnapshot(
        h.desired,
        h.root
            .resolvePublicationBoundaries(h.before, h.desired)!
            .candidates
            .single
            .candidateIds,
      );
      h.root.confirmPublicationStage(
        PublicationStageMutation(
          identity: open.identity,
          stageRevision: 1,
          requiredPresentations: const [],
          mutations: const [],
        ),
        candidate,
      );
      expect(h.root.observePublicationTerminal(open.identity, 1, 5), isTrue);
      expect(h.root.observePublicationTerminal(open.identity, 1, 5), isFalse);
      expect(
        h.root.confirmPublicationPublished(open.identity, 1, h.desired),
        isFalse,
      );
      expect(h.root.hasPublicationRecoveryObligation, isTrue);
      final held = h.root
          .resolvePublicationBoundaries(h.before, h.desired)!
          .published;
      expect(held.contains(open.oldRootId), isTrue);
      expect(held.contains(open.identity.candidateRootId), isFalse);
    },
  );

  test('a removal already OPEN cannot be normalized by a later refill', () {
    final h = _SlotHarness(refill: false);
    addTearDown(h.dispose);
    final removal = h.root
        .resolvePublicationBoundaries(h.before, h.desired)!
        .opens
        .single;
    expect(removal.identity.candidateRootId.value, 0);
    h.root.confirmPublicationOpen(removal);
    h.root.update(h.configuration(const _View(child: _View())));
    final refilled = h.materialise(h.before);
    expect(
      () => h.root.resolvePublicationBoundaries(h.before, refilled),
      throwsStateError,
    );
    expect(h.root.openPublicationIdentity, removal.identity);
  });

  test(
    'terminal normalized replacement can recover against the held baseline',
    () {
      final h = _SlotHarness();
      addTearDown(h.dispose);
      final first = h.root
          .resolvePublicationBoundaries(h.before, h.desired)!
          .opens
          .single;
      h.root.confirmPublicationOpen(first);
      expect(h.root.observePublicationTerminal(first.identity, 0, 7), isTrue);
      // Recovery uses the same approved removal/refill operation, not a new
      // admission for arbitrary incompatible ordinary-widget replacement.
      h.root.update(h.configuration(null));
      h.root.update(
        h.configuration(const _View(key: ValueKey('recovery'), child: _View())),
      );
      final desired = h.materialise(h.before);
      final recovery = h.root
          .resolvePublicationBoundaries(h.before, desired)!
          .opens
          .single;
      expect(recovery.oldRootId, first.oldRootId);
      expect(recovery.identity.expectedPublishedGeneration, 0);
      expect(
        recovery.identity.candidateRootId,
        isNot(first.identity.candidateRootId),
      );
      expect(recovery.identity.publicationId, first.identity.publicationId + 1);
      expect(h.root.observePublicationTerminal(first.identity, 0, 7), isFalse);
    },
  );
}
