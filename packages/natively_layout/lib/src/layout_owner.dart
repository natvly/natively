// LayoutOwner implementation for Natively layout.
//
// Deterministic coordinator for dirty layout nodes.
// Conforms to docs/LAYOUT.md, docs/PERFORMANCE_ARCHITECTURE.md,
// and docs/MODULE_BOUNDARIES.md.

import 'dart:collection';

import 'box_constraints.dart';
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
  bool _isFlushing = false;
  LayoutNode? _flushScope;
  LayoutNode? _failedNode;

  /// The innermost layout node that threw during the most recent drain.
  LayoutNode? get failedNode => _failedNode;

  void recordLayoutFailure(LayoutNode node) {
    if (_isFlushing) _failedNode ??= node;
  }

  LayoutNode? _rootNode;
  BoxConstraints? _stagedRootConstraints;

  LayoutNode? get rootNode => _rootNode;

  set rootNode(LayoutNode? value) {
    if (_rootNode == value) return;
    if (_rootNode != null) {
      _rootNode!.detach();
    }
    _stagedRootConstraints = null;
    _rootNode = value;
    if (_rootNode != null) {
      _rootNode!.attach(this);
    }
  }

  bool get hasPendingLayout => _scheduled.isNotEmpty;
  int get pendingLayoutCount => _scheduled.length;

  bool hasWorkAffecting(LayoutNode scope) =>
      _stagedRootConstraints != null ||
      _scheduled.keys.any(
        (node) =>
            identical(node.owner, this) &&
            node.needsLayout &&
            (_inside(node, scope) || _inside(scope, node)),
      );

  /// Whether the ordinary layout drain can run without leaving [scope].
  bool workIsConfinedTo(LayoutNode scope) =>
      !_isFlushing &&
      _stagedRootConstraints == null &&
      identical(scope.owner, this) &&
      _scheduled.keys.every(
        (node) =>
            node.owner != this || !node.needsLayout || _inside(node, scope),
      );

  static bool _inside(LayoutNode node, LayoutNode scope) {
    for (
      LayoutNode? current = node;
      current != null;
      current = current.parent
    ) {
      if (identical(current, scope)) return true;
    }
    return false;
  }

  /// Stages the latest finite viewport for the canonical layout step.
  ///
  /// First layout has no prior constraints. Failed requests remain staged until
  /// successful root layout; staging never executes or publishes geometry.
  void stageRootConstraints(BoxConstraints constraints) {
    if (_isFlushing) {
      throw StateError('Cannot stage root constraints during layout.');
    }
    final root = _rootNode;
    if (root == null || root.owner != this) {
      throw StateError('Root constraints require an attached root.');
    }
    if (!constraints.isNormalized ||
        !constraints.hasBoundedWidth ||
        !constraints.hasBoundedHeight) {
      throw ArgumentError.value(
        constraints,
        'constraints',
        'Finite root constraints required',
      );
    }
    if (_stagedRootConstraints == null && root.constraints == constraints) {
      return;
    }

    _stagedRootConstraints = constraints;
    root.markNeedsLayout();
    // A newly attached root is already dirty but has no relayout boundary yet.
    scheduleLayoutFor(root);
  }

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
    // A normal drain consumes this record itself. Scoped preparation cannot
    // consume escaped work, which still needs the ordinary wake-up.
    final scope = _flushScope;
    final escaped = scope != null && !_inside(node, scope);
    if (escaped || (shouldWakeRuntime && !_isFlushing)) {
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
  int flushLayout({int maxIterations = 1000, LayoutNode? scope}) {
    if (_isFlushing) {
      throw StateError('LayoutOwner.flushLayout called reentrantly.');
    }
    _failedNode = null;
    _isFlushing = true;
    _flushScope = scope;
    try {
      return _flushLayout(maxIterations, scope);
    } finally {
      _isFlushing = false;
      _flushScope = null;
    }
  }

  int _flushLayout(int maxIterations, LayoutNode? scope) {
    var iterations = 0;
    var laidOut = 0;
    while (_scheduled.isNotEmpty) {
      if (scope != null &&
          (_stagedRootConstraints != null ||
              _scheduled.keys.any(
                (node) =>
                    node.owner == this &&
                    node.needsLayout &&
                    !_inside(node, scope),
              ))) {
        throw StateError('Layout escaped the admitted subtree.');
      }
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
        final staged = identical(node, _rootNode)
            ? _stagedRootConstraints
            : null;
        final constraints = staged ?? node.constraints;
        try {
          if (constraints == null) {
            throw StateError('Dirty layout node has no constraints: $node');
          }
          node.layout(constraints, parentUsesSize: true);
          if (staged != null && identical(_stagedRootConstraints, staged)) {
            _stagedRootConstraints = null;
          }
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
