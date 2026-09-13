import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import '../button.dart';
import '../layout_element.dart';
import '../sized_box.dart';
import '../text.dart';

/// Two fixed slots solely for Phase 4 acceptance; not a public Column.
class Phase4VerticalFixture extends Widget {
  const Phase4VerticalFixture({
    super.key,
    required this.first,
    required this.second,
  });
  final Widget first;
  final Widget second;
  @override
  LayoutElement createElement() => _VerticalElement(this);
}

class _VerticalElement extends LayoutElement {
  _VerticalElement(super.widget);
  @override
  final _VerticalLayout layoutNode = _VerticalLayout();
  List<Element> _children = [];
  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    Element? ancestor = parent;
    while (ancestor != null && ancestor is! LayoutElement) {
      ancestor = ancestor.parent;
    }
    if (ancestor is LayoutElement &&
        ancestor.layoutNode is SingleChildLayoutNode) {
      (ancestor.layoutNode as SingleChildLayoutNode).child = layoutNode;
    }
    _sync();
    performRebuild();
  }

  void _sync() {
    final config = widget as Phase4VerticalFixture;
    _children = updateChildren(_children, [
      SizedBox(width: 200, height: 50, child: config.first),
      SizedBox(width: 200, height: 50, child: config.second),
    ]);
    final nodes = _children
        .cast<LayoutElement>()
        .map((e) => e.layoutNode)
        .toList();
    if (layoutNode.children.length != nodes.length ||
        !List.generate(
          nodes.length,
          (i) => identical(nodes[i], layoutNode.children[i]),
        ).every((v) => v)) {
      for (final old in layoutNode.children) {
        layoutNode.dropChild(old);
      }
      layoutNode.children = nodes;
      for (final node in nodes) {
        layoutNode.adoptChild(node);
      }
      markNativeGeometryChanged();
    }
  }

  @override
  void update(Phase4VerticalFixture newWidget) {
    super.update(newWidget);
    _sync();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    _children.forEach(visitor);
  }

  @override
  void unmount() {
    final p = layoutNode.parent;
    if (p is SingleChildLayoutNode) p.child = null;
    for (final child in layoutNode.children) {
      layoutNode.dropChild(child);
    }
    layoutNode.children = [];
    super.unmount();
  }
}

class _VerticalLayout extends LayoutNode {
  List<LayoutNode> children = [];
  @override
  void performLayout() {
    final c = constraints!;
    if (!c.isNormalized ||
        c.constrain(const Size(200, 120)) != const Size(200, 120)) {
      throw StateError(
        'Phase4VerticalFixture requires constraints admitting 200 x 120.',
      );
    }
    size = const Size(200, 120);
    for (var i = 0; i < children.length; i++) {
      children[i].layout(BoxConstraints.tight(const Size(200, 50)));
      (children[i].parentData as BoxParentData).offset = Offset(0, i * 70.0);
    }
  }

  @override
  void visitChildren(void Function(LayoutNode) visitor) {
    children.forEach(visitor);
  }
}

/// The real framework StatefulWidget used by Dart and UIKit acceptance.
class Counter extends StatefulWidget {
  const Counter({super.key});
  @override
  State<Counter> createState() => _CounterState();
}

class _CounterState extends State<Counter> {
  int count = 0;
  @override
  Widget build(BuildContext context) => Phase4VerticalFixture(
    first: Text('Count: $count'),
    second: Button(
      title: 'Increment',
      onPressed: () {
        setState(() {
          count++;
        });
      },
    ),
  );
}
