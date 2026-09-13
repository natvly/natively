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
  stdout.writeln('  Natively Phase 4: iOS Acceptance Trace');
  stdout.writeln('========================================================\n');

  bindings.reset();
  final consumer = FfiMutationConsumer(bindings: bindings);
  final dirtyQueue = ProductionDirtyQueue();
  final engine = NativelyEngine(dirtyQueue: dirtyQueue, consumer: consumer);

  String dartState = 'INITIAL';
  const nodeId = NativeNodeId(42);
  const tapDescriptor = NativeEventDescriptor(nodeId: nodeId, eventType: 'onTap');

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
          properties: {
            'backgroundColor': NativeValue.color(currentColor),
          },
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
  stdout.writeln('UIView object identity: 0x${view1.address.toRadixString(16)}');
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
  stdout.writeln('FFI commits: ${consumer.commitCallCount} (1 commit for this update)');
  stdout.writeln('UIView object identity: 0x${view2.address.toRadixString(16)}');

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

  final dylibPath = 'native/ios/.build/arm64-apple-macosx/debug/libNativelyIos.dylib';
  final dylibFile = File(dylibPath);
  if (!dylibFile.existsSync()) {
    stderr.writeln('Error: libNativelyIos.dylib not found. Run `swift build --package-path native/ios` first.');
    exit(1);
  }

  final bindings = NativelyFfiBindings(DynamicLibrary.open(dylibFile.path));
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

  // 4. Workload C: Local Update on Large 1,000-node Tree
  stdout.writeln('--- Workload C: Local Update on 1,000-Node Tree ---');
  bindings.reset();
  final dirtyQueue = ProductionDirtyQueue();
  final engine = NativelyEngine(dirtyQueue: dirtyQueue, consumer: consumer);
  final rootElement = _BenchmarkElement(widget: const _BenchmarkWidget());
  engine.rootElement = rootElement;
  rootElement.simulateMount(dirtyQueue);

  const rootId = NativeNodeId(1);
  final childIds = <NativeNodeId>[];
  for (var i = 2; i <= 1000; i++) {
    childIds.add(NativeNodeId(i));
  }

  final nodes = <NativeNodeId, NativeNode>{};
  nodes[rootId] = NativeNode(
    id: rootId,
    viewType: const NativeViewType('UIView'),
    frame: const Rect.fromLTWH(0, 0, 1000, 1000),
    children: childIds,
  );
  for (var i = 2; i <= 1000; i++) {
    final id = NativeNodeId(i);
    nodes[id] = NativeNode(
      id: id,
      viewType: const NativeViewType('UIView'),
      parentId: rootId,
      frame: Rect.fromLTWH(i * 1.0, i * 2.0, 100.0, 50.0),
      properties: {
        'backgroundColor': const NativeValue.color(0xFF112233),
      },
    );
  }

  // Initial mount
  engine.materializer = DelegateNativeTreeMaterializer((_) => NativeTreeSnapshot(
    rootId: rootId,
    nodes: Map.unmodifiable(nodes),
  ));
  engine.flush();
  consumer.resetCommitCallCount();

  var toggle = false;
  // Measure local update affecting exactly 1 node (frame + property)
  final localUpdateStats = measure(
    fn: () {
      toggle = !toggle;
      final targetId = const NativeNodeId(500);
      final updatedNode = NativeNode(
        id: targetId,
        viewType: const NativeViewType('UIView'),
        parentId: rootId,
        frame: Rect.fromLTWH(500.0, toggle ? 100.0 : 200.0, 100.0, 50.0),
        properties: {
          'backgroundColor': NativeValue.color(toggle ? 0xFF00FF00 : 0xFFFF0000),
        },
      );
      final nextNodes = Map<NativeNodeId, NativeNode>.from(nodes)..[targetId] = updatedNode;
      engine.materializer = DelegateNativeTreeMaterializer((_) => NativeTreeSnapshot(
        rootId: rootId,
        nodes: Map.unmodifiable(nextNodes),
      ));
      rootElement.markNeedsBuild();
      engine.flush();
    },
    warmup: 20,
    iterations: 100,
  );

  stdout.writeln(
    '  Local Update (Tree: 1,000 nodes, 1 affected node, 2 mutations, 1 FFI commit): $localUpdateStats',
  );
  stdout.writeln();

  // 5. Workload D: Structural Operations
  stdout.writeln('--- Workload D: Structural Operations ---');
  bindings.reset();
  // Create Parent 1 and 10 children
  final setupMutations = <NativeMutation>[
    const CreateNodeMutation(id: NativeNodeId(1), viewType: NativeViewType('UIView')),
  ];
  for (var i = 2; i <= 11; i++) {
    setupMutations.add(CreateNodeMutation(id: NativeNodeId(i), viewType: const NativeViewType('UIView')));
    setupMutations.add(InsertChildMutation(parentId: const NativeNodeId(1), childId: NativeNodeId(i), index: i - 2));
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

  // Reparent Child 2 between Parent 1 and Root 0
  var reparentToggle = false;
  final reparentStats = measure(
    fn: () {
      reparentToggle = !reparentToggle;
      consumer.consume(
        MutationBatch([
          InsertChildMutation(
            parentId: reparentToggle ? const NativeNodeId(0) : const NativeNodeId(1),
            childId: const NativeNodeId(2),
            index: 0,
          ),
        ]),
      );
    },
    warmup: 20,
    iterations: 100,
  );
  stdout.writeln('  Reparent Child (1 mutation, 1 FFI commit): $reparentStats');
  stdout.writeln();

  bindings.reset();
  stdout.writeln('Phase 4 Benchmarks Complete.');
}
