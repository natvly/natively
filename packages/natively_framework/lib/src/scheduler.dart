// In-memory deterministic scheduling contracts for Natively framework.

import 'element.dart';

/// Scheduling delegate for dirty elements.
abstract interface class ElementScheduler {
  /// Schedules the given dirty [element] for rebuild.
  void scheduleBuildFor(Element element);
}

/// A deterministic in-memory scheduler used by Phase 1 lifecycle tests.
///
/// This is not a production frame scheduler. It processes dirty elements in a
/// stable order: shallower elements first, then first-scheduled order for
/// elements at the same depth.
class DeterministicScheduler implements ElementScheduler {
  final List<Element> _dirtyElements = [];
  final Set<Element> _scheduled = {};
  final Map<Element, int> _scheduleOrder = {};
  var _nextScheduleOrder = 0;
  bool _isFlushing = false;

  /// Whether the scheduler is currently in a [flush] loop.
  bool get isFlushing => _isFlushing;

  /// Whether any elements are currently scheduled for rebuild.
  bool get hasScheduledWork => _dirtyElements.isNotEmpty;

  /// The number of elements currently scheduled for rebuild.
  int get scheduledCount => _dirtyElements.length;

  @override
  void scheduleBuildFor(Element element) {
    if (_scheduled.add(element)) {
      _dirtyElements.add(element);
      _scheduleOrder[element] = _nextScheduleOrder++;
    }
  }

  /// Flushes scheduled dirty elements until the queue is empty.
  ///
  /// [maxRebuilds] is a safety limit on the total number of rebuilds performed
  /// by one flush call. Elements dirtied while another element rebuilds are
  /// processed in the same flush according to the deterministic ordering rule.
  void flush({int maxRebuilds = 1000}) {
    var rebuilds = 0;
    _isFlushing = true;
    try {
      while (_dirtyElements.isNotEmpty) {
        _dirtyElements.sort((a, b) {
          final depthComparison = a.depth.compareTo(b.depth);
          if (depthComparison != 0) {
            return depthComparison;
          }
          return _scheduleOrder[a]!.compareTo(_scheduleOrder[b]!);
        });

        final element = _dirtyElements.first;
        final shouldRebuild = element.mounted && element.dirty;
        if (shouldRebuild && rebuilds >= maxRebuilds) {
          throw StateError(
            'DeterministicScheduler exceeded maximum rebuild limit '
            '($maxRebuilds). Possible unbounded rebuild loop detected.',
          );
        }

        _dirtyElements.removeAt(0);
        _scheduled.remove(element);
        _scheduleOrder.remove(element);

        if (shouldRebuild) {
          rebuilds++;
          element.rebuild();
        }
      }
    } finally {
      _isFlushing = false;
    }
  }
}
