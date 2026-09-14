// MeasurementCache implementation for Natively layout.
//
// Conforms to docs/LAYOUT.md, docs/PERFORMANCE_ARCHITECTURE.md (PERF-006),
// and ADR-0012.

import 'dart:collection';

import 'intrinsic_measurement.dart';

/// In-memory cache for native leaf intrinsic measurement results.
///
/// Keys are strictly [MeasurementRequest] instances that encapsulate all metric-affecting
/// inputs (text, font size, font weight, font style, font family, max width, etc.).
/// Render-only properties (such as color) are excluded by design.
class MeasurementCache {
  /// Creates a measurement cache with an optional [maxEntries] boundary.
  MeasurementCache({this.maxEntries = 1000}) {
    if (maxEntries <= 0) {
      throw ArgumentError.value(
        maxEntries,
        'maxEntries',
        'must be greater than zero',
      );
    }
  }

  /// Maximum number of cached measurement results before eviction.
  final int maxEntries;

  final LinkedHashMap<MeasurementRequest, MeasurementResult> _entries =
      LinkedHashMap<MeasurementRequest, MeasurementResult>();
  int _hits = 0;
  int _misses = 0;

  /// The number of cache hits recorded.
  int get hits => _hits;

  /// The number of cache misses recorded.
  int get misses => _misses;

  /// The current number of cached entries.
  int get count => _entries.length;

  /// Looks up a cached measurement for [request].
  ///
  /// Increments [hits] on hit, or [misses] on miss.
  MeasurementResult? get(MeasurementRequest request) {
    final result = _entries.remove(request);
    if (result != null) {
      // Promote on every hit so eviction is true least-recently-used rather
      // than insertion-order FIFO.
      _entries[request] = result;
      _hits++;
      return result;
    }
    _misses++;
    return null;
  }

  /// Stores a [result] for [request] in the cache.
  ///
  /// If the cache exceeds [maxEntries], the oldest entry is evicted.
  void put(MeasurementRequest request, MeasurementResult result) {
    // Updating an existing entry also promotes it to most-recently-used.
    _entries.remove(request);
    if (_entries.length >= maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    _entries[request] = result;
  }

  /// Whether the cache contains a result for [request].
  bool contains(MeasurementRequest request) => _entries.containsKey(request);

  /// Clears all cached results and resets hit/miss counters.
  void clear() {
    _entries.clear();
    _hits = 0;
    _misses = 0;
  }

  /// Resets hit and miss counters without evicting cached entries.
  void resetMetrics() {
    _hits = 0;
    _misses = 0;
  }
}

/// An [IntrinsicMeasurementService] that evaluates queries against a [MeasurementCache]
/// before delegating uncached requests to an underlying [delegate] service.
class CachedIntrinsicMeasurementService implements IntrinsicMeasurementService {
  /// Creates a cached intrinsic measurement service wrapping [delegate].
  CachedIntrinsicMeasurementService({
    required this.delegate,
    MeasurementCache? cache,
  }) : cache = cache ?? MeasurementCache();

  /// The underlying measurement service invoked on cache misses.
  final IntrinsicMeasurementService delegate;

  /// The active measurement cache.
  final MeasurementCache cache;

  @override
  MeasurementResult measure(MeasurementRequest request) {
    final cached = cache.get(request);
    if (cached != null) {
      return cached;
    }
    final result = delegate.measure(request);
    cache.put(request, result);
    return result;
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    if (requests.isEmpty) return const [];

    final results = List<MeasurementResult?>.filled(requests.length, null);

    // Deduplicate equal misses inside one batch. Large text trees often contain
    // repeated labels; identical requests must be measured once and fanned out.
    final missIndices = <MeasurementRequest, List<int>>{};

    for (var i = 0; i < requests.length; i++) {
      final req = requests[i];
      final cached = cache.get(req);
      if (cached != null) {
        results[i] = cached;
      } else {
        missIndices.putIfAbsent(req, () => <int>[]).add(i);
      }
    }

    if (missIndices.isNotEmpty) {
      final uniqueMisses = missIndices.keys.toList(growable: false);
      final fetched = delegate.measureBatch(uniqueMisses);
      if (fetched.length != uniqueMisses.length) {
        throw StateError(
          'Measurement service returned ${fetched.length} results for ${uniqueMisses.length} unique requests.',
        );
      }
      for (var j = 0; j < uniqueMisses.length; j++) {
        final req = uniqueMisses[j];
        final res = fetched[j];
        cache.put(req, res);
        for (final index in missIndices[req]!) {
          results[index] = res;
        }
      }
    }

    return results.cast<MeasurementResult>();
  }
}
