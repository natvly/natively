// LayoutElement and SingleChildLayoutWidget adapters for Natively widgets.
//
// Conforms to docs/NODE_MODEL.md, docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.
// Connects natively_framework Element lifecycle with natively_layout LayoutNodes
// without polluting the core Element base class with layout state.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'parent_data_widget.dart';

/// Contract for elements that host a persistent [LayoutNode].
abstract class LayoutElement extends Element {
  /// Creates a layout-bearing element for the given [widget].
  LayoutElement(super.widget);

  /// The layout node owned by this element.
  LayoutNode get layoutNode;

  /// Frameless native items retain Element identity without a structural node.
  bool get hasNativeOwnedGeometry => false;

  /// Attaches a newly created layout root through component-only ancestors.
  /// Hosts receive the direct Element branch even before mount publishes its
  /// descendant, so replacement does not depend on a stale child traversal.
  void attachToLayoutHost() {
    Element branch = this;
    Element? ancestor = parent;
    final dataElements = <ParentDataElement>[];
    while (ancestor != null && ancestor is! LayoutElement) {
      if (ancestor is ParentDataElement) dataElements.add(ancestor);
      branch = ancestor;
      ancestor = ancestor.parent;
    }
    if (ancestor is LayoutElement) {
      ancestor.attachLayoutChild(this, branch);
      if (dataElements.isEmpty) {
        final parentData = layoutNode.parentData;
        if (parentData is StackParentData) {
          parentData.reset();
        } else if (parentData is FlexParentData) {
          parentData.flex = 0;
          parentData.fit = FlexFit.loose;
        }
      } else {
        for (final data in dataElements) {
          data.applyToLayoutChild(layoutNode);
        }
      }
      // Child replacement can change the host's own size/positioning and move
      // siblings. Start invalidation at the host so its established relayout
      // boundary determines the safe affected subtree.
      ancestor.markNativeGeometryChanged();
    }
  }

  /// Adopts the layout root belonging to a direct Element [branch].
  /// Multi-child hosts override this to preserve their branch order.
  void attachLayoutChild(LayoutElement child, Element branch) {
    final node = layoutNode;
    if (node is SingleChildLayoutNode) {
      node.child = child.layoutNode;
    } else {
      // Historical test-only hosts synchronize their own child collections.
      node.setupParentData(child.layoutNode);
    }
  }

  /// Notifies the native adapter when virtual layout geometry changes.
  ///
  /// [source] identifies the smallest layout-bearing subtree whose native leaf
  /// frames may have changed. Keeping that source while walking through
  /// component-only ancestors lets the root materializer update just those
  /// native leaves instead of falling back to complete materialization.
  void markNativeGeometryChanged([LayoutElement? source]) {
    final origin = source ?? _geometryInvalidationBoundary();
    Element? ancestor = parent;
    while (ancestor != null) {
      if (ancestor is LayoutElement) {
        ancestor.markNativeGeometryChanged(origin);
        return;
      }
      ancestor = ancestor.parent;
    }
  }

  LayoutElement _geometryInvalidationBoundary() {
    final boundary = layoutNode.relayoutBoundary;
    if (boundary == null || identical(boundary, layoutNode)) {
      return this;
    }

    var highestLayout = this;
    Element? ancestor = parent;
    while (ancestor != null) {
      if (ancestor is LayoutElement && !ancestor.hasNativeOwnedGeometry) {
        highestLayout = ancestor;
        if (identical(ancestor.layoutNode, boundary)) {
          return ancestor;
        }
      }
      ancestor = ancestor.parent;
    }

    // A stale/missing Element mapping must never narrow invalidation unsafely.
    // Conservatively use the highest reachable layout host.
    return highestLayout;
  }

  /// Notifies the native adapter that flattened native child membership or
  /// ordering may have changed. Structural changes deliberately retain the
  /// canonical full-materialization fallback.
  void markNativeStructureChanged() {
    Element? ancestor = parent;
    while (ancestor != null) {
      if (ancestor is LayoutElement) {
        ancestor.markNativeStructureChanged();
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
    attachToLayoutHost();
    _child = updateChild(_child, layoutWidget.child, null);
    performRebuild();
  }

  @override
  void performRebuild() {
    final layoutWidget = widget as SingleChildLayoutWidget;
    layoutWidget.updateLayoutNode(this, layoutNode);
    super.performRebuild();
    if (layoutNode.needsLayout) {
      markNativeGeometryChanged();
    }
  }

  @override
  void update(SingleChildLayoutWidget newWidget) {
    super.update(newWidget);
    performRebuild();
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
    } else if (layoutParent is MultiChildLayoutNode) {
      layoutParent.removeChild(node);
    } else if (node.owner != null) {
      node.detach();
    }

    if (node is SingleChildLayoutNode) {
      node.child = null;
    }
  }
}
