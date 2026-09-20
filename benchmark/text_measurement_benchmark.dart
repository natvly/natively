// Phase 6 Native Text Measurement & Foundational Styling Benchmark.
//
// Conforms to Section 22 of Phase 6 specification and ADR-0012.
// Evaluates:
//   - 1 Text cache miss
//   - 1 Text cache hit
//   - 100 identical cache hits
//   - 1,000 identical cache hits
//   - 100 unique uncached measurements
//   - Batched uncached measurements
//   - Measurement-affecting style change (fontSize)
//   - Render-only color change (zero measurement)
//
// Separates:
//   - Dart cache/identity cost
//   - Binary wire encoding/decoding cost
//   - Synthetic cache/batch service overhead
//
// IMPORTANT: cache miss/hit timings below use a fake Dart delegate. They do not
// measure FFI, UIKit/CoreText, or Android text-layout execution time. Binary
// wire encoding/decoding is measured separately.

import 'dart:io';
import 'dart:typed_data';

import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:natively_widgets/natively_widgets.dart';

class _FakeMeasurementDelegate implements IntrinsicMeasurementService {
  int crossings = 0;
  int leavesMeasured = 0;

  @override
  MeasurementResult measure(MeasurementRequest request) {
    crossings++;
    leavesMeasured++;
    return MeasurementResult(
      size: Size(
        request.content.length * (request.fontSize * 0.5),
        request.fontSize * 1.2,
      ),
    );
  }

  @override
  List<MeasurementResult> measureBatch(List<MeasurementRequest> requests) {
    crossings++;
    leavesMeasured += requests.length;
    return requests.map((req) {
      return MeasurementResult(
        size: Size(
          req.content.length * (req.fontSize * 0.5),
          req.fontSize * 1.2,
        ),
      );
    }).toList();
  }

  void reset() {
    crossings = 0;
    leavesMeasured = 0;
  }
}

class _TimingResult {
  _TimingResult({
    required this.p50Us,
    required this.p95Us,
    required this.crossings,
    required this.cacheHits,
    required this.cacheMisses,
  });

  final double p50Us;
  final double p95Us;
  final int crossings;
  final int cacheHits;
  final int cacheMisses;

  @override
  String toString() =>
      'p50: ${p50Us.toStringAsFixed(2).padLeft(7)} μs | '
      'p95: ${p95Us.toStringAsFixed(2).padLeft(7)} μs | '
      'crossings: ${crossings.toString().padLeft(3)} | '
      'hits: ${cacheHits.toString().padLeft(5)} | '
      'misses: ${cacheMisses.toString().padLeft(4)}';
}

