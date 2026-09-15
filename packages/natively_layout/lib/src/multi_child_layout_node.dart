// MultiChildLayoutNode abstraction for Natively layout.
//
// Conforms to docs/NODE_MODEL.md and docs/LAYOUT.md.

import 'dart:collection';

import 'layout_node.dart';

/// A [LayoutNode] that manages an ordered collection of layout children.
abstract class MultiChildLayoutNode extends LayoutNode {
  final List<LayoutNode> _children = [];
  late final List<LayoutNode> _childrenView = UnmodifiableListView(_children);

  /// The unmodifiable list of direct layout children of this node.
  List<LayoutNode> get children => _childrenView;

  /// The number of direct layout children.
  int get childCount => _children.length;

  /// Inserts [child] at the specified [index] in this node's child list.
  void insertChild(LayoutNode child, int index) {
    assert(index >= 0 && index <= _children.length);
    adoptChild(child);
    _children.insert(index, child);
    markNeedsLayout();
  }

  /// Appends [child] to the end of this node's child list.
  void addChild(LayoutNode child) {
    insertChild(child, _children.length);
  }

  /// Alias for [addChild].
  void add(LayoutNode child) => addChild(child);

  /// Removes [child] from this node's child list.
  void removeChild(LayoutNode child) {
    final removed = _children.remove(child);
    assert(removed, 'Child was not in child list: $child');
    dropChild(child);
    markNeedsLayout();
  }

  /// Moves [child] to [newIndex] in this node's child list.
  void moveChild(LayoutNode child, int newIndex) {
    assert(newIndex >= 0 && newIndex < _children.length);
    final currentIndex = _children.indexOf(child);
    assert(currentIndex != -1, 'Child was not in child list: $child');
    if (currentIndex == newIndex) return;
    _children.removeAt(currentIndex);
    _children.insert(newIndex, child);
    markNeedsLayout();
  }

  /// Synchronizes this node's child list with [newChildren].
  ///
  /// Reuses existing adopted children without dropping and re-adopting them.
  void setChildren(List<LayoutNode> newChildren) {
    var identicalList = _children.length == newChildren.length;
    if (identicalList) {
      for (var i = 0; i < _children.length; i++) {
        if (!identical(_children[i], newChildren[i])) {
          identicalList = false;
          break;
        }
      }
    }
    if (identicalList) return;

    final newSet = newChildren.toSet();
    // Drop children no longer present.
    for (final child in _children.toList()) {
      if (!newSet.contains(child)) {
        dropChild(child);
      }
    }

    // Adopt newly introduced children.
    final existingSet = _children.toSet();
    for (final child in newChildren) {
      if (!existingSet.contains(child)) {
        adoptChild(child);
      }
    }

    _children
      ..clear()
      ..addAll(newChildren);
    markNeedsLayout();
  }

  @override
  void visitChildren(void Function(LayoutNode child) visitor) {
    for (var i = 0; i < _children.length; i++) {
      visitor(_children[i]);
    }
  }
}
