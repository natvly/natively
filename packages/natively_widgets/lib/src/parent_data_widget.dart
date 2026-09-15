// ParentDataWidget abstraction for Natively widgets.
//
// Conforms to docs/NODE_MODEL.md and docs/MODULE_BOUNDARIES.md.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'layout_element.dart';

/// A widget that marks its child with [ParentData] for an ancestor [LayoutElement].
abstract class ParentDataWidget<T extends ParentData> extends Widget {
  /// Initializes [key] and [child] for subclasses.
  const ParentDataWidget({super.key, required this.child});

  /// The widget below this widget in the tree.
  final Widget child;

  /// Writes the data from this widget to the given [layoutNode]'s [ParentData].
  void applyParentData(LayoutNode layoutNode);

  /// Validates the nearest layout-bearing Element before child adoption.
  void validateLayoutParent(LayoutElement? parent);

  @override
  ParentDataElement<T> createElement() => ParentDataElement<T>(this);
}

/// An [Element] that uses a [ParentDataWidget] configuration to update its child's [ParentData].
class ParentDataElement<T extends ParentData> extends Element {
  /// Creates a [ParentDataElement].
  ParentDataElement(ParentDataWidget<T> super.widget);

  Element? _child;

  /// The child element of this parent data element.
  Element? get child => _child;

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _validateLayoutParent();
    final parentDataWidget = widget as ParentDataWidget<T>;
    _child = updateChild(_child, parentDataWidget.child, newSlot);
    _applyParentData();
  }

  @override
  void update(ParentDataWidget<T> newWidget) {
    super.update(newWidget);
    _validateLayoutParent();
    _child = updateChild(_child, newWidget.child, slot);
    _applyParentData();
  }

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_child != null) {
      visitor(_child!);
    }
  }

  void _applyParentData() {
    final target = _findTargetLayoutNode(_child);
    if (target != null) {
      applyToLayoutChild(target);
    }
  }

  void _validateLayoutParent() {
    Element? ancestor = parent;
    while (ancestor != null && ancestor is! LayoutElement) {
      ancestor = ancestor.parent;
    }
    (widget as ParentDataWidget<T>).validateLayoutParent(
      ancestor as LayoutElement?,
    );
  }

  /// Reapplies configuration when a component replaces its descendant root.
  void applyToLayoutChild(LayoutNode target) {
    _validateLayoutParent();
    (widget as ParentDataWidget<T>).applyParentData(target);
    _markNativeGeometryChanged();
  }

  void _markNativeGeometryChanged() {
    Element? ancestor = parent;
    while (ancestor != null) {
      if (ancestor is LayoutElement) {
        ancestor.markNativeGeometryChanged();
        return;
      }
      ancestor = ancestor.parent;
    }
  }

  static LayoutNode? _findTargetLayoutNode(Element? element) {
    if (element == null) return null;
    if (element is LayoutElement) {
      return element.layoutNode;
    }
    LayoutNode? result;
    element.visitChildren((child) {
      result ??= _findTargetLayoutNode(child);
    });
    return result;
  }
}
