// Independent geometry: 50-point rows in a 200-point viewport; full physical
// bounds start 50 points before the logical viewport because of native chrome.
import 'package:natively_engine/natively_engine.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:test/test.dart';

class _Consumer implements MutationConsumer {
  @override
  void consume(MutationBatch batch) {}
}

class _Leaf extends NativeControl {
  const _Leaf();

  @override
  NativeViewType get viewType => const NativeViewType('UIView');

  @override
  Map<String, NativeValue> get properties => const {};
}

class _Row extends StatelessWidget {
  const _Row({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 50, child: _Leaf());
}

class _Page extends StatelessWidget {
  const _Page(this.controller, {this.inColumn = false});

  final ScrollController controller;

  final bool inColumn;

  @override
  Widget build(BuildContext context) => Directionality(
    textDirection: TextDirection.ltr,
    child: SizedBox(
      width: 100,
      height: inColumn ? 250 : 200,
      child: inColumn
          ? Column(
              children: [
                Expanded(child: _List(controller)),
                const SizedBox(height: 50),
              ],
            )
          : _List(controller),
    ),
  );
}

class _List extends StatelessWidget {
  const _List(this.controller);

  final ScrollController controller;

  @override
  Widget build(BuildContext context) => ListView.builder(
    controller: controller,
    itemCount: 100,
    itemExtent: 50,
    cacheExtent: 0,
    itemBuilder: (_, index) => _Row(key: ValueKey(index)),
  );
}

void main() {
  for (final inColumn in [false, true]) {
    test(
      'scoped real layout covers physical bounds and defers listeners (Column: $inColumn)',
      () {
        final controller = ScrollController();
        final root = NativeControlRoot(
          child: _Page(controller, inColumn: inColumn),
        ).createElement();
        final owner = LayoutOwner();
        final engine = NativelyEngine(
          layoutOwner: owner,
          consumer: _Consumer(),
        );
        engine.rootElement = root;
        root.mount(null, null);
        owner.rootNode = root.layoutNode;
        owner.stageRootConstraints(
          BoxConstraints.tightFor(width: 100, height: inColumn ? 250 : 200),
        );
        engine.materializer = DelegateNativeTreeMaterializer(
          root.materialise,
          materialiseIncrementalCallback: (_, previous) {
            final snapshot = root.materialiseIncremental(previous);
            return NativeMaterializationResult(
              snapshot: snapshot,
              onCommitSuccess: () =>
                  root.acknowledgePendingMutations(snapshot: snapshot),
            );
          },
        );
        engine.flush();
        addTearDown(() {
          root.deactivate();
          root.unmount();
        });
        final before = engine.committedSnapshot;
        final scroll = before.nodes.values.singleWhere(
          (node) => node.viewType == const NativeViewType('UIScrollView'),
        );
        final viewport = root.nativeControl(scroll.id) as LazyScrollViewElement;
        var listenerCalls = 0;
        controller.addListener(() => listenerCalls++);
        expect(viewport.acceptsVisibleRange(150, 100, 200, 100, 300), isTrue);
        final retained = scroll.children[2];
        expect(before[retained]!.frame, const Rect.fromLTWH(0, 100, 100, 50));
        // Ordinary scroll events may precede the synchronous request in the same
        // native animation. They must dirty only the constraint-sized viewport.
        viewport.handleScrollEvent(1);
        listenerCalls = 0;
        expect(owner.workIsConfinedTo(viewport.layoutNode), isTrue);
        expect(viewport.layoutNode.size, const Size(100, 200));
        final result = engine.prepareVisibleRange(
          scope: viewport,
          layoutScope: viewport.layoutNode,
          nativeScope: scroll.id,
          prepare: () => viewport.prepareVisibleRange(150, 100, 300),
          isReady: () => viewport.visibleRangeIsReady(150, 100, 300),
          materialise: (previous) {
            final snapshot = root.materialiseIncremental(previous);
            return NativeMaterializationResult(
              snapshot: snapshot,
              onCommitSuccess: () =>
                  root.acknowledgePendingMutations(snapshot: snapshot),
            );
          },
          onError: (error, stack) => Error.throwWithStackTrace(error, stack),
        );
        viewport.finishVisibleRange();
        expect(result, RangePreparationResult.complete);
        expect(listenerCalls, 0);
        final next = engine.committedSnapshot;
        final frames = next[scroll.id]!.children
            .map((id) => next[id]!.frame)
            .toList();
        for (final y in [100.0, 150.0, 200.0, 250.0]) {
          expect(frames, contains(Rect.fromLTWH(0, y, 100, 50)));
        }
        expect(next[retained]!.frame, before[retained]!.frame);
        expect(next[scroll.id]!.children, contains(retained));
        viewport.handleScrollEvent(150);
        expect(listenerCalls, 1);
        expect(controller.offset, 150);
        expect(viewport.acceptsVisibleRange(150, 99, 200, 100, 300), isFalse);
      },
    );
  }
}
