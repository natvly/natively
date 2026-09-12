// Production dirty element queue for Natively engine.
//
// Conforms to docs/RUNTIME_LIFECYCLE.md, docs/PERFORMANCE_ARCHITECTURE.md,
// docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

import 'dart:collection';

import 'package:natively_framework/natively_framework.dart';

/// Production implementation of [ElementScheduler] for the Natively engine.
///
/// Manages elements needing rebuild with deterministic ordering:
/// - Shallower dirty elements (lower [Element.depth]) are rebuilt before deeper elements.
/// - Elements with identical depths preserve FIFO (first-scheduled) order.
/// - Duplicate requests for the same element coalesce in $O(1)$.
/// - Elements unmounted or inactive before their turn are skipped safely.
/// - Elements dirtied during a flush are handled deterministically.
/// - Uncontrolled rebuild loops are detected and rejected via [maxRebuilds].
///
/// Complexity:
/// - Scheduling: $O(\log D)$ where $D$ is the number of distinct tree depths.
/// - Flushing: $O(n \log D)$ total across $n$ dirty elements, completely avoiding
///   the $O(n^2)$ linear scans of naive list-based queues.
class ProductionDirtyQueue implements ElementScheduler {
  final SplayTreeMap<int, ListQueue<Element>> _depthBuckets =
      SplayTreeMap<int, ListQueue<Element>>();
  final Set<Element> _scheduled = <Element>{};
  var _scheduledCount = 0;
  bool _isFlushing = false;

  /// Whether the queue is currently in a flush loop.
  bool get isFlushing => _isFlushing;

  /// Whether any elements are currently queued for rebuild.
  bool get hasScheduledWork => _scheduledCount > 0;

  /// Number of elements currently scheduled in the queue.
  int get scheduledCount => _scheduledCount;

  @override
  void scheduleBuildFor(Element element) {
    if (_scheduled.add(element)) {
      _depthBuckets
          .putIfAbsent(element.depth, () => ListQueue<Element>())
          .addLast(element);
      _scheduledCount++;
    }
  }

  /// Flushes scheduled dirty elements in deterministic order.
  ///
  /// Rebuilds shallowest elements first, breaking ties using first-scheduled FIFO order.
  /// Skips elements that were unmounted or cleaned by an ancestor rebuild.
  void flush({int maxRebuilds = 1000}) {
    if (_isFlushing) {
      throw StateError(
        'ProductionDirtyQueue.flush() called reentrantly while already flushing.',
      );
    }

    var rebuilds = 0;
    _isFlushing = true;
    try {
      while (_scheduledCount > 0) {
        final minDepth = _depthBuckets.firstKey()!;
        final bucket = _depthBuckets[minDepth]!;
        final element = bucket.removeFirst();
        if (bucket.isEmpty) {
          _depthBuckets.remove(minDepth);
        }
        _scheduled.remove(element);
        _scheduledCount--;

        // If the element's depth increased while queued (e.g. reparented by an
        // ancestor rebuild), re-insert it into its updated depth bucket to preserve
        // the shallower-first invariant.
        if (element.depth > minDepth && element.mounted && element.dirty) {
          _scheduled.add(element);
          _depthBuckets
              .putIfAbsent(element.depth, () => ListQueue<Element>())
              .addLast(element);
          _scheduledCount++;
          continue;
        }

        if (element.mounted && element.dirty) {
          rebuilds++;
          if (rebuilds > maxRebuilds) {
            throw StateError(
              'ProductionDirtyQueue exceeded maximum rebuild limit ($maxRebuilds). '
              'Possible circular setState loop detected.',
            );
          }
          element.rebuild();
        }
      }
    } finally {
      _isFlushing = false;
    }
  }

  /// Clears all scheduled elements (used during hot restart or engine disposal).
  void clear() {
    _depthBuckets.clear();
    _scheduled.clear();
    _scheduledCount = 0;
  }
}
