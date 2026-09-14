import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:test/test.dart';

void main() {
  group('MeasurementCache', () {
    test('rejects non-positive capacity', () {
      for (final capacity in [0, -1]) {
        expect(
          () => MeasurementCache(maxEntries: capacity),
          throwsArgumentError,
        );
      }
    });

    test('replacing an entry promotes it without evicting another entry', () {
      final cache = MeasurementCache(maxEntries: 2);
      const a = MeasurementRequest(content: 'a');
      const b = MeasurementRequest(content: 'b');
      const c = MeasurementRequest(content: 'c');
      const first = MeasurementResult(size: Size(10, 10));
      const replacement = MeasurementResult(size: Size(20, 10));
      cache.put(a, first);
      cache.put(b, first);
      cache.put(a, replacement);
      expect(cache.count, 2);
      expect(cache.contains(b), isTrue);
      cache.put(c, first);
      expect(cache.contains(b), isFalse);
      expect(cache.get(a), replacement);
    });

    test('canonicalises unspecified metric defaults in cache identity', () {
      const implicit = MeasurementRequest(content: 'Same');
      const explicit = MeasurementRequest(
        content: 'Same',
        fontSize: 14.0,
        fontWeight: FontWeight.normal,
        fontStyle: FontStyle.normal,
      );

      expect(implicit, explicit);
      expect(implicit.hashCode, explicit.hashCode);
      expect(implicit.textMetricsIdentity, explicit.textMetricsIdentity);
    });

    test('tracks hits, misses, and count accurately', () {
      final cache = MeasurementCache(maxEntries: 10);
      const req1 = MeasurementRequest(content: 'Text 1', fontSize: 16.0);
      const req2 = MeasurementRequest(content: 'Text 2', fontSize: 16.0);

      expect(cache.get(req1), isNull);
      expect(cache.misses, 1);
      expect(cache.hits, 0);

      cache.put(req1, const MeasurementResult(size: Size(50.0, 20.0)));
      expect(cache.count, 1);
      expect(cache.contains(req1), isTrue);
      expect(cache.contains(req2), isFalse);

      final hitResult = cache.get(req1);
      expect(hitResult, const MeasurementResult(size: Size(50.0, 20.0)));
      expect(cache.hits, 1);
      expect(cache.misses, 1);

      cache.resetMetrics();
      expect(cache.hits, 0);
      expect(cache.misses, 0);

      cache.clear();
      expect(cache.count, 0);
      expect(cache.get(req1), isNull);
      expect(cache.misses, 1);
    });

    test('evicts oldest entries when capacity is exceeded', () {
      final cache = MeasurementCache(maxEntries: 2);
      const req1 = MeasurementRequest(content: '1');
      const req2 = MeasurementRequest(content: '2');
      const req3 = MeasurementRequest(content: '3');

      cache.put(req1, const MeasurementResult(size: Size(10.0, 10.0)));
      cache.put(req2, const MeasurementResult(size: Size(20.0, 20.0)));
      expect(cache.count, 2);

      cache.put(req3, const MeasurementResult(size: Size(30.0, 30.0)));
      expect(cache.count, 2);
      expect(cache.contains(req1), isFalse); // Oldest evicted
      expect(cache.contains(req2), isTrue);
      expect(cache.contains(req3), isTrue);
    });

    test('promotes cache hits so eviction is true LRU', () {
      final cache = MeasurementCache(maxEntries: 2);
      const req1 = MeasurementRequest(content: '1');
      const req2 = MeasurementRequest(content: '2');
      const req3 = MeasurementRequest(content: '3');

      cache.put(req1, const MeasurementResult(size: Size(10.0, 10.0)));
      cache.put(req2, const MeasurementResult(size: Size(20.0, 20.0)));

      // Touch req1 so req2 becomes least-recently-used.
      expect(cache.get(req1), isNotNull);
      cache.put(req3, const MeasurementResult(size: Size(30.0, 30.0)));

      expect(cache.contains(req1), isTrue);
      expect(cache.contains(req2), isFalse);
      expect(cache.contains(req3), isTrue);
    });
  });

  group('CachedIntrinsicMeasurementService', () {
    test('serves cache hits without invoking delegate', () {
      final fake = FakeIntrinsicMeasurementService();
      var delegateCalls = 0;
      fake.setHandler((req) {
        delegateCalls++;
        return MeasurementResult(size: Size(req.content.length * 10.0, 20.0));
      });

      final cachedService = CachedIntrinsicMeasurementService(delegate: fake);
      const req = MeasurementRequest(
        content: 'Hello',
        fontSize: 16.0,
        fontWeight: FontWeight.bold,
      );

      // First call: cache miss, delegate called
      final res1 = cachedService.measure(req);
      expect(res1.size, const Size(50.0, 20.0));
      expect(delegateCalls, 1);
      expect(cachedService.cache.hits, 0);
      expect(cachedService.cache.misses, 1);

      // Second call: cache hit, delegate NOT called
      final res2 = cachedService.measure(req);
      expect(res2.size, const Size(50.0, 20.0));
      expect(delegateCalls, 1); // Remains 1!
      expect(cachedService.cache.hits, 1);
    });

    test('deduplicates identical uncached requests within one batch', () {
      final fake = FakeIntrinsicMeasurementService();
      final requestedBatches = <List<MeasurementRequest>>[];
      fake.setHandler((req) {
        return MeasurementResult(size: Size(req.content.length * 10.0, 20.0));
      });
      final trackingDelegate = _TrackingMeasurementService(
        fake,
        requestedBatches,
      );
      final cachedService = CachedIntrinsicMeasurementService(
        delegate: trackingDelegate,
      );

      const repeated = MeasurementRequest(content: 'Same');
      const unique = MeasurementRequest(content: 'Different');
      final results = cachedService.measureBatch([
        repeated,
        repeated,
        unique,
        repeated,
      ]);

      expect(results.length, 4);
      expect(requestedBatches.length, 1);
      expect(requestedBatches.single, [repeated, unique]);
      expect(results[0], results[1]);
      expect(results[0], results[3]);
    });
    test('batches only uncached misses in measureBatch', () {
      final fake = FakeIntrinsicMeasurementService();
      final requestedBatches = <List<MeasurementRequest>>[];
      fake.setHandler((req) {
        return MeasurementResult(size: Size(req.content.length * 10.0, 20.0));
      });

      final cache = MeasurementCache();
      const reqA = MeasurementRequest(content: 'A');
      const reqB = MeasurementRequest(content: 'BB');
      const reqC = MeasurementRequest(content: 'CCC');

      // Pre-seed reqB in cache
      cache.put(reqB, const MeasurementResult(size: Size(20.0, 20.0)));

      final trackingDelegate = _TrackingMeasurementService(
        fake,
        requestedBatches,
      );
      final cachedService = CachedIntrinsicMeasurementService(
        delegate: trackingDelegate,
        cache: cache,
      );

      final results = cachedService.measureBatch([reqA, reqB, reqC]);
      expect(results.length, 3);
      expect(results[0].size, const Size(10.0, 20.0)); // From delegate
      expect(results[1].size, const Size(20.0, 20.0)); // From cache
      expect(results[2].size, const Size(30.0, 20.0)); // From delegate

      // The delegate received ONLY the misses: [reqA, reqC]
      expect(requestedBatches.length, 1);
      expect(requestedBatches[0], [reqA, reqC]);

      // Now all are cached: subsequent batch call results in ZERO delegate calls
      requestedBatches.clear();
      final results2 = cachedService.measureBatch([reqA, reqB, reqC]);
      expect(results2.length, 3);
      expect(requestedBatches, isEmpty); // Zero delegate calls!
    });
  });
}

class _TrackingMeasurementService implements IntrinsicMeasurementService {
  _TrackingMeasurementService(this.delegate, this.recordedBatches);

  final IntrinsicMeasurementService delegate;
  final List<List<MeasurementRequest>> recordedBatches;

  @override
  MeasurementResult measure(MeasurementRequest request) =>
      delegate.measure(request);

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    recordedBatches.add(List.of(requests));
    return delegate.measureBatch(requests);
  }
}
