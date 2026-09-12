// Production dirty element queue for Natively engine.
//
// Conforms to docs/RUNTIME_LIFECYCLE.md, docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

import 'package:natively_framework/natively_framework.dart';

/// Production implementation of [ElementScheduler] for the Natively engine.
///
/// Manages elements needing rebuild with deterministic ordering:
/// - Shallower dirty elements (lower [Element.depth]) are rebuilt before deeper elements.
/// - Elements with identical depths preserve FIFO (first-scheduled) order.
/// - Duplicate requests for the same element coalesce.
/// - Elements unmounted or inactive before their turn are skipped safely.
/// - Elements dirtied during a flush are handled deterministically.
/// - Uncontrolled rebuild loops are detected and rejected via [maxRebuilds].
class ProductionDirtyQueue implements ElementScheduler {
  final List<Element> _dirtyElements = [];
  final Set<Element> _scheduled = {};
  final Map<Element, int> _scheduleOrder = {};
  var _nextScheduleOrder = 0;
  bool _isFlushing = false;

  /// Whether the queue is currently in a flush loop.
  bool get isFlushing => _isFlushing;

  /// Whether any elements are currently queued for rebuild.
  bool get hasScheduledWork => _dirtyElements.isNotEmpty;

  /// Number of elements currently scheduled in the queue.
  int get scheduledCount => _dirtyElements.length;

  @override
  void scheduleBuildFor(Element element) {
    if (_scheduled.add(element)) {
      _dirtyElements.add(element);
      _scheduleOrder[element] = _nextScheduleOrder++;
    }
  }

  /// Flushes scheduled dirty elements in deterministic order.
  ///
  /// Rebuilds shallowest elements first, breaking ties using first-scheduled order.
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
      while (_dirtyElements.isNotEmpty) {
        // Select shallowest element; tie-break by insertion order
        var nextIndex = 0;
        for (var i = 1; i < _dirtyElements.length; i++) {
          final candidate = _dirtyElements[i];
          final current = _dirtyElements[nextIndex];
          if (candidate.depth < current.depth) {
            nextIndex = i;
          } else if (candidate.depth == current.depth &&
              _scheduleOrder[candidate]! < _scheduleOrder[current]!) {
            nextIndex = i;
          }
        }

        final element = _dirtyElements.removeAt(nextIndex);
        _scheduled.remove(element);
        _scheduleOrder.remove(element);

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
    _dirtyElements.clear();
    _scheduled.clear();
    _scheduleOrder.clear();
    _nextScheduleOrder = 0;
  }
}
