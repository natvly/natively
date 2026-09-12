// LayoutOwner implementation for Natively layout.
//
// In-memory deterministic coordinator for dirty layout nodes.
// Conforms to docs/LAYOUT.md and docs/MODULE_BOUNDARIES.md.

import 'layout_node.dart';

/// Coordinates in-memory layout execution and dirty node flushing.
///
/// This is a deterministic in-memory scheduler/owner used for layout testing
/// and tree management in Phase 2. Production engine integration belongs to Phase 3.
class LayoutOwner {
  final List<LayoutNode> _nodesNeedingLayout = [];

  LayoutNode? _rootNode;

  /// The root node of the layout tree managed by this owner.
  LayoutNode? get rootNode => _rootNode;

  /// Sets the root node of the layout tree.
  set rootNode(LayoutNode? value) {
    if (_rootNode == value) return;
    if (_rootNode != null) {
      _rootNode!.detach();
    }
    _rootNode = value;
    if (_rootNode != null) {
      _rootNode!.attach(this);
    }
  }

  /// Whether any nodes are currently queued for layout.
  bool get hasPendingLayout => _nodesNeedingLayout.isNotEmpty;

  /// The count of nodes currently queued for layout.
  int get pendingLayoutCount => _nodesNeedingLayout.length;

  /// Queues a node that has been marked dirty for relayout.
  void scheduleLayoutFor(LayoutNode node) {
    assert(node.owner == this);
    assert(node.needsLayout);
    if (!_nodesNeedingLayout.contains(node)) {
      _nodesNeedingLayout.add(node);
    }
  }

  /// Flushes all dirty layout nodes in deterministic order.
  ///
  /// Processes nodes in order of tree depth (shallowest first). This guarantees
  /// that an ancestor relayout boundary is laid out before its dirty descendants,
  /// avoiding redundant descendant layouts.
  void flushLayout({int maxIterations = 1000}) {
    var iterations = 0;
    while (_nodesNeedingLayout.isNotEmpty) {
      iterations++;
      if (iterations > maxIterations) {
        throw StateError(
          'LayoutOwner exceeded maximum layout iterations ($maxIterations). '
          'Possible unbounded layout cycle detected.',
        );
      }

      // Select the shallowest node without sorting the queue. When multiple
      // nodes share a depth, keeping the earliest queued index preserves
      // deterministic first-scheduled ordering.
      var nextIndex = 0;
      for (var index = 1; index < _nodesNeedingLayout.length; index++) {
        if (_nodesNeedingLayout[index].depth <
            _nodesNeedingLayout[nextIndex].depth) {
          nextIndex = index;
        }
      }

      final node = _nodesNeedingLayout.removeAt(nextIndex);
      if (node.needsLayout && node.owner == this) {
        assert(
          node.constraints != null,
          'Dirty node queued for layout has null constraints: $node',
        );
        node.layout(node.constraints!, parentUsesSize: true);
      }
    }
  }
}
