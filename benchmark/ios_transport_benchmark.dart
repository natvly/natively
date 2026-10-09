// Phase 4 iOS Transport & Native Boundary Benchmarks.
//
// Conforms to docs/PERFORMANCE_ARCHITECTURE.md, docs/FFI_ABI.md,
// and Phase 4 Performance Validation Checkpoint requirements.

import 'dart:ffi';
import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

import '../tool/native_ios_library.dart';

class _BenchmarkElement extends Element {
  _BenchmarkElement({required Widget widget}) : super(widget);

  void simulateMount(ElementScheduler scheduler) {
    assignScheduler(scheduler);
    mount(null, null);
    performRebuild();
  }
}

class _BenchmarkWidget extends Widget {
  const _BenchmarkWidget();

  @override
  Element createElement() => throw UnimplementedError();
}

class BenchmarkStats {
  const BenchmarkStats({
    required this.p50Micros,
    required this.p95Micros,
    required this.minMicros,
    required this.maxMicros,
  });

  final double p50Micros;
  final double p95Micros;
  final double minMicros;
  final double maxMicros;

  @override
  String toString() =>
      'p50: ${p50Micros.toStringAsFixed(1)}μs, p95: ${p95Micros.toStringAsFixed(1)}μs [min: ${minMicros.toStringAsFixed(1)}μs, max: ${maxMicros.toStringAsFixed(1)}μs]';
}

BenchmarkStats computeStats(List<int> sampleMicros) {
  sampleMicros.sort();
  final count = sampleMicros.length;
  final p50 = count.isEven
      ? (sampleMicros[count ~/ 2 - 1] + sampleMicros[count ~/ 2]) / 2.0
      : sampleMicros[count ~/ 2].toDouble();
  final p95Index = (count * 0.95).ceil() - 1;
  final p95 = sampleMicros[p95Index.clamp(0, count - 1)].toDouble();

  return BenchmarkStats(
    p50Micros: p50,
    p95Micros: p95,
    minMicros: sampleMicros.first.toDouble(),
    maxMicros: sampleMicros.last.toDouble(),
  );
}

BenchmarkStats measure({
  required void Function() fn,
  int warmup = 50,
  int iterations = 200,
}) {
  for (var i = 0; i < warmup; i++) {
    fn();
  }

  final samples = <int>[];
  final stopwatch = Stopwatch();

  for (var i = 0; i < iterations; i++) {
    stopwatch.reset();
    stopwatch.start();
    fn();
    stopwatch.stop();
    samples.add(stopwatch.elapsedMicroseconds);
  }

  return computeStats(samples);
}

