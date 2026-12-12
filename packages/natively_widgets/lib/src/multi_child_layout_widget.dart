// MultiChildLayoutWidget and MultiChildLayoutElement for Natively widgets.
//
// Conforms to docs/NODE_MODEL.md, docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'layout_element.dart';
import 'native_control.dart';
import 'primary_scroll.dart';

/// Abstract base class for widgets that configure a [MultiChildLayoutNode].
abstract class MultiChildLayoutWidget extends Widget {
  /// Initializes [key] and optional [children] for subclasses.
  const MultiChildLayoutWidget({super.key, this.children = const <Widget>[]});

  /// The widgets below this widget in the tree.
  final List<Widget> children;

  /// Creates the layout node corresponding to this widget configuration.
  LayoutNode createLayoutNode();

  /// Updates the layout node with the latest widget configuration properties.
  void updateLayoutNode(BuildContext context, covariant LayoutNode layoutNode);

  @override
  MultiChildLayoutElement createElement() => MultiChildLayoutElement(this);
}

/// An element that manages a [MultiChildLayoutWidget] and its [MultiChildLayoutNode].
class MultiChildLayoutElement extends LayoutElement {
  /// Creates a [MultiChildLayoutElement].
  MultiChildLayoutElement(MultiChildLayoutWidget super.widget);

  MultiChildLayoutNode? _layoutNode;

  @override
  LayoutNode get layoutNode {
    assert(
      _layoutNode != null,
      'MultiChildLayoutElement.layoutNode accessed before mount()',
    );
    return _layoutNode!;
  }

  List<Element> _children = const <Element>[];
  bool _updatingChildren = false;

  /// The child elements of this layout element.
  List<Element> get children => _children;

  /// Internal adapter hook used by measured compositions at mount and update.
  List<Widget> get childConfigurations =>
      (widget as MultiChildLayoutWidget).children;

  /// Internal adapter hook for an Element-owned synchronous layout callback.
  MultiChildLayoutNode createLayoutNode() =>
      (widget as MultiChildLayoutWidget).createLayoutNode()
          as MultiChildLayoutNode;

  /// Reconciles one retained slot through the ordinary attachment path.
  ///
  /// The caller owns synchronous configuration permission (ADR-0035). This
  /// operation neither drains scheduled dependencies nor performs layout.
  void configureChild(int index, Widget configuration) {
    if (_updatingChildren) throw StateError('Recursive child configuration.');
    final previous = _children[index];
    _updatingChildren = true;
    try {
      final next = updateChild(previous, configuration, index)!;
      _children = List<Element>.of(_children)..[index] = next;
      _syncLayoutNodeChildren();
      if (!identical(previous, next)) {
        markNativeStructureChanged();
      } else if (layoutNode.needsLayout) {
        markNativeGeometryChanged();
      }
    } catch (error, stack) {
      // An incompatible replacement retires the previous child before its
      // replacement inflates. Never retain that defunct child for retry: the
      // slot returns to this element's recorded configuration, which callers
      // advance only after reconciliation succeeds. The original failure is
      // the one reported.
      if (!previous.isActive && identical(_children[index], previous)) {
        try {
          _children = List<Element>.of(_children)
            ..[index] = inflateWidget(childConfigurations[index], index);
          _syncLayoutNodeChildren();
          markNativeStructureChanged();
        } catch (_) {
          // Restoration cannot replace the actionable cause.
        }
      }
      Error.throwWithStackTrace(error, stack);
    } finally {
      _updatingChildren = false;
    }
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    _layoutNode = createLayoutNode();
    attachToLayoutHost();
    _updateChildren(childConfigurations);
    performRebuild();
  }

  @override
  void performRebuild() {
    final layoutWidget = widget as MultiChildLayoutWidget;
    layoutWidget.updateLayoutNode(this, layoutNode);
    super.performRebuild();
    if (layoutNode.needsLayout) {
      markNativeGeometryChanged();
    }
  }

  @override
  void update(MultiChildLayoutWidget newWidget) {
    super.update(newWidget);
    performRebuild();
    final structureChanged = _updateChildren(childConfigurations);
    if (structureChanged) {
      markNativeStructureChanged();
    } else if (layoutNode.needsLayout) {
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
    for (var i = 0; i < _children.length; i++) {
      visitor(_children[i]);
    }
  }

  bool _updateChildren(List<Widget> widgets) {
    final previous = _children;
    _updatingChildren = true;
    try {
      final next = updateChildren(previous, widgets);
      var structureChanged = previous.length != next.length;
      if (!structureChanged) {
        for (var i = 0; i < next.length; i++) {
          if (!identical(previous[i], next[i])) {
            structureChanged = true;
            break;
          }
        }
      }
      _children = next;
      _syncLayoutNodeChildren();
      if (structureChanged && previous.isNotEmpty) {
        final previousPositions = {
          for (var i = 0; i < previous.length; i++) previous[i]: i,
        };
        for (var i = 0; i < next.length; i++) {
          final oldPosition = previousPositions[next[i]];
          if (oldPosition != null && oldPosition != i) {
            invalidateNativelyPrimaryScrollOrder(next[i]);
          }
        }
      }
      return structureChanged;
    } catch (_) {
      // A failed replacement can retire its old branch before mounting the
      // new one. Reassembly must visit only the surviving children.
      _children = previous.where((child) => child.isActive).toList();
      rethrow;
    } finally {
      _updatingChildren = false;
    }
  }

  @override
  void attachLayoutChild(LayoutElement child, Element branch) {
    final node = _layoutNode!;
    if (_updatingChildren) {
      // Reconciliation has not published the final keyed order yet. Initialize
      // parent data now; adopt once the final Element child list is available.
      node.setupParentData(child.layoutNode);
      return;
    }
    final branchIndex = _children.indexOf(branch);
    if (branchIndex < 0) {
      throw StateError(
        'Layout child does not belong to this multi-child host.',
      );
    }
    var layoutIndex = 0;
    for (var i = 0; i < branchIndex; i++) {
      if (_findDescendantLayoutNode(_children[i]) != null) layoutIndex++;
    }
    node.insertChild(child.layoutNode, layoutIndex);
  }

  void _detachLayoutNode() {
    final node = _layoutNode;
    if (node == null) return;

    final layoutParent = node.parent;
    if (layoutParent is SingleChildLayoutNode &&
        identical(layoutParent.child, node)) {
      layoutParent.child = null;
    } else if (layoutParent is MultiChildLayoutNode) {
      layoutParent.removeChild(node);
    } else if (node.owner != null) {
      node.detach();
    }

    node.setChildren(const []);
  }

  void _syncLayoutNodeChildren() {
    final nodes = <LayoutNode>[];
    for (var i = 0; i < _children.length; i++) {
      final node = _findDescendantLayoutNode(_children[i]);
      if (node != null) {
        nodes.add(node);
      }
    }
    _layoutNode!.setChildren(nodes);
  }

  static LayoutNode? _findDescendantLayoutNode(Element element) {
    // Native-owned geometry (managed AppBars, bar items) has no Dart layout
    // node by contract; it takes no part in its parent's layout.
    if (element is NativeHostElement && element.hasNativeOwnedGeometry) {
      return null;
    }
    if (element is LayoutElement) {
      return element.layoutNode;
    }
    LayoutNode? target;
    element.visitChildren((child) {
      target ??= _findDescendantLayoutNode(child);
    });
    return target;
  }
}