_TimingResult _measureWorkload({
  required void Function() fn,
  required void Function() resetCounters,
  required int Function() getCrossings,
  required int Function() getHits,
  required int Function() getMisses,
  int warmupIterations = 50,
  int benchmarkIterations = 200,
}) {
  // Warmup
  for (var i = 0; i < warmupIterations; i++) {
    fn();
  }

  resetCounters();
  final durations = <int>[];

  for (var i = 0; i < benchmarkIterations; i++) {
    final sw = Stopwatch()..start();
    fn();
    sw.stop();
    durations.add(sw.elapsedMicroseconds);
  }

  durations.sort();
  final p50 = durations[(durations.length * 0.5).floor()].toDouble();
  final p95 = durations[(durations.length * 0.95).floor()].toDouble();

  return _TimingResult(
    p50Us: p50,
    p95Us: p95,
    crossings: getCrossings(),
    cacheHits: getHits(),
    cacheMisses: getMisses(),
  );
}

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Phase 6 Text Measurement & Foundational Styling Benchmark');
  stdout.writeln('========================================================\n');

  final delegate = _FakeMeasurementDelegate();
  final cache = MeasurementCache();
  final cachedService = CachedIntrinsicMeasurementService(
    delegate: delegate,
    cache: cache,
  );

  const singleRequest = MeasurementRequest(
    content: 'The quick brown fox jumps over the lazy dog',
    fontSize: 16.0,
  );

  stdout.writeln(
    '--- 1. Measurement Cache & Synthetic Delegate Crossing Overhead ---',
  );

  // 1. Single Text Cache Miss
  final missResult = _measureWorkload(
    fn: () {
      cache.clear();
      cachedService.measure(singleRequest);
    },
    resetCounters: () {
      delegate.reset();
      cache.resetMetrics();
    },
    getCrossings: () => delegate.crossings,
    getHits: () => cache.hits,
    getMisses: () => cache.misses,
  );
  stdout.writeln('  1 Text cache miss:              $missResult');

  // Populate cache for hit testing
  cachedService.measure(singleRequest);

  // 2. Single Text Cache Hit
  final hitResult = _measureWorkload(
    fn: () {
      cachedService.measure(singleRequest);
    },
    resetCounters: () {
      delegate.reset();
      cache.resetMetrics();
    },
    getCrossings: () => delegate.crossings,
    getHits: () => cache.hits,
    getMisses: () => cache.misses,
  );
  stdout.writeln('  1 Text cache hit:               $hitResult');

  // 3. 100 Identical Cache Hits
  final hits100Result = _measureWorkload(
    fn: () {
      for (var i = 0; i < 100; i++) {
        cachedService.measure(singleRequest);
      }
    },
    resetCounters: () {
      delegate.reset();
      cache.resetMetrics();
    },
    getCrossings: () => delegate.crossings,
    getHits: () => cache.hits,
    getMisses: () => cache.misses,
  );
  stdout.writeln('  100 identical cache hits:       $hits100Result');

  // 4. 1,000 Identical Cache Hits
  final hits1000Result = _measureWorkload(
    fn: () {
      for (var i = 0; i < 1000; i++) {
        cachedService.measure(singleRequest);
      }
    },
    resetCounters: () {
      delegate.reset();
      cache.resetMetrics();
    },
    getCrossings: () => delegate.crossings,
    getHits: () => cache.hits,
    getMisses: () => cache.misses,
  );
  stdout.writeln('  1,000 identical cache hits:     $hits1000Result');

  // 5. Batched Uncached Measurements (10 unique leaves)
  final batch10Requests = List.generate(10, (i) {
    return MeasurementRequest(
      content: 'Unique string #$i for batch testing',
      fontSize: 14.0 + i,
    );
  });

  final batchResult = _measureWorkload(
    fn: () {
      cache.clear();
      cachedService.measureBatch(batch10Requests);
    },
    resetCounters: () {
      delegate.reset();
      cache.resetMetrics();
    },
    getCrossings: () => delegate.crossings,
    getHits: () => cache.hits,
    getMisses: () => cache.misses,
  );
  stdout.writeln('  Batched 10 uncached requests:   $batchResult');

  stdout.writeln(
    '\n--- 2. Wire Protocol Serialization Cost (Pure FFI Layer) ---',
  );

  const encoder = NativelyMeasurementEncoder();
  const decoder = NativelyMeasurementDecoder();

  final wireRequests = List.generate(20, (i) {
    return NativeMeasurementRequest(
      content: 'Benchmark text $i',
      fontSize: 16.0,
      maxWidth: 300.0,
    );
  });

  var totalBytesEncoded = 0;
  final wireEncodeResult = _measureWorkload(
    fn: () {
      final bytes = encoder.encode(wireRequests);
      totalBytesEncoded = bytes.length;
    },
    resetCounters: () {},
    getCrossings: () => 0,
    getHits: () => 0,
    getMisses: () => 0,
  );
  stdout.writeln(
    '  Encode 20 requests ($totalBytesEncoded B):   $wireEncodeResult',
  );

  // Create simulated response bytes (header + 20 results)
  final respBytesBuilder = BytesBuilder(copy: false);
  final headerBuf = ByteData(16);
  headerBuf.setUint32(
    0,
    NativelyMeasurementProtocol.responseMagic,
    Endian.little,
  );
  headerBuf.setUint32(4, NativelyMeasurementProtocol.version, Endian.little);
  headerBuf.setUint32(8, 20, Endian.little);
  headerBuf.setUint32(12, 20 * 28, Endian.little);
  respBytesBuilder.add(headerBuf.buffer.asUint8List());

  for (var i = 0; i < 20; i++) {
    final recordBuf = ByteData(28);
    recordBuf.setFloat64(0, 150.0 + i, Endian.little);
    recordBuf.setFloat64(8, 24.0, Endian.little);
    recordBuf.setFloat64(16, 18.0, Endian.little);
    recordBuf.setInt32(24, 0, Endian.little);
    respBytesBuilder.add(recordBuf.buffer.asUint8List());
  }
  final simulatedRespBytes = respBytesBuilder.toBytes();

  final wireDecodeResult = _measureWorkload(
    fn: () {
      final results = decoder.decode(simulatedRespBytes);
      if (results.length != 20) throw StateError('Bad decode');
    },
    resetCounters: () {},
    getCrossings: () => 0,
    getHits: () => 0,
    getMisses: () => 0,
  );
  stdout.writeln(
    '  Decode 20 results (${simulatedRespBytes.length} B):    $wireDecodeResult',
  );

  stdout.writeln(
    '\n--- 3. Invalidation & Reconciliation Hot-Path Invariants ---',
  );

  // Compare measurement-affecting vs render-only updates
  final rootWidget1 = NativeControlRoot(
    measurementService: cachedService,
    child: const Text(
      'Steady Text Content',
      style: TextStyle(fontSize: 16.0, color: Colors.black),
    ),
  );
  final rootElement = rootWidget1.createElement()..mount(null, null);
  final owner = LayoutOwner();
  rootElement.layoutNode.attach(owner);
  rootElement.layoutNode.layout(
    const BoxConstraints(maxWidth: 400, maxHeight: 100),
  );
  var snapshot = rootElement.materialiseIncremental(
    const NativeTreeSnapshot.empty(),
  );

  var colorToggle = false;
  final colorUpdateResult = _measureWorkload(
    fn: () {
      colorToggle = !colorToggle;
      rootElement.update(
        NativeControlRoot(
          measurementService: cachedService,
          child: Text(
            'Steady Text Content',
            style: TextStyle(
              fontSize: 16.0,
              color: colorToggle ? Colors.red : Colors.black,
            ),
          ),
        ),
      );
      snapshot = rootElement.materialiseIncremental(snapshot);
    },
    resetCounters: () {
      delegate.reset();
      cache.resetMetrics();
    },
    getCrossings: () => delegate.crossings,
    getHits: () => cache.hits,
    getMisses: () => cache.misses,
  );
  stdout.writeln('  Render-only color toggle:       $colorUpdateResult');

  var sizeToggle = false;
  final sizeUpdateResult = _measureWorkload(
    fn: () {
      sizeToggle = !sizeToggle;
      rootElement.update(
        NativeControlRoot(
          measurementService: cachedService,
          child: Text(
            'Steady Text Content',
            style: TextStyle(
              fontSize: sizeToggle ? 20.0 : 16.0,
              color: Colors.black,
            ),
          ),
        ),
      );
      owner.flushLayout();
      snapshot = rootElement.materialiseIncremental(snapshot);
    },
    resetCounters: () {
      delegate.reset();
      cache.resetMetrics();
    },
    getCrossings: () => delegate.crossings,
    getHits: () => cache.hits,
    getMisses: () => cache.misses,
  );
  stdout.writeln('  Measurement-affecting size:     $sizeUpdateResult');

  stdout.writeln();
}
