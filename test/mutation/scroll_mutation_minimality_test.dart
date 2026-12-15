// Scroll mutation minimality tests for Natively.
//
// Proves that native scrolling occurs with zero per-frame Dart rebuilds,
// zero Dart layout passes, zero child SET_FRAME mutations, and zero native view recreations.

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import '../../packages/natively_widgets/test/support/fixed_action_leaf.dart';

void _noop() {}

void main() {
  group('Scroll Mutation Minimality', () {
    test(
      'user-driven scroll offset event causes 0 Dart rebuilds, 0 layouts, and 0 SET_FRAME mutations',
      () {
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              controller: controller,
              child: const Column(
                children: [
                  SizedBox(width: 390, height: 100, child: Text('Header')),
                  SizedBox(
                    width: 390,
                    height: 50,
                    child: FixedActionLeaf(
                      label: 'FixedActionLeaf 1',
                      onPressed: _noop,
                    ),
                  ),
                  SizedBox(width: 390, height: 1000),
                  SizedBox(
                    width: 390,
                    height: 50,
                    child: FixedActionLeaf(
                      label: 'FixedActionLeaf 2',
                      onPressed: _noop,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(390, 844)));

        final initialSnapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        final scrollNode = initialSnapshot.nodes.values.firstWhere(
          (n) => n.viewType.value == 'UIScrollView',
        );
        final headerNode = initialSnapshot.nodes.values.firstWhere(
          (n) => n.viewType.value == 'NativeParagraph',
        );

        expect(controller.hasClients, isTrue);
        expect(controller.offset, 0.0);

        // Track listener callbacks
        var listenerCalls = 0;
        controller.addListener(() {
          listenerCalls++;
        });

        // Simulate native user scrolling (e.g. at 60/120 Hz)
        final scrollElement = root
            .findDescendantElement<SingleChildScrollViewElement>()!;
        scrollElement.handleScrollEvent(150.0);

        // 1. Controller offset observed correctly
        expect(controller.offset, 150.0);
        expect(listenerCalls, 1);

        // 2. INVARIANT: 0 Dart layout passes caused by physical scrolling
        expect(engine.layoutOwner!.hasPendingLayout, isFalse);
        expect(root.layoutNode.needsLayout, isFalse);

        // 3. INVARIANT: 0 mutations emitted
        final updatedSnapshot = root.materialiseIncremental(initialSnapshot);
        final batch = engine.differ.diff(
          previous: initialSnapshot,
          next: updatedSnapshot,
        );

        expect(batch.mutations, isEmpty);
        expect(batch.mutations.whereType<SetFrameMutation>(), isEmpty);
        expect(batch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(batch.mutations.whereType<DeleteNodeMutation>(), isEmpty);

        // 4. INVARIANT: Native view identities preserved
        expect(updatedSnapshot.nodes[scrollNode.id], isNotNull);
        expect(updatedSnapshot.nodes[headerNode.id], isNotNull);
      },
    );

    test(
      'programmatic jumpTo emits exactly one ScrollToMutation, 0 child SET_FRAME mutations, 0 recreations',
      () {
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              controller: controller,
              child: const Column(
                children: [
                  SizedBox(width: 390, height: 100, child: Text('Top')),
                  SizedBox(width: 390, height: 1500),
                  SizedBox(
                    width: 390,
                    height: 50,
                    child: FixedActionLeaf(label: 'Bottom', onPressed: _noop),
                  ),
                ],
              ),
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(390, 844)));

        final initialSnapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        final scrollNode = initialSnapshot.nodes.values.firstWhere(
          (n) => n.viewType.value == 'UIScrollView',
        );

        // A controller attachment always queues an explicit native sync,
        // including logical zero. Acknowledge that initial transaction before
        // measuring the later programmatic jump.
        final initialPending = root.stagePendingMutations();
        expect(initialPending.length, 1);
        expect(initialPending.first, isA<ScrollToMutation>());
        expect((initialPending.first as ScrollToMutation).offset, 0.0);
        root.acknowledgePendingMutations();

        // Perform programmatic jumpTo
        controller.jumpTo(300.0);
        expect(controller.offset, 300.0);

        // Flush mutations
        final pending = root.takePendingMutations();
        expect(pending.length, 1);
        expect(pending.first, isA<ScrollToMutation>());

        final scrollTo = pending.first as ScrollToMutation;
        expect(scrollTo.id, scrollNode.id);
        expect(scrollTo.offset, 300.0);
        expect(scrollTo.animated, isFalse);

        // Tree materialisation has zero child frame diffs
        final updatedSnapshot = root.materialiseIncremental(initialSnapshot);
        final diffBatch = engine.differ.diff(
          previous: initialSnapshot,
          next: updatedSnapshot,
        );

        expect(diffBatch.mutations.whereType<SetFrameMutation>(), isEmpty);
        expect(diffBatch.mutations.whereType<CreateNodeMutation>(), isEmpty);
        expect(diffBatch.mutations.whereType<DeleteNodeMutation>(), isEmpty);
      },
    );

    test(
      'no observer produces 0 scroll event registrations in mutation batches',
      () {
        final root = const NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              // No controller attached -> no observer
              child: SizedBox(width: 390, height: 1000),
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(390, 844)));

        final snapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        final batch = engine.differ.diff(
          previous: const NativeTreeSnapshot.empty(),
          next: snapshot,
        );

        final scrollRegistrations = batch.mutations
            .whereType<RegisterEventMutation>()
            .where((m) => m.eventType == 'scroll');
        expect(scrollRegistrations, isEmpty);
      },
    );

    test(
      'passive observer: native scroll event ingress causes 0 rebuilds, 0 layouts, and 0 mutations',
      () {
        final controller = ScrollController();
        var listenerCount = 0;
        controller.addListener(() => listenerCount++);

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              controller: controller,
              child: const SizedBox(width: 390, height: 1000),
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(390, 844)));

        final initialSnapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        final scrollElement = root
            .findDescendantElement<SingleChildScrollViewElement>()!;

        // Simulate 60 events in rapid succession
        for (var i = 0; i < 60; i++) {
          scrollElement.handleScrollEvent((i * 10.0) % 500.0);
        }

        expect(listenerCount, equals(60));
        // Invariant: dirtyQueue has NOT scheduled any work
        expect(engine.dirtyQueue.hasScheduledWork, isFalse);
        // Invariant: layoutOwner has NO pending layouts
        expect(engine.layoutOwner!.hasPendingLayout, isFalse);

        // Materialise diff: zero mutations
        final updatedSnapshot = root.materialiseIncremental(initialSnapshot);
        final diffBatch = engine.differ.diff(
          previous: initialSnapshot,
          next: updatedSnapshot,
        );
        expect(diffBatch.mutations, isEmpty);
      },
    );

    test(
      'animateTo request emits exactly 1 native animation command, 0 Dart rebuilds, 0 layouts, and 0 child SET_FRAME mutations',
      () {
        final controller = ScrollController();

        final root = NativeControlRoot(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SingleChildScrollView(
              controller: controller,
              child: const Column(
                children: [
                  SizedBox(width: 390, height: 100, child: Text('Header')),
                  SizedBox(
                    width: 390,
                    height: 50,
                    child: FixedActionLeaf(
                      label: 'FixedActionLeaf 1',
                      onPressed: _noop,
                    ),
                  ),
                  SizedBox(width: 390, height: 1000),
                  SizedBox(
                    width: 390,
                    height: 50,
                    child: FixedActionLeaf(
                      label: 'FixedActionLeaf 2',
                      onPressed: _noop,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ).createElement();

        final engine = NativelyEngine(layoutOwner: LayoutOwner());
        engine.rootElement = root;
        root.mount(null, null);
        root.layoutNode.attach(engine.layoutOwner!);
        root.layoutNode.layout(BoxConstraints.tight(const Size(390, 844)));

        final initialSnapshot = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );
        // Stage and acknowledge the initial scroll synchronisation before
        // measuring the animateTo command itself.
        root.takePendingMutations();
        root.acknowledgePendingMutations();

        // Issue programmatic animateTo command
        controller.animateTo(
          350.0,
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOut,
        );

        // 1. Exactly 1 pending mutation staged
        final pending = root.stagePendingMutations();
        expect(pending.length, equals(1));
        expect(pending.single, isA<ScrollToMutation>());
        final m = pending.single as ScrollToMutation;
        expect(m.offset, equals(350.0));
        expect(m.animated, isTrue);
        expect(m.duration, equals(const Duration(milliseconds: 400)));
        expect(m.curveId, equals(curveToWireId(Curves.easeInOut)));
        root.acknowledgePendingMutations();

        // 2. INVARIANT: 0 Dart layout passes scheduled
        expect(engine.layoutOwner!.hasPendingLayout, isFalse);
        expect(root.layoutNode.needsLayout, isFalse);

        // 3. INVARIANT: 0 element rebuilds scheduled
        expect(engine.dirtyQueue.hasScheduledWork, isFalse);

        // 4. Materialise diff: animateTo dynamically subscribes to its native
        // completion event, but it must not emit structural mutations.
        final updatedSnapshot = root.materialiseIncremental(initialSnapshot);
        final batch = engine.differ.diff(
          previous: initialSnapshot,
          next: updatedSnapshot,
        );

        final eventRegistrations = batch.mutations
            .whereType<RegisterEventMutation>()
            .toList();
        expect(eventRegistrations, hasLength(1));
        expect(eventRegistrations.single.eventType, 'scrollAnimationEnd');
        expect(
          batch.mutations.where(
            (mutation) => mutation is! RegisterEventMutation,
          ),
          isEmpty,
        );
      },
    );
  });
}

extension on Element {
  T? findDescendantElement<T extends Element>() {
    T? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is T) {
        found = e;
        return;
      }
      e.visitChildren(visit);
    }

    visitChildren(visit);
    return found;
  }
}
