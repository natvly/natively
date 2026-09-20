// LayoutOwner implementation for Natively layout.
//
// Deterministic coordinator for dirty layout nodes.
// Conforms to docs/LAYOUT.md, docs/PERFORMANCE_ARCHITECTURE.md,
// and docs/MODULE_BOUNDARIES.md.

import 'dart:collection';

import 'layout_node.dart';

/// Coordinates layout execution and dirty-node flushing.
///
/// Dirty relayout boundaries are stored in depth buckets rather than repeatedly
/// scanning a list for the shallowest node.
class LayoutOwner {
  LayoutOwner({this.onNeedsLayout});

  /// Optional callback invoked when dirty layout work is scheduled.
  void Function()? onNeedsLayout;

  final SplayTreeMap<int, SplayTreeMap<int, LayoutNode>> _depthBuckets =
      SplayTreeMap<int, SplayTreeMap<int, LayoutNode>>();
  final Map<LayoutNode, _ScheduledLayoutNode> _scheduled = {};
  var _nextSequence = 0;

  LayoutNode? _rootNode;

  LayoutNode? get rootNode => _rootNode;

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

  bool get hasPendingLayout => _scheduled.isNotEmpty;
  int get pendingLayoutCount => _scheduled.length;

  void scheduleLayoutFor(LayoutNode node) {
    assert(node.owner == this);
    assert(node.needsLayout);
    if (_scheduled.containsKey(node)) return;

    // [onNeedsLayout] is a wake-up signal for the runtime, not a per-node
    // notification. Once any layout work is queued, additional dirty nodes are
    // consumed by the same flush. Emitting another wake-up for every entering
    // lazy child creates avoidable scheduler pressure during fast scrolling.
    final shouldWakeRuntime = _scheduled.isEmpty;
    final record = _ScheduledLayoutNode(
      depth: node.depth,
      sequence: _nextSequence++,
    );
    _scheduled[node] = record;
    _bucket(record.depth)[record.sequence] = node;
    if (shouldWakeRuntime) {
      onNeedsLayout?.call();
    }
  }

  /// Updates the queue position of a scheduled node whose tree depth changed.
  ///
  /// Called by [LayoutNode] during subtree depth propagation. The original
  /// schedule sequence is retained to preserve same-depth FIFO semantics.
  void rescheduleForDepthChange(LayoutNode node, {required int oldDepth}) {
    final record = _scheduled[node];
    if (record == null || record.depth == node.depth) return;
    assert(record.depth == oldDepth);
    _removeFromBucket(record.depth, record.sequence);
    final updated = _ScheduledLayoutNode(
      depth: node.depth,
      sequence: record.sequence,
    );
    _scheduled[node] = updated;
    _bucket(updated.depth)[updated.sequence] = node;
  }

  /// Flushes dirty layout nodes in deterministic shallowest-first order.
  ///
  /// Returns the number of nodes that actually executed layout.
  int flushLayout({int maxIterations = 1000}) {
    var iterations = 0;
    var laidOut = 0;
    while (_scheduled.isNotEmpty) {
      iterations++;
      if (iterations > maxIterations) {
        throw StateError(
          'LayoutOwner exceeded maximum layout iterations ($maxIterations). '
          'Possible unbounded layout cycle detected.',
        );
      }

      final minDepth = _depthBuckets.firstKey()!;
      final bucket = _depthBuckets[minDepth]!;
      final sequence = bucket.firstKey()!;
      final node = bucket.remove(sequence)!;
      if (bucket.isEmpty) _depthBuckets.remove(minDepth);
      final record = _scheduled.remove(node)!;

      if (node.depth != record.depth &&
          node.owner == this &&
          node.needsLayout) {
        final updated = _ScheduledLayoutNode(
          depth: node.depth,
          sequence: record.sequence,
        );
        _scheduled[node] = updated;
        _bucket(updated.depth)[updated.sequence] = node;
        continue;
      }

      if (node.needsLayout && node.owner == this) {
        assert(
          node.constraints != null,
          'Dirty node queued for layout has null constraints: $node',
        );
        try {
          node.layout(node.constraints!, parentUsesSize: true);
          laidOut++;
        } catch (_) {
          // A failed layout is still dirty work. Restore the same scheduling
          // sequence so a corrected hot-reload/rebuild can retry deterministically
          // instead of losing the relayout boundary and materialising stale or
          // unresolved geometry.
          if (node.owner == this && node.needsLayout) {
            final restored = _ScheduledLayoutNode(
              depth: node.depth,
              sequence: record.sequence,
            );
            _scheduled[node] = restored;
            _bucket(restored.depth)[restored.sequence] = node;
          }
          rethrow;
        }
      }
    }
    return laidOut;
  }

  SplayTreeMap<int, LayoutNode> _bucket(int depth) =>
      _depthBuckets.putIfAbsent(depth, () => SplayTreeMap<int, LayoutNode>());

  void _removeFromBucket(int depth, int sequence) {
    final bucket = _depthBuckets[depth];
    if (bucket == null) return;
    bucket.remove(sequence);
    if (bucket.isEmpty) _depthBuckets.remove(depth);
  }
}

class _ScheduledLayoutNode {
  const _ScheduledLayoutNode({required this.depth, required this.sequence});

  final int depth;
  final int sequence;
}
