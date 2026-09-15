import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

class _Pass extends StatelessWidget {
  const _Pass(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}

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
    2 => const Row(
      textDirection: TextDirection.ltr,
      children: [Text('changing')],
    ),
    _ => const Column(
      textDirection: TextDirection.ltr,
      children: [Text('changing')],
    ),
  };
}

void main() {
  test('descendant replacement follows its keyed branch after reorder', () {
    late _SwapState state;
    final service = FakeIntrinsicMeasurementService()
      ..setHandler((_) => const MeasurementResult(size: Size(20, 10)));
    final changing = Expanded(
      key: const ValueKey('changing-branch'),
      child: _Swap((value) => state = value),
    );
    const sibling = Text('sibling', key: ValueKey('sibling'));
    NativeControlRoot config(bool reversed) => NativeControlRoot(
      measurementService: service,
      child: Row(
        textDirection: TextDirection.ltr,
        children: reversed ? [sibling, changing] : [changing, sibling],
      ),
    );
    final root = config(false).createElement()..mount(null, null);
    final owner = LayoutOwner();
    root.layoutNode.attach(owner);
    root.layoutNode.layout(BoxConstraints.tight(const Size(100, 100)));
    final host = root.child! as MultiChildLayoutElement;
    final branch = host.children.first;
    final node = host.layoutNode as MultiChildLayoutNode;
    final siblingNode = node.children.last;
    root.update(config(true));
    owner.flushLayout();
    expect(host.children.last, same(branch));
    expect(node.children.first, same(siblingNode));
    final oldRoot = node.children.last;
    state.change(1);
    final component = (branch as ParentDataElement).child!;
    component.rebuild();
    owner.flushLayout();
    expect(node.children, hasLength(2));
    expect(node.children.first, same(siblingNode));
    expect(node.children.last, isNot(same(oldRoot)));
    expect(oldRoot.parent, isNull);
    expect(node.children.last.parent, same(node));
    expect(node.children.last.owner, same(owner));
    expect((node.children.last.parentData! as FlexParentData).flex, 1);
    expect((node.children.last.parentData! as FlexParentData).offset.dx, 20);
  });

  for (final horizontal in [false, true]) {
    test(
      'descendant replacement retains host membership, ownership and sibling horizontal=$horizontal',
      () {
        late _SwapState state;
        final children = <Widget>[
          _Pass(
            Expanded(flex: 2, child: _Pass(_Swap((value) => state = value))),
          ),
          const Text('sibling', key: ValueKey('sibling')),
        ];
        final root = NativeControlRoot(
          measurementService: FakeIntrinsicMeasurementService()
            ..setHandler((_) => const MeasurementResult(size: Size(20, 10))),
          child: horizontal
              ? Row(textDirection: TextDirection.ltr, children: children)
              : Column(textDirection: TextDirection.ltr, children: children),
        ).createElement();
        root.mount(null, null);
        final owner = LayoutOwner();
        root.layoutNode.attach(owner);
        root.layoutNode.layout(BoxConstraints.tight(const Size(100, 100)));
        final host = root.child! as MultiChildLayoutElement;
        final hostWidget = host.widget;
        final node = host.layoutNode as MultiChildLayoutNode;
        var before = root.materialise(root);
        final siblingId = before.nodes.values
            .singleWhere(
              (n) => n.properties['text'] == const NativeStringValue('sibling'),
            )
            .id;

        void checkTree(LayoutNode current) {
          expect(current.owner, same(owner));
          current.visitChildren((child) {
            expect(child.parent, same(current));
            expect(child.depth, current.depth + 1);
            expect(child.parentData, isNotNull);
            checkTree(child);
          });
        }

        for (final mode in [1, 0, 2, 3]) {
          final old = node.children.first;
          state.change(mode);
          Element? component;
          void find(Element element) {
            if (element.widget is _Swap) component = element;
            element.visitChildren(find);
          }

          find(root);
          component!.rebuild();
          owner.flushLayout();
          expect(host.widget, same(hostWidget));
          expect(node.children, hasLength(2));
          expect(node.children.toSet(), hasLength(2));
          expect(node.children.first, isNot(same(old)));
          expect(old.parent, isNull);
          expect(old.owner, isNull);
          expect(old.parentData, isNull);
          final data = node.children.first.parentData! as FlexParentData;
          expect(data.flex, 2);
          expect(data.fit, FlexFit.tight);
          checkTree(root.layoutNode);
          final after = root.materialiseIncremental(before);
          expect(after.nodes[siblingId], isNotNull);
          expect(after.nodes[siblingId]!.frame, before.nodes[siblingId]!.frame);
          final changed = after.nodes.values.singleWhere(
            (n) => n.properties['text'] == const NativeStringValue('changing'),
          );
          expect(
            changed.frame,
            horizontal
                ? switch (mode) {
                    0 => const Rect.fromLTWH(0, 45, 80, 10),
                    1 => const Rect.fromLTWH(5, 45, 70, 10),
                    2 => const Rect.fromLTWH(0, 45, 20, 10),
                    _ => const Rect.fromLTWH(30, 0, 20, 10),
                  }
                : mode == 1
                ? const Rect.fromLTWH(40, 5, 20, 80)
                : mode == 0
                ? const Rect.fromLTWH(40, 0, 20, 90)
                : mode == 2
                ? const Rect.fromLTWH(0, 40, 20, 10)
                : const Rect.fromLTWH(40, 0, 20, 10),
          );
          expect(
            after.nodes.keys.toSet().difference(before.nodes.keys.toSet()),
            hasLength(1),
          );
          expect(
            before.nodes.keys.toSet().difference(after.nodes.keys.toSet()),
            hasLength(1),
          );
          before = after;
        }
      },
    );
  }

  for (final expanded in [false, true]) {
    Widget wrapper() => expanded
        ? const Expanded(child: SizedBox(width: 10, height: 10))
        : const Flexible(child: SizedBox(width: 10, height: 10));
    for (final inRow in [false, true]) {
      test('invalid ParentData expanded=$expanded inRow=$inRow', () {
        final padding = Padding(
          padding: const EdgeInsets.all(1),
          child: wrapper(),
        );
        final element =
            (inRow
                    ? Row(textDirection: TextDirection.ltr, children: [padding])
                    : padding)
                .createElement();
        expect(
          () => element.mount(null, null),
          throwsA(
            isA<StateError>().having(
              (e) => e.message,
              'message',
              allOf(
                contains(expanded ? 'Expanded' : 'Flexible'),
                contains('Flex'),
                contains('Padding'),
              ),
            ),
          ),
        );
      });
    }
    test('ParentData without layout ancestor expanded=$expanded', () {
      expect(
        () => wrapper().createElement().mount(null, null),
        throwsA(
          isA<StateError>().having(
            (e) => e.message,
            'message',
            contains('none'),
          ),
        ),
      );
    });
    test('ParentData through component expanded=$expanded', () {
      final host = Row(
        textDirection: TextDirection.ltr,
        children: [_Pass(wrapper())],
      ).createElement();
      host.mount(null, null);
      host.layoutNode.layout(BoxConstraints.tight(const Size(100, 20)));
      final child = (host.layoutNode as MultiChildLayoutNode).children.single;
      expect((child.parentData! as FlexParentData).flex, 1);
    });
  }
}
