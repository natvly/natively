import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/native_control.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

// Internal presentation boundary stand-in: native preparation/metrics are tested
// separately. These tests exercise the real shared element/materializer path.
class _Presentation extends NativeControl {
  const _Presentation({required super.child});
  @override
  NativeViewType get viewType => const NativeViewType('UIView');
  @override
  Map<String, NativeValue> get properties => const {};
  @override
  NativeControlElement createElement() => _PresentationElement(this);
}

class _PresentationElement extends NativeControlElement {
  _PresentationElement(super.widget);
  @override
  bool get isPresentationRoot => true;
}

void dispose(Element element) {
  element.visitChildren(dispose);
  element.deactivate();
  element.unmount();
}

void main() {
  NativeControlRoot configuration(double outer, double inner) =>
      NativeControlRoot(
        child: Container(
          color: const Color(0xff000000),
          child: Padding(
            padding: EdgeInsets.all(outer),
            child: _Presentation(
              child: Padding(
                padding: EdgeInsets.all(inner),
                child: FixedActionLeaf(label: 'Route', onPressed: () {}),
              ),
            ),
          ),
        ),
      );

  test('presentation parent edge is excluded while descendants stay local', () {
    final root = configuration(20, 5).createElement();
    root.mount(null, null);
    addTearDown(() => dispose(root));
    root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
    final tree = root.materialise(root);
    final route = tree.nodes.values.singleWhere(
      (n) => tree.presentationRootIds.contains(n.id),
    );
    final button = tree.nodes.values.singleWhere(
      (n) => n.viewType != const NativeViewType('UIView'),
    );
    expect(tree.presentationRootIds, {route.id});
    expect(route.parentId, isNull);
    expect(route.frame, const Rect.fromLTWH(0, 0, 160, 60));
    expect(button.parentId, route.id);
    expect(button.frame, const Rect.fromLTWH(5, 5, 150, 50));
    expect(
      tree.nodes.values.where((n) => n.children.contains(route.id)),
      isEmpty,
    );
  });

  test(
    'incremental geometry agrees with full materialization and retains identity',
    () {
      final root = configuration(20, 5).createElement();
      root.mount(null, null);
      addTearDown(() => dispose(root));
      final owner = LayoutOwner();
      root.layoutNode.attach(owner);
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
      final before = root.materialiseIncremental(
        const NativeTreeSnapshot.empty(),
      );
      root.update(configuration(10, 7));
      owner.flushLayout();
      final after = root.materialiseIncremental(before);
      expect(after, root.materialise(root));
      expect(after.nodes.keys, before.nodes.keys);
      expect(after.presentationRootIds, before.presentationRootIds);
      expect(
        after[after.presentationRootIds.single]!.frame,
        const Rect.fromLTWH(0, 0, 180, 80),
      );
      expect(root.changeSet.isFullRebuild, isFalse);
    },
  );
  test(
    'multiple presentations share one registry and dispatch through the root',
    () {
      var calls = 0;
      final root = NativeControlRoot(
        child: Column(
          children: [
            SizedBox(
              width: 200,
              height: 40,
              child: _Presentation(
                child: FixedActionLeaf(
                  label: 'First',
                  onPressed: () => calls++,
                ),
              ),
            ),
            SizedBox(
              width: 200,
              height: 60,
              child: _Presentation(
                child: FixedActionLeaf(
                  label: 'Second',
                  onPressed: () => calls += 10,
                ),
              ),
            ),
          ],
        ),
      ).createElement();
      root.mount(null, null);
      addTearDown(() => dispose(root));
      root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
      final tree = root.materialise(root);
      expect(tree.nodeCount, 5);
      expect(tree.rootNode!.children, isEmpty);
      expect(tree.presentationRootIds.length, 2);
      final routes = tree.presentationRootIds.map((id) => tree[id]!).toList();
      expect(routes.map((n) => n.frame.top), [0, 0]);
      expect(routes.map((n) => n.frame.height), [40, 60]);
      for (final route in routes) {
        root.dispatchEvent(
          NativeEventDescriptor(
            nodeId: route.children.single,
            eventType: 'onPressed',
          ),
        );
      }
      expect(calls, 11);
    },
  );
}
