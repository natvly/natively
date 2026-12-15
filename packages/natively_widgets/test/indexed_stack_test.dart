import 'package:natively_framework/natively_framework.dart';
import 'package:natively_framework/src/scheduler.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

import 'support/fixed_action_leaf.dart';

void main() {
  test('inactive non-positioned children size the stack at a null index', () {
    final fixture = _Fixture(
      const IndexedStack(
        alignment: Alignment.bottomRight,
        index: null,

        children: [
          SizedBox(width: 180, height: 150),

          SizedBox(width: 240, height: 220),

          Positioned(
            left: 75,
            top: 50,
            width: 300,
            height: 260,

            child: SizedBox(),
          ),
        ],
      ),
    );
    expect(fixture.stack.size, const Size(240, 220));
    expect(fixture.stack.children.map((child) => child.size), [
      const Size(180, 150),
      const Size(240, 220),
      const Size(300, 260),
    ]);
    expect(
      fixture.stack.children.map((child) {
        return (child.parentData! as StackParentData).offset;
      }),
      [const Offset(60, 70), Offset.zero, const Offset(75, 50)],
    );
    expect(fixture.stack.hasVisualOverflow, isTrue);
  });

  test('sizing fits preserve the Stack constraint contract', () {
    for (final (fit, size, childSize) in [
      (StackFit.loose, const Size(60, 70), const Size(50, 40)),
      (StackFit.passthrough, const Size(60, 70), const Size(60, 70)),
      (StackFit.expand, const Size(400, 500), const Size(400, 500)),
    ]) {
      final fixture = _Fixture(
        IndexedStack(
          sizing: fit,

          children: const [SizedBox(width: 50, height: 40)],
        ),
        constraints: const BoxConstraints(
          minWidth: 60,
          minHeight: 70,
          maxWidth: 400,
          maxHeight: 500,
        ),
      );
      expect(fixture.stack.size, size, reason: fit.name);
      expect(fixture.stack.children.single.size, childSize, reason: fit.name);
    }
  });

  test('empty defaults and runtime index validation', () {
    final fixture = _Fixture(const IndexedStack());
    expect(fixture.stack.size, const Size(400, 500));
    expect(fixture.stack.children, isEmpty);
    fixture.update(const IndexedStack(index: null));
    expect(fixture.stack.size, const Size(400, 500));
    expect(
      () => fixture.update(const IndexedStack(index: 1)),
      throwsRangeError,
    );
    expect(() => _Fixture(const IndexedStack(index: -1)), throwsRangeError);
  });

  test('default top-start alignment resolves against inherited direction', () {
    const children = [
      SizedBox(width: 80, height: 90),

      SizedBox(width: 130, height: 100),
    ];
    final fixture = _Fixture(const IndexedStack(children: children));

    Offset firstOffset() =>
        (fixture.stack.children.first.parentData! as StackParentData).offset;
    expect(firstOffset(), const Offset(50, 0));

    fixture.update(
      const IndexedStack(textDirection: TextDirection.ltr, children: children),
    );
    expect(firstOffset(), Offset.zero);
  });

  test('clipping changes with positioned overflow in an inactive branch', () {
    final fixture = _Fixture(
      const IndexedStack(
        children: [
          SizedBox(width: 130, height: 75),

          Positioned(
            left: 50,
            top: 30,
            width: 200,
            height: 90,
            child: SizedBox(),
          ),
        ],
      ),
    );
    final before = fixture.snapshot();
    final stackId = before[before.rootId!]!.children.single;
    expect(
      before[stackId]!.properties['clipBehavior'],
      const NativeValue.int(1),
    );

    fixture.update(
      const IndexedStack(
        children: [
          SizedBox(width: 130, height: 75),

          Positioned(
            left: 20,
            top: 10,
            width: 40,
            height: 30,
            child: SizedBox(),
          ),
        ],
      ),
    );
    final after = fixture.snapshot(before);
    expect(after[after.rootId!]!.children, [stackId]);
    expect(
      after[stackId]!.properties['clipBehavior'],
      const NativeValue.int(0),
    );

    fixture.update(
      const IndexedStack(
        clipBehavior: Clip.none,

        children: [
          SizedBox(width: 130, height: 75),

          Positioned(
            left: 50,
            top: 30,
            width: 200,
            height: 90,
            child: SizedBox(),
          ),
        ],
      ),
    );
    expect(
      fixture.snapshot(after)[stackId]!.properties['clipBehavior'],
      const NativeValue.int(0),
    );
  });

  test(
    'retained keyed branches switch native visibility and action eligibility',
    () {
      final states = <String, _PaneState>{};
      final a = _Pane(
        key: const ValueKey('A'),
        name: 'A',
        ready: (state) => states['A'] = state,
      );
      final b = _Pane(
        key: const ValueKey('B'),
        name: 'B',
        ready: (state) => states['B'] = state,
      );

      final fixture = _Fixture(IndexedStack(children: [a, b]));
      final before = fixture.snapshot();
      final aId = _withText(before, 'A').id;
      final bId = _withText(before, 'B').id;
      expect(before[aId]!.properties['hidden'], isNull);
      expect(before[bId]!.properties['hidden'], const NativeValue.bool(true));

      void activateBoth() {
        fixture.root.dispatchEvent(
          NativeEventDescriptor(nodeId: aId, eventType: 'onPressed'),
        );
        fixture.root.dispatchEvent(
          NativeEventDescriptor(nodeId: bId, eventType: 'onPressed'),
        );
      }

      final aState = states['A'];
      final bState = states['B'];
      activateBoth();
      expect((aState!.activations, bState!.activations), (1, 0));

      fixture.update(IndexedStack(index: 1, children: [a, b]));
      expect(fixture.stack.needsLayout, isFalse);
      final switched = fixture.snapshot(before);
      expect(switched[aId]!.properties['hidden'], const NativeValue.bool(true));
      expect(switched[bId]!.properties['hidden'], isNull);
      activateBoth();
      expect((aState.activations, bState.activations), (1, 1));

      fixture.update(IndexedStack(index: 1, children: [b, a]));
      final reordered = fixture.snapshot(switched);
      expect(states['A'], same(aState));
      expect(states['B'], same(bState));
      expect(reordered[aId]!.properties['hidden'], isNull);
      expect(
        reordered[bId]!.properties['hidden'],
        const NativeValue.bool(true),
      );

      fixture.update(IndexedStack(index: null, children: [b, a]));
      final hidden = fixture.snapshot(reordered);
      expect(hidden[aId]!.properties['hidden'], const NativeValue.bool(true));
      expect(hidden[bId]!.properties['hidden'], const NativeValue.bool(true));
      activateBoth();
      expect((aState.activations, bState.activations), (1, 1));
    },
  );

  test('the visible nested selection survives an outer hide and reveal', () {
    const inner = IndexedStack(
      index: 1,

      children: [Text('Hidden inner'), Text('Selected inner')],
    );
    final fixture = _Fixture(
      const IndexedStack(index: null, children: [inner]),
    );
    final before = fixture.snapshot();
    final hidden = _withText(before, 'Hidden inner');
    final active = _withText(before, 'Selected inner');
    final boundaryId = active.parentId!;
    expect(
      before[boundaryId]!.properties['hidden'],
      const NativeValue.bool(true),
    );
    expect(hidden.properties['hidden'], const NativeValue.bool(true));

    fixture.update(const IndexedStack(children: [inner]));
    final after = fixture.snapshot(before);
    expect(after[boundaryId]!.properties['hidden'], isNull);
    expect(after[active.id]!.properties['hidden'], isNull);
    expect(
      after[hidden.id]!.properties['hidden'],
      const NativeValue.bool(true),
    );
  });

  test(
    'inactive editors cannot request focus, and an outside owner stays focused',
    () {
      final inside = FocusNode();
      final outside = FocusNode();
      final editor = TextField(focusNode: inside);
      final external = TextField(focusNode: outside);

      Widget content(int? index) {
        return Column(
          children: [
            external,

            Expanded(
              child: IndexedStack(index: index, children: [editor]),
            ),
          ],
        );
      }

      final fixture = _Fixture(content(null));
      inside.requestFocus();
      expect(inside.hasFocus, isFalse);
      outside.requestFocus();
      expect(outside.hasFocus, isTrue);
      fixture.update(content(0));
      expect(inside.hasFocus, isFalse);
      expect(outside.hasFocus, isTrue);

      inside.requestFocus();
      expect(inside.hasFocus, isTrue);
      expect(outside.hasFocus, isFalse);
      fixture.update(content(null));
      expect(inside.hasFocus, isFalse);
      inside.requestFocus();
      fixture.update(content(0));
      expect(inside.hasFocus, isFalse);
      addTearDown(inside.dispose);
      addTearDown(outside.dispose);
    },
  );
}

