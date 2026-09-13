// LayoutElement and SingleChildLayoutWidget adapters for Natively widgets.
//
// Conforms to docs/NODE_MODEL.md, docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.
// Connects natively_framework Element lifecycle with natively_layout LayoutNodes
// without polluting the core Element base class with layout state.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

/// Contract for elements that host a persistent [LayoutNode].
abstract class LayoutElement extends Element {
  /// Creates a layout-bearing element for the given [widget].
  LayoutElement(super.widget);

  /// The layout node owned by this element.
  LayoutNode get layoutNode;

  /// Notifies the native adapter when virtual layout geometry or membership changes.
  void markNativeGeometryChanged() {
    Element? ancestor = parent;
    while (ancestor != null) {
      if (ancestor is LayoutElement) {
        ancestor.markNativeGeometryChanged();
        return;
      }
      ancestor = ancestor.parent;
    }
  }
}

/// Abstract base class for widgets that configure a [SingleChildLayoutNode].
abstract class SingleChildLayoutWidget extends Widget {
  /// Initializes [key] and optional [child] for subclasses.
  const SingleChildLayoutWidget({super.key, this.child});

  /// The widget below this widget in the tree.
  final Widget? child;

  /// Creates the layout node corresponding to this widget configuration.
  LayoutNode createLayoutNode();

  /// Updates the layout node with the latest widget configuration properties.
  void updateLayoutNode(BuildContext context, covariant LayoutNode layoutNode);

  @override
  SingleChildLayoutElement createElement() => SingleChildLayoutElement(this);
}

/// An element that manages a [SingleChildLayoutWidget] and its [LayoutNode].
class SingleChildLayoutElement extends LayoutElement {
  /// Creates a [SingleChildLayoutElement].
  SingleChildLayoutElement(SingleChildLayoutWidget super.widget);

  LayoutNode? _layoutNode;

  @override
  LayoutNode get layoutNode {
    assert(
      _layoutNode != null,
      'SingleChildLayoutElement.layoutNode accessed before mount()',
    );
    return _layoutNode!;
  }

  Element? _child;

  /// The child element of this layout element.
  Element? get child => _child;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    final layoutWidget = widget as SingleChildLayoutWidget;
    _layoutNode = layoutWidget.createLayoutNode();
    _attachLayoutNode();
    _child = updateChild(_child, layoutWidget.child, null);
  }

  @override
  void update(SingleChildLayoutWidget newWidget) {
    super.update(newWidget);
    newWidget.updateLayoutNode(this, layoutNode);
    final oldChild = _child;
    _child = updateChild(_child, newWidget.child, null);
    if (layoutNode.needsLayout || !identical(oldChild, _child)) {
      markNativeGeometryChanged();
    }
  }

  @override
  void unmount() {
    _detachLayoutNode();
    super.unmount();
    _layoutNode = null;
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_child != null) {
      visitor(_child!);
    }
  }

  void _attachLayoutNode() {
    final ancestor = _findAncestorLayoutNode();
    if (ancestor is SingleChildLayoutNode) {
      ancestor.child = _layoutNode;
    }
  }

  void _detachLayoutNode() {
    final node = _layoutNode;
    if (node == null) {
      return;
    }

    // Element.deactivateChild() clears the Element parent before unmounting the
    // subtree, so teardown must use the persistent layout-tree relationship
    // rather than attempting to rediscover the ancestor through Element.parent.
    final layoutParent = node.parent;
    if (layoutParent is SingleChildLayoutNode &&
        identical(layoutParent.child, node)) {
      layoutParent.child = null;
    } else if (node.owner != null) {
      node.detach();
    }

    if (node is SingleChildLayoutNode) {
      node.child = null;
    }
  }

  LayoutNode? _findAncestorLayoutNode() {
    Element? ancestor = parent;
    while (ancestor != null) {
      if (ancestor is LayoutElement) {
        return ancestor.layoutNode;
      }
      ancestor = ancestor.parent;
    }
    return null;
  }
}
