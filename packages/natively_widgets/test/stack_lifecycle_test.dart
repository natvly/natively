// Stack and Positioned lifecycle, reconciliation, and ParentData tests.
//
// Conforms to docs/RECONCILIATION.md and docs/NODE_MODEL.md.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Swap extends StatefulWidget {
  const _Swap(this.ready);
  final void Function(_SwapState) ready;
  @override
  State<_Swap> createState() => _SwapState();
}

class _SwapState extends State<_Swap> {
  int mode = 0;
  @override
  void initState() {
    super.initState();
    widget.ready(this);
  }

  void change(int value) => setState(() => mode = value);

  @override
  Widget build(BuildContext context) => switch (mode) {
    0 => const Text('changing'),
    1 => const Padding(padding: EdgeInsets.all(5), child: Text('changing')),
    _ => const SizedBox(width: 50, height: 50, child: Text('changing')),
  };
}

void main() {
  group('Stack and Positioned Lifecycle & Reconciliation', () {
    test(
      'removing Positioned wrapper restores default StackParentData and marks layout dirty',
      () {
        const childKey = ValueKey('child');
        final root = const NativeControlRoot(
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [
              Positioned(
                left: 20,
                top: 30,
                child: SizedBox(key: childKey, width: 50, height: 40),
              ),
            ],
          ),
        ).createElement();

        final owner = LayoutOwner();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 200)));

        final stackNode =
            (root.layoutNode as SizedBoxLayoutNode).child! as StackLayoutNode;
        final childNode = stackNode.children.first;
        expect((childNode.parentData! as StackParentData).isPositioned, isTrue);
        expect(
          (childNode.parentData! as StackParentData).offset,
          const Offset(20, 30),
        );

        // Update tree: remove Positioned wrapper, keyed child moves to top level
        root.update(
          const NativeControlRoot(
            child: Stack(
              textDirection: TextDirection.ltr,
              children: [SizedBox(key: childKey, width: 50, height: 40)],
            ),
          ),
        );

        final updatedChildNode = stackNode.children.first;
        final pd = updatedChildNode.parentData! as StackParentData;
        expect(pd.isPositioned, isFalse);
        expect(pd.left, isNull);
        expect(pd.top, isNull);
        expect(stackNode.needsLayout, isTrue);

        owner.flushLayout();
        expect(
          pd.offset,
          Offset.zero,
        ); // Default alignment topLeft -> Offset.zero
      },
    );

    test(
      'reconciles and preserves keyed child identity across reordering in Stack',
      () {
        final service = FakeIntrinsicMeasurementService()
          ..setHandler((_) => const MeasurementResult(size: Size(60, 18)));
        final key1 = const ValueKey('k1');
        final key2 = const ValueKey('k2');

        final root = NativeControlRoot(
          measurementService: service,
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [
              Text('First', key: key1),
              Positioned(
                key: key2,
                left: 20,
                top: 20,
                child: const Text('Second'),
              ),
            ],
          ),
        ).createElement();

        final owner = LayoutOwner();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));

        final initialSnapshot = root.materialise(root);
        final text1Id = initialSnapshot.nodes.values
            .firstWhere(
              (n) => n.properties['text'] == const NativeStringValue('First'),
            )
            .id;
        final text2Id = initialSnapshot.nodes.values
            .firstWhere(
              (n) => n.properties['text'] == const NativeStringValue('Second'),
            )
            .id;

        // Reorder children in Stack: [Second, First]
        root.update(
          NativeControlRoot(
            measurementService: service,
            child: Stack(
              textDirection: TextDirection.ltr,
              children: [
                Positioned(
                  key: key2,
                  left: 20,
                  top: 20,
                  child: const Text('Second'),
                ),
                Text('First', key: key1),
              ],
            ),
          ),
        );

        owner.flushLayout();
        root.layoutNode.layout(BoxConstraints.tight(const Size(200, 100)));
        final updatedSnapshot = root.materialise(root);

        // Node IDs must be preserved by key identity
        expect(
          updatedSnapshot.nodes.values
              .firstWhere(
                (n) => n.properties['text'] == const NativeStringValue('First'),
              )
              .id,
          equals(text1Id),
        );
        expect(
          updatedSnapshot.nodes.values
              .firstWhere(
                (n) =>
                    n.properties['text'] == const NativeStringValue('Second'),
              )
              .id,
          equals(text2Id),
        );
      },
    );

    test(
      'descendant rebuild inside Stack preserves host membership and updates parent data',
      () {
        late _SwapState state;
        final service = FakeIntrinsicMeasurementService()
          ..setHandler((_) => const MeasurementResult(size: Size(20, 10)));

        final root = NativeControlRoot(
          measurementService: service,
          child: Stack(
            textDirection: TextDirection.ltr,
            children: [
              Positioned(left: 10, top: 15, child: _Swap((s) => state = s)),
            ],
          ),
        ).createElement();

        final owner = LayoutOwner();
        root.mount(null, null);
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 100)));

        final stackNode =
            (root.layoutNode as SizedBoxLayoutNode).child! as StackLayoutNode;
        expect(stackNode.children, hasLength(1));
        final initialChild = stackNode.children.first;
        expect(
          (initialChild.parentData! as StackParentData).offset,
          const Offset(10, 15),
        );

        // Trigger descendant rebuild changing structure inside Positioned
        state.change(1);
        final element = (root.child! as MultiChildLayoutElement).children.first;
        final component = (element as ParentDataElement).child!;
        component.rebuild();
        owner.flushLayout();

        expect(stackNode.children, hasLength(1));
        expect(
          (stackNode.children.first.parentData! as StackParentData).offset,
          const Offset(10, 15),
        );
        expect(
          (stackNode.children.first.parentData! as StackParentData).left,
          10.0,
        );
        expect(
          (stackNode.children.first.parentData! as StackParentData).top,
          15.0,
        );
      },
    );
  });
}
