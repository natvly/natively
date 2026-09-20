// Production dirty element queue for Natively engine.
//
// Conforms to docs/RUNTIME_LIFECYCLE.md, docs/PERFORMANCE_ARCHITECTURE.md,
// docs/MODULE_BOUNDARIES.md, and ARCHITECTURE.md.

import 'dart:collection';

import 'package:natively_framework/natively_framework.dart';

/// Production implementation of [ElementScheduler] for the Natively engine.
///
/// Ordering invariants:
/// - shallower dirty elements rebuild before deeper elements
/// - equal-depth elements preserve first-scheduled FIFO order
/// - duplicate scheduling coalesces
/// - unmounted/clean elements are skipped safely
/// - work scheduled during a flush is processed deterministically
///
/// Complexity:
/// - duplicate check: O(1)
/// - schedule/reschedule: O(log D + log B)
/// - pop next: O(log D + log B)
/// - full flush: O(n log n) worst case, avoiding repeated O(n) scans
///
/// `D` is the number of occupied depths and `B` is one depth bucket size.
class ProductionDirtyQueue implements ElementScheduler {
  ProductionDirtyQueue({this.onWorkScheduled});

  /// Optional callback invoked when work is scheduled on this queue.
  void Function()? onWorkScheduled;

  final SplayTreeMap<int, SplayTreeMap<int, Element>> _depthBuckets =
      SplayTreeMap<int, SplayTreeMap<int, Element>>();
  final Map<Element, _ScheduledElement> _scheduled = {};
  var _nextSequence = 0;
  bool _isFlushing = false;

  bool get isFlushing => _isFlushing;
  bool get hasScheduledWork => _scheduled.isNotEmpty;
  int get scheduledCount => _scheduled.length;

  @override
  void scheduleBuildFor(Element element) {
    if (_scheduled.containsKey(element)) return;
    final record = _ScheduledElement(
      depth: element.depth,
      sequence: _nextSequence++,
    );
    _scheduled[element] = record;
    _bucket(record.depth)[record.sequence] = element;
    onWorkScheduled?.call();
  }

  /// Re-buckets an already-scheduled element after framework-owned reparenting.
  ///
  /// The original schedule sequence is preserved so equal-depth FIFO remains
  /// based on first scheduling, not on the time of reparenting. Current Natively
  /// framework semantics do not reparent active Elements across parents, but
  /// this hook makes the production queue correct when that capability arrives.
  void rescheduleForDepthChange(Element element) {
    final record = _scheduled[element];
    if (record == null || record.depth == element.depth) return;
    _removeFromBucket(record.depth, record.sequence);
    final updated = _ScheduledElement(
      depth: element.depth,
      sequence: record.sequence,
    );
    _scheduled[element] = updated;
    _bucket(updated.depth)[updated.sequence] = element;
  }

  /// Flushes all scheduled dirty elements.
  ///
  /// Returns the number of elements that actually rebuilt. Returning the count
  /// lets the engine expose truthful optional metrics without timing hooks.
  int flush({int maxRebuilds = 1000}) {
    if (_isFlushing) {
      throw StateError(
        'ProductionDirtyQueue.flush() called reentrantly while already flushing.',
      );
    }

    var rebuilds = 0;
    _isFlushing = true;
    try {
      while (_scheduled.isNotEmpty) {
        final minDepth = _depthBuckets.firstKey()!;
        final bucket = _depthBuckets[minDepth]!;
        final sequence = bucket.firstKey()!;
        final element = bucket.remove(sequence)!;
        if (bucket.isEmpty) _depthBuckets.remove(minDepth);

        final record = _scheduled.remove(element)!;

        // Defensive self-healing for callers that changed a synthetic/test
        // Element depth without notifying the queue. An actual framework
        // reparent must call [rescheduleForDepthChange] at depth-change time so
        // a decrease cannot wait behind deeper buckets.
        if (element.depth != record.depth && element.mounted && element.dirty) {
          final updated = _ScheduledElement(
            depth: element.depth,
            sequence: record.sequence,
          );
          _scheduled[element] = updated;
          _bucket(updated.depth)[updated.sequence] = element;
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
          try {
            element.rebuild();
          } catch (_) {
            // Failed rebuilds remain pending. Preserve first-scheduled FIFO
            // ordering even if the failing rebuild changed depth or attempted
            // to reschedule itself before throwing.
            final replacement = _scheduled.remove(element);
            if (replacement != null) {
              _removeFromBucket(replacement.depth, replacement.sequence);
            }
            if (element.mounted && element.dirty) {
              final restored = _ScheduledElement(
                depth: element.depth,
                sequence: record.sequence,
              );
              _scheduled[element] = restored;
              _bucket(restored.depth)[restored.sequence] = element;
            }
            rethrow;
          }
        }
      }
      return rebuilds;
    } finally {
      _isFlushing = false;
    }
  }

  void clear() {
    _depthBuckets.clear();
    _scheduled.clear();
  }

  SplayTreeMap<int, Element> _bucket(int depth) =>
      _depthBuckets.putIfAbsent(depth, () => SplayTreeMap<int, Element>());

  void _removeFromBucket(int depth, int sequence) {
    final bucket = _depthBuckets[depth];
    if (bucket == null) return;
    bucket.remove(sequence);
    if (bucket.isEmpty) _depthBuckets.remove(depth);
  }
}

class _ScheduledElement {
  const _ScheduledElement({required this.depth, required this.sequence});

  final int depth;
  final int sequence;
}
