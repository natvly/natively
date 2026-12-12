// MeasurementCache implementation for Natively layout.
//
// Conforms to docs/LAYOUT.md, docs/PERFORMANCE_ARCHITECTURE.md (PERF-006),
// and ADR-0012.

import 'dart:collection';

import 'intrinsic_measurement.dart';

/// In-memory cache for native leaf intrinsic measurement results.
///
/// Keys are closed, disjoint text/button/symbol [MeasurementKey] instances that encapsulate all metric-affecting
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

  final LinkedHashMap<MeasurementKey, MeasurementResult> _entries =
      LinkedHashMap<MeasurementKey, MeasurementResult>();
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
  MeasurementResult? get(MeasurementKey request) {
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
  void put(MeasurementKey request, MeasurementResult result) {
    // Updating an existing entry also promotes it to most-recently-used.
    _entries.remove(request);
    if (_entries.length >= maxEntries) {
      _entries.remove(_entries.keys.first);
    }
    _entries[request] = result;
  }

  /// Whether the cache contains a result for [request].
  bool contains(MeasurementKey request) => _entries.containsKey(request);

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
class CachedIntrinsicMeasurementService extends IntrinsicMeasurementService {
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
  double measureNavigationBar({
    required double width,
    required double maxHeight,
    required String configuration,
  }) => delegate.measureNavigationBar(
    width: width,
    maxHeight: maxHeight,
    configuration: configuration,
  );

  @override
  ConfiguredButtonMeasurementContext queryButtonContext() =>
      delegate.queryButtonContext();

  @override
  List<MeasurementResult> measureSwitchBatch(
    List<SwitchMeasurementRequest> requests,
  ) => _measureBatch(requests, delegate.measureSwitchBatch);

  @override
  List<MeasurementResult> measureSliderBatch(
    List<SliderMeasurementRequest> requests,
  ) => _measureBatch(requests, delegate.measureSliderBatch);

  @override
  List<MeasurementResult> measureLinearProgressBatch(
    List<LinearProgressMeasurementRequest> requests,
  ) => _measureBatch(requests, delegate.measureLinearProgressBatch);

  @override
  List<MeasurementResult> measureSegmentedButtonBatch(
    List<SegmentedButtonMeasurementRequest> requests,
  ) => _measureBatch(requests, delegate.measureSegmentedButtonBatch);

  @override
  List<MeasurementResult> measureListTileBatch(
    List<ListTileMeasurementRequest> requests,
  ) => _measureBatch(requests, delegate.measureListTileBatch);

  @override
  List<MeasurementResult> measureParagraphBatch(
    List<ParagraphMeasurementRequest> requests,
  ) => _measureBatch(requests, delegate.measureParagraphBatch);

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      measureBatch([request]).single;

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) =>
      _measureBatch(requests, delegate.measureBatch);

  @override
  MeasurementResult measureButton(ConfiguredButtonMeasurementRequest request) =>
      measureButtonBatch([request]).single;

  @override
  List<MeasurementResult> measureButtonBatch(
    List<ConfiguredButtonMeasurementRequest> requests,
  ) {
    for (final request in requests) {
      request.validate();
    }
    return _measureBatch(requests, delegate.measureButtonBatch);
  }

  @override
  List<MeasurementResult> measureSymbolBatch(
    List<SystemSymbolMeasurementRequest> requests,
  ) {
    for (final request in requests) {
      request.validate();
    }
    return _measureBatch(requests, delegate.measureSymbolBatch);
  }

  @override
  List<MeasurementResult> measureProgressBatch(
    List<ProgressIndicatorMeasurementRequest> requests,
  ) {
    for (final request in requests) {
      request.validate();
    }
    return _measureBatch(requests, (misses) {
      final results = delegate.measureProgressBatch(misses);
      if (results.length != misses.length) {
        throw StateError('Progress result count mismatch.');
      }
      for (var i = 0; i < results.length; i++) {
        misses[i].validateResult(results[i]);
      }
      return results;
    });
  }

  @override
  List<MeasurementResult> measureAppBarBatch(
    List<StaticAppBarMeasurementRequest> requests,
  ) {
    for (final request in requests) {
      request.validate();
    }
    return _measureBatch(requests, (misses) {
      final results = delegate.measureAppBarBatch(misses);
      if (results.length != misses.length) {
        throw StateError('AppBar result count mismatch.');
      }
      for (var i = 0; i < results.length; i++) {
        misses[i].validateResult(results[i]);
      }
      return results;
    });
  }

  List<MeasurementResult> _measureBatch<T extends MeasurementKey>(
    List<T> requests,
    List<MeasurementResult> Function(List<T>) fetch,
  ) {
    if (requests.isEmpty) return const [];

    final results = List<MeasurementResult?>.filled(requests.length, null);
    final missIndices = <T, List<int>>{};

    for (var i = 0; i < requests.length; i++) {
      final request = requests[i];
      final cached = cache.get(request);
      if (cached != null) {
        results[i] = cached;
      } else {
        missIndices.putIfAbsent(request, () => <int>[]).add(i);
      }
    }

    if (missIndices.isNotEmpty) {
      final uniqueMisses = missIndices.keys.toList(growable: false);
      final fetched = fetch(uniqueMisses);
      if (fetched.length != uniqueMisses.length) {
        throw StateError(
          'Measurement service returned ${fetched.length} results for '
          '${uniqueMisses.length} unique requests.',
        );
      }

      // Validate the whole miss batch before publishing any new cache entry.
      for (final result in fetched) {
        if (!result.size.width.isFinite ||
            result.size.width < 0 ||
            !result.size.height.isFinite ||
            result.size.height < 0 ||
            (result.baseline != null &&
                (!result.baseline!.isFinite || result.baseline! < 0))) {
          throw StateError('Invalid native intrinsic measurement result.');
        }
      }

      for (var j = 0; j < uniqueMisses.length; j++) {
        final request = uniqueMisses[j];
        final result = fetched[j];
        cache.put(request, result);
        for (final index in missIndices[request]!) {
          results[index] = result;
        }
      }
    }

    return results.cast<MeasurementResult>();
  }
}
