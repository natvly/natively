import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _CounterWidget extends StatefulWidget {
  const _CounterWidget({required this.onReady});
  final void Function(_CounterWidgetState) onReady;

  @override
  State<_CounterWidget> createState() => _CounterWidgetState();
}

class _CounterWidgetState extends State<_CounterWidget> {
  int count = 0;

  @override
  void initState() {
    super.initState();
    widget.onReady(this);
  }

  void increment() => setState(() => count++);

  @override
  Widget build(BuildContext context) =>
      SizedBox(width: 40, height: 20, child: Text('Count: $count'));
}

void main() {
  group('Container Lifecycle & Reconciliation', () {
    test(
      'Updating Container decoration preserves DecoratedBox NativeNodeId and Element identity',
      () {
        final root = NativeControlRoot(
          child: Container(
            decoration: const BoxDecoration(color: Color(0xFFFF0000)),
            child: const SizedBox(width: 50, height: 50),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(const BoxConstraints());

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        expect(snapshot1.nodeCount, 2);
        final decoNode1 = snapshot1[const NativeNodeId(1)]!;
        expect(
          (decoNode1.properties['backgroundColor'] as NativeColorValue).argb,
          const Color(0xFFFF0000).value,
        );

        // Update with new color and border
        root.update(
          NativeControlRoot(
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF00FF00),
                border: Border.all(color: const Color(0xFF000000), width: 3.0),
              ),
              child: const SizedBox(width: 50, height: 50),
            ),
          ),
        );
        owner.flushLayout();

        final snapshot2 = root.materialiseIncremental(snapshot1);
        expect(snapshot2.nodeCount, 2);
        final decoNode2 = snapshot2[const NativeNodeId(1)]!;
        // Node ID preserved (1)
        expect(decoNode2.id, const NativeNodeId(1));
        expect(
          (decoNode2.properties['backgroundColor'] as NativeColorValue).argb,
          const Color(0xFF00FF00).value,
        );
        expect(
          (decoNode2.properties['borderWidth'] as NativeDoubleValue).value,
          3.0,
        );
      },
    );

    test(
      'Stateful child inside Container retains State when Container properties change',
      () {
        late _CounterWidgetState counterState;
        final root = NativeControlRoot(
          child: Container(
            padding: const EdgeInsets.all(5),
            color: const Color(0xFF111111),
            child: _CounterWidget(onReady: (state) => counterState = state),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(const BoxConstraints());

        counterState.increment();
        expect(counterState.count, 1);

        // Rebuild with different Container padding and color
        root.update(
          NativeControlRoot(
            child: Container(
              padding: const EdgeInsets.all(15),
              color: const Color(0xFF222222),
              child: _CounterWidget(onReady: (state) => counterState = state),
            ),
          ),
        );
        owner.flushLayout();

        // State is preserved
        expect(counterState.count, 1);
        counterState.increment();
        expect(counterState.count, 2);
      },
    );

    test(
      'Switching between Container color and decoration preserves NativeNode identity',
      () {
        final root = NativeControlRoot(
          child: Container(
            color: const Color(0xFFAABBCC),
            child: const SizedBox(width: 30, height: 30),
          ),
        ).createElement();

        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(const BoxConstraints());

        final snapshot1 = root.materialiseIncremental(
          const NativeTreeSnapshot.empty(),
        );

        final node1 = snapshot1[const NativeNodeId(1)]!;
        expect(node1.id, const NativeNodeId(1));

        root.update(
          NativeControlRoot(
            child: Container(
              decoration: const BoxDecoration(color: Color(0xFFDDEEFF)),
              child: const SizedBox(width: 30, height: 30),
            ),
          ),
        );
        owner.flushLayout();

        final snapshot2 = root.materialiseIncremental(snapshot1);
        final node2 = snapshot2[const NativeNodeId(1)]!;
        expect(node2.id, const NativeNodeId(1));
        expect(
          (node2.properties['backgroundColor'] as NativeColorValue).argb,
          const Color(0xFFDDEEFF).value,
        );
      },
    );
  });
}
