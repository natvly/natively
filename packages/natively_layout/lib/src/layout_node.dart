// LayoutNode abstraction for Natively layout.
//
// Conforms to docs/NODE_MODEL.md, docs/LAYOUT.md, and docs/MODULE_BOUNDARIES.md.

import 'package:natively_geometry/natively_geometry.dart';

import 'box_constraints.dart';
import 'layout_owner.dart';
import 'parent_data.dart';

/// A persistent node in the structural layout tree.
///
/// A [LayoutNode] receives [BoxConstraints] from its parent during layout, computes
/// a resolved [Size] that satisfies those constraints, and positions its children
/// using their [ParentData].
///
/// Layout nodes are independent of widgets, elements, platform objects, and FFI.
abstract class LayoutNode {
  LayoutNode? _parent;

  /// The parent layout node, or `null` if this is the root.
  LayoutNode? get parent => _parent;

  LayoutOwner? _owner;

  /// The owner managing this node, or `null` if detached.
  LayoutOwner? get owner => _owner;

  int _depth = 0;

  /// The depth of this node in the layout tree.
  int get depth => _depth;

  /// Parent data storing parent-assigned metadata (such as child offset).
  ParentData? parentData;

  BoxConstraints? _constraints;

  /// The constraints most recently applied to this node during layout.
  BoxConstraints? get constraints => _constraints;

  Size? _size;

  /// The resolved size of this node produced during its most recent layout pass.
  Size get size {
    assert(
      _size != null,
      'LayoutNode.size accessed before performLayout() resolved a size on $this',
    );
    return _size!;
  }

  /// Whether this node has resolved a size.
  bool get hasSize => _size != null;

  /// Retained native alphabetic baseline for bounded trailing composition.
  /// This does not admit Flex baseline alignment.
  double? get alphabeticBaseline => null;

  /// Supplies an ownerless leaf with resolved, read-only layout inputs.
  ///
  /// Internal to retained presentation layout. The default declines.
  LayoutNode? copyIsolatedLeaf() => null;

  /// Assigns the resolved size. Validates that the size satisfies [constraints].
  set size(Size value) {
    assert(
      _constraints != null,
      'Cannot assign size to $this without received constraints.',
    );
    assert(
      value.width >= _constraints!.minWidth &&
          value.width <= _constraints!.maxWidth,
      'Produced width (${value.width}) does not satisfy constraints ($_constraints) on $this',
    );
    assert(
      value.height >= _constraints!.minHeight &&
          value.height <= _constraints!.maxHeight,
      'Produced height (${value.height}) does not satisfy constraints ($_constraints) on $this',
    );
    _size = value;
  }

  bool _needsLayout = true;

  /// Whether this node needs a layout pass.
  bool get needsLayout => _needsLayout;

  /// Whether this node's own size depends only on its incoming constraints.
  ///
  /// Child or content changes can then be laid out without relaying out the
  /// parent, even when the parent supplies loose constraints and uses the size.
  /// Overrides must remain constant for the lifetime of the node.
  bool get sizedByConstraints => false;

  LayoutNode? _relayoutBoundary;

  /// The root of the subtree that must be relaid out when this node is marked dirty.
  LayoutNode? get relayoutBoundary => _relayoutBoundary;

  /// Attaches this node to the given [owner].
  void attach(LayoutOwner owner) {
    assert(_owner == null, 'Node is already attached: $this');
    _owner = owner;
    visitChildren((child) => child.attach(owner));
    if (_needsLayout && _relayoutBoundary == this) {
      owner.scheduleLayoutFor(this);
    }
  }

  /// Detaches this node from its owner.
  void detach() {
    assert(_owner != null, 'Node is already detached: $this');
    _owner = null;
    visitChildren((child) => child.detach());
  }

  /// Adopts [child] as a child of this node.
  void adoptChild(LayoutNode child) {
    assert(child._parent == null, 'Child already has a parent: $child');
    child._parent = this;
    child._updateDepth(_depth + 1);
    setupParentData(child);
    if (_owner != null) {
      child.attach(_owner!);
    }
    markNeedsLayout();
  }

  /// Drops [child] from this node.
  void dropChild(LayoutNode child) {
    assert(child._parent == this, 'Child is not a child of this node: $child');
    child._parent = null;
    // A detached subtree is a layout root until it is adopted again. Its old
    // relayout boundary may have belonged to the former parent.
    child._relayoutBoundary = child;
    child._updateDepth(0);
    child.parentData?.detach();
    child.parentData = null;
    if (child._owner != null) {
      child.detach();
    }
    markNeedsLayout();
  }

  void _updateDepth(int value) {
    final oldDepth = _depth;
    _depth = value;
    if (oldDepth != value) {
      _owner?.rescheduleForDepthChange(this, oldDepth: oldDepth);
    }
    visitChildren((child) => child._updateDepth(value + 1));
  }

  /// Configures default parent data for [child] if needed.
  void setupParentData(LayoutNode child) {
    if (child.parentData is! BoxParentData) {
      child.parentData = BoxParentData();
    }
  }

  /// Marks this node as needing layout and propagates the dirty state up to the
  /// nearest [relayoutBoundary].
  void markNeedsLayout() {
    if (_needsLayout) {
      return;
    }
    _needsLayout = true;

    if (_relayoutBoundary != this) {
      assert(
        _parent != null,
        'Root layout node must be its own relayout boundary.',
      );
      _parent!.markNeedsLayout();
    } else {
      _owner?.scheduleLayoutFor(this);
    }
  }

  /// Computes the layout for this node under the given [constraints].
  ///
  /// If [parentUsesSize] is false, or if constraints are tight, or if this node
  /// is [sizedByConstraints], or has no parent, this node becomes a relayout
  /// boundary.
  @pragma('vm:notify-debugger-on-exception')
  void layout(BoxConstraints constraints, {bool parentUsesSize = false}) {
    assert(
      constraints.isNormalized,
      'Invalid BoxConstraints passed to layout(): $constraints',
    );

    final isBoundary =
        !parentUsesSize ||
        constraints.isTight ||
        sizedByConstraints ||
        _parent == null;
    final newRelayoutBoundary = isBoundary ? this : _parent!._relayoutBoundary;

    // Clean subtree optimization: if already clean, constraints are identical,
    // and relayout boundary has not changed, do not recompute layout!
    if (!_needsLayout &&
        constraints == _constraints &&
        newRelayoutBoundary == _relayoutBoundary) {
      return;
    }

    _constraints = constraints;
    _relayoutBoundary = newRelayoutBoundary;

    try {
      performLayout();
      assert(
        _size != null,
        'performLayout() on $runtimeType did not assign a valid size.',
      );
      _needsLayout = false;
    } catch (_) {
      _owner?.recordLayoutFailure(this);
      // Changed constraints must not make a failed clean node look cached.
      markNeedsLayout();
      rethrow;
    }
  }

  /// Subclasses override this method to execute their specific layout algorithm.
  ///
  /// Must set [size] to a valid size satisfying [constraints].
  void performLayout();

  /// Visits all direct layout children of this node.
  void visitChildren(void Function(LayoutNode child) visitor);

  @override
  String toString() => '$runtimeType(size: $_size, needsLayout: $_needsLayout)';
}
