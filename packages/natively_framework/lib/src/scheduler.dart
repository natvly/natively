// In-memory deterministic scheduling contracts for Natively framework.

import 'element.dart';
import 'widget.dart';

/// The original failure and the widget path captured before mount cleanup.
/// The innermost widget is first.
typedef FrameworkBuildFailure = ({
  Object error,
  StackTrace stack,
  List<Widget> ancestry,
});

/// Scheduling delegate for dirty elements.
abstract interface class ElementScheduler {
  /// Schedules the given dirty [element] for rebuild.
  void scheduleBuildFor(Element element);

  /// Internal synchronous descendant completion during an approved layout callback.
  void runLayoutConfiguration(Element scopeRoot, void Function() configure);

  /// Records context while propagating the original exception to the owner.
  void recordBuildFailure(
    Object error,
    StackTrace stack,
    Element element, {
    Widget? child,
  });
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
  Element? _scopeRoot;
  bool _escapedScope = false;
  bool _transactionOpen = false;
  int _maximumRebuilds = 1000;
  int _transactionRebuilds = 0;

  @override
  void recordBuildFailure(
    Object error,
    StackTrace stack,
    Element element, {
    Widget? child,
  }) {}

  /// Shares one allowance across an ordinary drain and sequential layout scopes.
  void beginTransaction({int maxRebuilds = 1000}) {
    if (_transactionOpen || _isFlushing) {
      throw StateError('Recursive deterministic transaction.');
    }
    _transactionOpen = true;
    _maximumRebuilds = maxRebuilds;
    _transactionRebuilds = 0;
  }

  void endTransaction() => _transactionOpen = false;

  /// Whether the scheduler is currently in a [flush] loop.
  bool get isFlushing => _isFlushing;

  /// Whether any elements are currently scheduled for rebuild.
  bool get hasScheduledWork => _dirtyElements.isNotEmpty;

  /// The number of elements currently scheduled for rebuild.
  int get scheduledCount => _dirtyElements.length;

  @override
  void scheduleBuildFor(Element element) {
    if (_scopeRoot != null &&
        element.isActive &&
        !element.isActiveDescendantOf(_scopeRoot!)) {
      _escapedScope = true;
    }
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
    if (_isFlushing) {
      throw StateError('Recursive deterministic scheduler flush.');
    }
    final ownTransaction = !_transactionOpen;
    if (ownTransaction) beginTransaction(maxRebuilds: maxRebuilds);
    try {
      _drain();
    } finally {
      if (ownTransaction) endTransaction();
    }
  }

  @override
  void runLayoutConfiguration(Element scopeRoot, void Function() configure) {
    if (_isFlushing) throw StateError('Recursive layout configuration.');
    if (_dirtyElements.any(
      (element) =>
          element.isActive &&
          element.dirty &&
          !element.isActiveDescendantOf(scopeRoot),
    )) {
      throw StateError('Pending build outside configuration scope.');
    }
    _scopeRoot = scopeRoot;
    final ownTransaction = !_transactionOpen;
    if (ownTransaction) beginTransaction();
    _isFlushing = true;
    try {
      configure();
      _drain();
    } catch (_) {
      scopeRoot.scheduleDirtyDescendantsForRetry();
      rethrow;
    } finally {
      _isFlushing = false;
      _scopeRoot = null;
      _escapedScope = false;
      if (ownTransaction) endTransaction();
    }
  }

  void _drain() {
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

        if (_escapedScope) {
          throw StateError('Build escaped layout configuration scope.');
        }
        final element = _dirtyElements.first;
        if (element.isActive && element.dirty) {
          if (_transactionRebuilds >= _maximumRebuilds) {
            throw StateError(
              'DeterministicScheduler exceeded maximum rebuild limit '
              '($_maximumRebuilds). Possible unbounded rebuild loop detected.',
            );
          }
        }
        final sequence = _scheduleOrder.remove(element)!;
        _dirtyElements.removeAt(0);
        _scheduled.remove(element);
        if (element.isActive && element.dirty && !element.buildFailed) {
          _transactionRebuilds++;
          try {
            element.rebuild();
          } catch (_) {
            if (element.isActive && element.dirty) {
              if (_scheduled.add(element)) _dirtyElements.add(element);
              _scheduleOrder[element] = sequence;
            }
            rethrow;
          }
        }
      }
      if (_escapedScope) {
        throw StateError('Build escaped layout configuration scope.');
      }
    } finally {
      _isFlushing = false;
    }
  }
}