NativeNode _withText(NativeTreeSnapshot snapshot, String text) =>
    snapshot.nodes.values.singleWhere(
      (node) =>
          (node.properties['text'] ?? node.properties['title']) ==
          NativeValue.string(text),
    );

class _Fixture {
  _Fixture(
    Widget child, {
    this.constraints = const BoxConstraints(maxWidth: 400, maxHeight: 500),
  }) {
    root =
        NativeControlRoot(
            measurementService: service,

            child: Directionality(
              textDirection: TextDirection.rtl,
              child: child,
            ),
          ).createElement()
          ..assignScheduler(scheduler)
          ..mount(null, null);
    root.layoutNode.attach(LayoutOwner());
    root.layoutNode.layout(constraints);
  }

  final BoxConstraints constraints;
  final scheduler = DeterministicScheduler();
  final service = FakeIntrinsicMeasurementService()
    ..setHandler((_) => const MeasurementResult(size: Size(45, 24)));
  late final NativeControlRootElement root;

  StackLayoutNode get stack =>
      (root.layoutNode as SizedBoxLayoutNode).child! as StackLayoutNode;

  void update(Widget child) {
    root.update(
      NativeControlRoot(
        measurementService: service,

        child: Directionality(textDirection: TextDirection.rtl, child: child),
      ),
    );
    scheduler.flush();
    root.layoutNode.layout(constraints);
  }

  NativeTreeSnapshot snapshot([NativeTreeSnapshot? previous]) =>
      root.materialiseIncremental(previous ?? const NativeTreeSnapshot.empty());
}

class _Pane extends StatefulWidget {
  const _Pane({super.key, required this.name, required this.ready});

  final String name;
  final void Function(_PaneState) ready;

  @override
  State<_Pane> createState() => _PaneState();
}

class _PaneState extends State<_Pane> {
  int activations = 0;

  @override
  void initState() {
    super.initState();
    widget.ready(this);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 100,
      height: 48,

      child: FixedActionLeaf(
        label: widget.name,
        onPressed: () => activations++,
      ),
    );
  }
}