void printAcceptanceTrace(NativelyFfiBindings bindings) {
  stdout.writeln('========================================================');
  stdout.writeln(
    '  Natively low-level macOS stub transport trace (not UIKit acceptance)',
  );
  stdout.writeln('========================================================\n');

  bindings.reset();
  final consumer = FfiMutationConsumer(bindings: bindings);
  final dirtyQueue = ProductionDirtyQueue();
  final engine = NativelyEngine(dirtyQueue: dirtyQueue, consumer: consumer);

  String dartState = 'INITIAL';
  const nodeId = NativeNodeId(42);
  const tapDescriptor = NativeEventDescriptor(
    nodeId: nodeId,
    eventType: 'onTap',
  );

  Rect currentFrame = const Rect.fromLTWH(20.0, 40.0, 200.0, 100.0);
  int currentColor = 0xFFFF0000;
  int tapCount = 0;

  engine.materializer = DelegateNativeTreeMaterializer((_) {
    return NativeTreeSnapshot(
      rootId: nodeId,
      nodes: {
        nodeId: NativeNode(
          id: nodeId,
          viewType: const NativeViewType('UIView'),
          frame: currentFrame,
          properties: {'backgroundColor': NativeValue.color(currentColor)},
          eventTypes: const {'onTap'},
        ),
      },
    );
  });

  final rootElement = _BenchmarkElement(widget: const _BenchmarkWidget());
  engine.rootElement = rootElement;
  rootElement.simulateMount(dirtyQueue);

  final eventBridge = FfiEventBridge(
    bindings: bindings,
    onEvent: (descriptor, [payload]) {
      engine.dispatchEvent(descriptor, payload);
    },
  );

  engine.registerEventCallback(tapDescriptor, (_) {
    tapCount++;
    dartState = 'TAPPED';
    currentColor = 0xFF00FF00;
    currentFrame = const Rect.fromLTWH(20.0, 40.0, 250.0, 120.0);
    rootElement.markNeedsBuild();
  });

  // Step 1: Initial Mount
  stdout.writeln('Dart state: $dartState');
  stdout.writeln('NativeNodeId 42 created');
  final batch1 = engine.flush();
  final view1 = bindings.getView(42);
  stdout.writeln('MutationBatch #1: ${batch1.length} mutations');
  stdout.writeln('Encoded: ${consumer.lastEncodedByteSize} bytes');
  stdout.writeln('FFI commits: ${consumer.commitCallCount}');
  stdout.writeln(
    'UIView object identity: 0x${view1.address.toRadixString(16)}',
  );
  stdout.writeln();

  // Step 2: Native Event
  stdout.writeln('[Native interaction: tap event triggered]');
  eventBridge.triggerEvent(42, 'onTap');
  stdout.writeln('Dart callback fired! tapCount=$tapCount');
  stdout.writeln('Dart state: $dartState');

  // Step 3: Incremental Update
  final batch2 = engine.flush();
  final view2 = bindings.getView(42);
  stdout.writeln('MutationBatch #2: ${batch2.length} mutations');
  stdout.writeln('Encoded: ${consumer.lastEncodedByteSize} bytes');
  stdout.writeln(
    'FFI commits: ${consumer.commitCallCount} (1 commit for this update)',
  );
  stdout.writeln(
    'UIView object identity: 0x${view2.address.toRadixString(16)}',
  );

  final isIdentical = view1.address == view2.address;
  stdout.writeln(
    'Identity check: ${isIdentical ? "IDENTICAL (Zero recreation)" : "FAILED (Recreated)"}\n',
  );

  eventBridge.close();
  bindings.reset();
}

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Natively Phase 4: iOS Transport Benchmarks');
  stdout.writeln('========================================================\n');

  final native = prepareNativeIosLibrary(
    explicitPath: Platform.environment['NATIVELY_IOS_TEST_LIBRARY'],
  );
  stdout.writeln(
    'Native host: macOS Swift stub (${native.configuration}; ${native.source})',
  );
  stdout.writeln('Native library: ${native.library.path}');
  stdout.writeln(
    'Required navigation epoch export and ABI v$nativelyWireAbiVersion: verified\n',
  );

  final bindings = NativelyFfiBindings(
    DynamicLibrary.open(native.library.path),
  );
  final encoder = const BinaryMutationBatchEncoder();
  final consumer = FfiMutationConsumer(bindings: bindings);

  // 1. Acceptance Trace
  printAcceptanceTrace(bindings);

  // 2. Workload A: Binary Wire Encoder
  stdout.writeln('--- Workload A: Binary Wire Encoder ---');
  final sizes = [0, 1, 10, 100, 1000];
  for (final count in sizes) {
    final mutations = <NativeMutation>[];
    for (var i = 0; i < count; i++) {
      mutations.add(
        SetFrameMutation(
          id: NativeNodeId(i + 1),
          frame: Rect.fromLTWH(i * 1.0, i * 2.0, 100.0, 50.0),
        ),
      );
    }
    final batch = MutationBatch(mutations);
    final encoded = encoder.encode(batch);
    final stats = measure(fn: () => encoder.encode(batch));

    stdout.writeln(
      '  Encoder (${count.toString().padLeft(4)} mutations, ${encoded.length.toString().padLeft(6)} bytes): $stats',
    );
  }
  stdout.writeln();

  // 3. Workload B: Full Boundary Commit (Encode -> FFI call -> Native Decode/Validate -> Apply)
  stdout.writeln('--- Workload B: Full Native Boundary Commit ---');
  for (final count in [1, 10, 100, 1000]) {
    bindings.reset();
    final creates = <NativeMutation>[];
    for (var i = 0; i < count; i++) {
      creates.add(
        CreateNodeMutation(
          id: NativeNodeId(i + 1),
          viewType: const NativeViewType('UIView'),
        ),
      );
    }
    consumer.consume(MutationBatch(creates));

    final updateMutations = <NativeMutation>[];
    for (var i = 0; i < count; i++) {
      updateMutations.add(
        SetFrameMutation(
          id: NativeNodeId(i + 1),
          frame: Rect.fromLTWH(i * 1.0, i * 2.0, 100.0, 50.0),
        ),
      );
    }
    final updateBatch = MutationBatch(updateMutations);
    final encoded = encoder.encode(updateBatch);

    final stats = measure(
      fn: () {
        consumer.consume(updateBatch);
      },
      warmup: 20,
      iterations: 100,
    );

    stdout.writeln(
      '  Full Boundary (${count.toString().padLeft(4)} updates, 1 FFI call, ${encoded.length.toString().padLeft(6)} bytes): $stats',
    );
  }
  stdout.writeln();

  // Local materialisation and diff use the production incremental seam.
  // Setup is outside timing; the full reconstruction/diff oracle is separate.
  stdout.writeln(
    '--- Workload C: Local Update on 10,000-Node Tree (macOS stub host) ---',
  );
  bindings.reset();
  final engine = NativelyEngine(consumer: consumer);
  final rootElement = _BenchmarkElement(widget: const _BenchmarkWidget());
  engine.rootElement = rootElement;
  rootElement.simulateMount(engine.dirtyQueue);
  const rootId = NativeNodeId(0);
  const targetId = NativeNodeId(5000);
  final nodes = <NativeNodeId, NativeNode>{
    rootId: NativeNode(
      id: rootId,
      viewType: const NativeViewType('UIView'),
      children: [for (var i = 1; i < 10000; i++) NativeNodeId(i)],
    ),
    for (var i = 1; i < 10000; i++)
      NativeNodeId(i): NativeNode(
        id: NativeNodeId(i),
        parentId: rootId,
        viewType: const NativeViewType('UIView'),
        properties: {'opacity': const NativeDoubleValue(1)},
      ),
  };
  final initial = NativeTreeSnapshot(rootId: rootId, nodes: nodes);
  var toggle = false;
  engine.materializer = DelegateNativeTreeMaterializer(
    (_) => initial,
    materialiseIncrementalCallback: (_, previous) {
      if (previous.isEmpty) {
        return NativeMaterializationResult(
          snapshot: initial,
          materializedNodeCount: initial.nodeCount,
        );
      }
      final changed = previous[targetId]!.copyWith(
        properties: {'opacity': NativeDoubleValue(toggle ? 0.5 : 1)},
      );
      return NativeMaterializationResult(
        snapshot: previous.update(upsertNodes: [changed]),
        changeSet: NativeChangeSet(propertyChangedNodeIds: {targetId}),
        materializedNodeCount: 1,
      );
    },
  );
  engine.flush();
  final localUpdateStats = measure(
    fn: () {
      toggle = !toggle;
      final calls = consumer.commitCallCount;
      final metrics = EngineMetrics();
      final batch = engine.flush(metrics: metrics);
      if (batch.length != 1 ||
          metrics.nativeNodesMaterialised != 1 ||
          consumer.commitCallCount != calls + 1) {
        throw StateError(
          'Local update violated materialisation/batching contract',
        );
      }
    },
    warmup: 20,
    iterations: 100,
  );
  stdout.writeln(
    '  Incremental materialise + diff + stub FFI (10,000 nodes, 1 materialized, 1 property mutation, 1 commit): $localUpdateStats',
  );
  final oracleStats = measure(
    fn: () {
      final changed = initial[targetId]!.copyWith(
        properties: {'opacity': const NativeDoubleValue(0.5)},
      );
      final full = NativeTreeSnapshot(
        rootId: rootId,
        nodes: {...nodes, targetId: changed},
      );
      final batch = const NativeDiffer().diff(previous: initial, next: full);
      if (batch.length != 1) {
        throw StateError('Full oracle must emit one mutation');
      }
    },
    warmup: 20,
    iterations: 100,
  );
  stdout.writeln('  Full materialisation + diff oracle (no FFI): $oracleStats');

  // 5. Workload D: Structural Operations
  stdout.writeln('--- Workload D: Structural Operations ---');
  bindings.reset();
  // Create Parent 1 and 10 children
  final setupMutations = <NativeMutation>[
    const CreateNodeMutation(
      id: NativeNodeId(1),
      viewType: NativeViewType('UIView'),
    ),
  ];
  for (var i = 2; i <= 11; i++) {
    setupMutations.add(
      CreateNodeMutation(
        id: NativeNodeId(i),
        viewType: const NativeViewType('UIView'),
      ),
    );
    setupMutations.add(
      InsertChildMutation(
        parentId: const NativeNodeId(1),
        childId: NativeNodeId(i),
        index: i - 2,
      ),
    );
  }
  consumer.consume(MutationBatch(setupMutations));

  // Move child 11 to index 0
  var moveToggle = false;
  final reorderStats = measure(
    fn: () {
      moveToggle = !moveToggle;
      consumer.consume(
        MutationBatch([
          MoveChildMutation(
            parentId: const NativeNodeId(1),
            childId: const NativeNodeId(11),
            newIndex: moveToggle ? 0 : 9,
          ),
        ]),
      );
    },
    warmup: 20,
    iterations: 100,
  );
  stdout.writeln('  Reorder Child (1 mutation, 1 FFI commit): $reorderStats');

  consumer.consume(
    MutationBatch([
      const CreateNodeMutation(
        id: NativeNodeId(0),
        viewType: NativeViewType('UIView'),
      ),
    ]),
  );
  // Reparent between two ordinary logical parents, explicitly detaching first.
  var reparentToggle = false;
  final reparentStats = measure(
    fn: () {
      reparentToggle = !reparentToggle;
      consumer.consume(
        MutationBatch([
          RemoveChildMutation(
            parentId: reparentToggle
                ? const NativeNodeId(1)
                : const NativeNodeId(0),
            childId: const NativeNodeId(2),
          ),
          InsertChildMutation(
            parentId: reparentToggle
                ? const NativeNodeId(0)
                : const NativeNodeId(1),
            childId: const NativeNodeId(2),
            index: 0,
          ),
        ]),
      );
    },
    warmup: 20,
    iterations: 100,
  );
  stdout.writeln(
    '  Reparent Child (2 mutations, 1 FFI commit): $reparentStats',
  );
  stdout.writeln();

  bindings.reset();
  stdout.writeln('Phase 4 Benchmarks Complete.');
}
