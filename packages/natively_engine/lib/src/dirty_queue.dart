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
  bool _transactionOpen = false;
  bool _layoutConfigurationAllowed = false;
  int _maximumRebuilds = 1000;
  int _transactionRebuilds = 0;
  Element? _scopeRoot;
  bool _escapedScope = false;

  int get transactionRebuilds => _transactionRebuilds;

  /// Engine-owned permission and allowance; never reset for individual scopes.
  void beginTransaction(int maxRebuilds) {
    if (_transactionOpen || _isFlushing) {
      throw StateError('Recursive queue transaction.');
    }
    _transactionOpen = true;
    _maximumRebuilds = maxRebuilds;
    _transactionRebuilds = 0;
  }

  void permitLayoutConfiguration(bool allowed) {
    if (!_transactionOpen) throw StateError('No queue transaction.');
    _layoutConfigurationAllowed = allowed;
  }

  void endTransaction() {
    _layoutConfigurationAllowed = false;
    _transactionOpen = false;
  }

  /// Prunes consumed/inactive records before the engine's publication boundary.
  bool get hasLiveScheduledWork {
    for (final element in _scheduled.keys.toList()) {
      if (!element.isActive || !element.dirty) {
        final record = _scheduled.remove(element)!;
        _removeFromBucket(record.depth, record.sequence);
      }
    }
    return _scheduled.isNotEmpty;
  }

  @override
  void runLayoutConfiguration(Element scopeRoot, void Function() configure) {
    if (!_layoutConfigurationAllowed || _isFlushing) {
      throw StateError(
        'Layout configuration outside permitted layout or reentrantly.',
      );
    }
    if (hasLiveScheduledWork &&
        _scheduled.keys.any(
          (element) => !element.isActiveDescendantOf(scopeRoot),
        )) {
      throw StateError('Pending builds outside layout configuration scope.');
    }
    _scopeRoot = scopeRoot;
    _escapedScope = false;
    _isFlushing = true;
    try {
      configure();
      _drain();
    } catch (_) {
      scopeRoot.scheduleDirtyDescendantsForRetry();
      onWorkScheduled?.call();
      rethrow;
    } finally {
      _isFlushing = false;
      _scopeRoot = null;
      _escapedScope = false;
    }
  }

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
    final scope = _scopeRoot;
    if (scope != null &&
        element.isActive &&
        !element.isActiveDescendantOf(scope)) {
      _escapedScope = true;
    }
    if (scope == null || _escapedScope) onWorkScheduled?.call();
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

    final ownTransaction = !_transactionOpen;
    if (ownTransaction) beginTransaction(maxRebuilds);
    final before = _transactionRebuilds;
    _isFlushing = true;
    try {
      _drain();
      return _transactionRebuilds - before;
    } finally {
      _isFlushing = false;
      if (ownTransaction) endTransaction();
    }
  }

  void _drain() {
    while (_scheduled.isNotEmpty) {
      // Let the notifying/build callback finish, then reject escaped work.
      if (_escapedScope) {
        throw StateError('Build escaped layout configuration scope.');
      }
      final minDepth = _depthBuckets.firstKey()!;
      final bucket = _depthBuckets[minDepth]!;
      final sequence = bucket.firstKey()!;
      final element = bucket[sequence]!;
      final record = _scheduled[element]!;

      if (element.isActive && element.dirty) {
        if (_scopeRoot != null && !element.isActiveDescendantOf(_scopeRoot!)) {
          throw StateError('Build outside layout configuration scope.');
        }
        if (element.depth != record.depth) {
          rescheduleForDepthChange(element);
          continue;
        }
        // Preserve the unprocessed record and its FIFO sequence on exhaustion.
        if (_transactionRebuilds >= _maximumRebuilds) {
          throw StateError(
            'ProductionDirtyQueue exceeded maximum rebuild limit '
            '($_maximumRebuilds). Possible circular setState loop detected.',
          );
        }
      }
      _removeFromBucket(record.depth, record.sequence);
      _scheduled.remove(element);
      if (!element.isActive || !element.dirty) continue;

      _transactionRebuilds++;
      try {
        element.rebuild();
      } catch (_) {
        final replacement = _scheduled.remove(element);
        if (replacement != null) {
          _removeFromBucket(replacement.depth, replacement.sequence);
        }
        if (element.isActive && element.dirty) {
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
    if (_escapedScope) {
      throw StateError('Build escaped layout configuration scope.');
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
