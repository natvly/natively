import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:test/test.dart';

class _View extends NativeControl {
  const _View({super.child});

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

NativeControlRoot _rootWidget({
  required bool showChild,
  required bool Function() canRequest,
  required bool supportsGuard,
}) {
  return NativeControlRoot(
    navigationSessionEpoch: 7,
    supportsDetachedOrdinaryRemoval: supportsGuard,

    child: NavigationActivity(
      active: !canRequest(),
      canRequestDetachedOrdinaryRemoval: canRequest,

      child: _View(
        child: Column(
          children: [
            if (showChild)
              const SizedBox(
                key: ValueKey('remove'),
                width: 120,
                height: 20,

                child: _View(),
              ),

            const SizedBox(
              key: ValueKey('retain'),
              width: 120,
              height: 20,

              child: _View(),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  for (final (supportsGuard, initiallyEligible, alreadyOpen) in [
    (true, true, false),
    (true, false, false),
    (false, true, false),
    (true, false, true),
  ]) {
    test('removal guard with support=$supportsGuard, '
        'request=$initiallyEligible, alreadyOpen=$alreadyOpen', () {
      var eligible = initiallyEligible;
      final root = _rootWidget(
        showChild: true,
        canRequest: () => eligible,
        supportsGuard: supportsGuard,
      ).createElement()..mount(null, null);
      final layout = LayoutOwner();
      root.layoutNode.attach(layout);
      addTearDown(() {
        root.deactivate();
        root.unmount();
      });

      void performLayout() {
        root.layoutNode.layout(
          const BoxConstraints.tightFor(width: 200, height: 300),
        );
        layout.flushLayout();
      }

      performLayout();
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.acknowledgePendingMutations(snapshot: before);

      root.update(
        _rootWidget(
          showChild: false,
          canRequest: () => eligible,
          supportsGuard: supportsGuard,
        ),
      );
      performLayout();
      final after = root.materialiseIncremental(before);
      final oldRoot = before.nodes.keys
          .where((id) => !after.contains(id))
          .single;
      final removal = root.resolvePublicationBoundaries(before, after)!;

      if (!(supportsGuard && eligible)) {
        expect(removal.detachedRemovalRoot, isNull);
        expect(removal.opens.single.oldRootId, oldRoot);
        expect(removal.published, same(before));
        if (alreadyOpen) {
          root.confirmPublicationOpen(removal.opens.single);
          eligible = true;

          final held = root.resolvePublicationBoundaries(before, after)!;
          expect(held.detachedRemovalRoot, isNull);
          expect(held.published[oldRoot], before[oldRoot]);
          expect(
            held.candidates.single.identity,
            removal.opens.single.identity,
          );
        }
        return;
      }

      expect(removal.opens, isEmpty);
      expect(removal.detachedRemovalRoot, oldRoot);
      expect(removal.published, same(after));
      expect(root.hasCommittedNativeNode(oldRoot), isTrue);

      root.rollbackPendingMutations();
      expect(
        root.resolvePublicationBoundaries(before, after)!.detachedRemovalRoot,
        oldRoot,
      );

      root.confirmDetachedOrdinaryRemoval(oldRoot);
      root.acknowledgePendingMutations(snapshot: after);
      expect(root.resolvePublicationBoundaries(after, after), isNull);
      expect(root.hasCommittedNativeNode(oldRoot), isFalse);
    });
  }
}
