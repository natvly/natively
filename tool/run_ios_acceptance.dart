// Low-level macOS stub FFI smoke test; not the Phase 4 UIKit acceptance.
//
// Demonstrates:
// 1. Dart logical UI creation & reconciliation.
// 2. Single FFI commit of contiguous binary wire buffer.
// 3. Stub host object creation in the macOS registry.
// 4. Native tap event propagation back across C ABI to Dart callback.
// 5. Synthetic Dart state mutation (not a StatefulWidget).
// 6. Incremental MutationBatch production.
// 7. Single FFI commit for incremental update.
// 8. In-place mutation of the same UIKit object without recreation.

import 'dart:ffi';
import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_native_model/natively_native_model.dart';

class _AcceptanceElement extends Element {
  _AcceptanceElement({required Widget widget}) : super(widget);

  void simulateMount(ElementScheduler scheduler) {
    assignScheduler(scheduler);
    mount(null, null);
    performRebuild();
  }
}

class _AcceptanceWidget extends Widget {
  const _AcceptanceWidget();

  @override
  Element createElement() => throw UnimplementedError();
}

void main() {
  stdout.writeln('========================================================');
  stdout.writeln('  Natively Phase 4: macOS Stub FFI Smoke Test');
  stdout.writeln('========================================================\n');

  final dylibPath =
      'native/ios/.build/arm64-apple-macosx/debug/libNativelyIos.dylib';
  final dylibFile = File(dylibPath);
  if (!dylibFile.existsSync()) {
    stderr.writeln(
      'Error: libNativelyIos.dylib not found.\n'
      'Please build the native host first:\n'
      '  swift build --package-path native/ios\n',
    );
    exit(1);
  }

  final bindings = NativelyFfiBindings(DynamicLibrary.open(dylibFile.path));
  final consumer = FfiMutationConsumer(bindings: bindings);
  final dirtyQueue = ProductionDirtyQueue();
  final engine = NativelyEngine(dirtyQueue: dirtyQueue, consumer: consumer);

  final rootElement = _AcceptanceElement(widget: const _AcceptanceWidget());
  engine.rootElement = rootElement;
  rootElement.simulateMount(dirtyQueue);

  var tapCount = 0;
  var dartState = 'INITIAL';
  const testNodeId = NativeNodeId(42);
  const tapDescriptor = NativeEventDescriptor(
    nodeId: testNodeId,
    eventType: 'onTap',
  );

  final eventBridge = FfiEventBridge(
    bindings: bindings,
    onEvent: (descriptor, [payload]) {
      engine.dispatchEvent(descriptor, payload);
    },
  );

  engine.registerEventCallback(tapDescriptor, (payload) {
    tapCount++;
    dartState = 'TAPPED_COUNT_$tapCount';
    rootElement.markNeedsBuild();
  });

  // --- Step 1: Initial Mount ---
  stdout.writeln('[Step 1: Initial Mount]');
  stdout.writeln('Dart state: $dartState');

  engine.materializer = DelegateNativeTreeMaterializer(
    (_) => NativeTreeSnapshot(
      rootId: testNodeId,
      nodes: {
        testNodeId: NativeNode(
          id: testNodeId,
          viewType: const NativeViewType('UIView'),
          frame: const Rect.fromLTWH(20.0, 40.0, 280.0, 100.0),
          properties: {
            'backgroundColor': const NativeValue.color(0xFF0000FF), // Blue
          },
          eventTypes: {'onTap'},
        ),
      },
    ),
  );

  final batch1 = engine.flush();
  final view1 = bindings.getView(42);

  stdout.writeln('NativeNodeId 42 created');
  stdout.writeln('MutationBatch #1: ${batch1.length} mutations');
  stdout.writeln('Encoded: ${consumer.lastEncodedByteSize} bytes');
  stdout.writeln('FFI commits: ${consumer.commitCallCount}');
  stdout.writeln(
    'UIView object identity: 0x${view1.address.toRadixString(16)}\n',
  );

  assert(view1.address != 0, 'UIView must be created in host registry');
  assert(
    consumer.commitCallCount == 1,
    'Initial mount must use exactly 1 FFI commit',
  );

  // --- Step 2: Native Interaction ---
  stdout.writeln('[Step 2: Native Interaction]');
  stdout.writeln('Injecting low-level test event on NativeNodeId 42...');
  eventBridge.triggerEvent(42, 'onTap');

  stdout.writeln('Dart callback fired! tapCount=$tapCount');
  stdout.writeln('Dart state: $dartState\n');

  assert(tapCount == 1, 'Dart callback should have been invoked exactly once');

  // --- Step 3: Incremental Update ---
  stdout.writeln('[Step 3: Incremental State Flush]');
  consumer.resetCommitCallCount();

  engine.materializer = DelegateNativeTreeMaterializer(
    (_) => NativeTreeSnapshot(
      rootId: testNodeId,
      nodes: {
        testNodeId: NativeNode(
          id: testNodeId,
          viewType: const NativeViewType('UIView'),
          frame: const Rect.fromLTWH(20.0, 40.0, 280.0, 100.0),
          properties: {
            'backgroundColor': const NativeValue.color(0xFFFF0000), // Red
          },
          eventTypes: {'onTap'},
        ),
      },
    ),
  );

  final batch2 = engine.flush();
  final view2 = bindings.getView(42);

  stdout.writeln('MutationBatch #2: ${batch2.length} mutations');
  stdout.writeln('Encoded: ${consumer.lastEncodedByteSize} bytes');
  stdout.writeln('FFI commits: ${consumer.commitCallCount}');
  stdout.writeln(
    'UIView object identity: 0x${view2.address.toRadixString(16)}',
  );

  final isIdentical = view1.address == view2.address;
  stdout.writeln(
    'Identity check: ${isIdentical ? "IDENTICAL (Zero recreation)" : "FAILED (Recreated)"}\n',
  );

  assert(
    isIdentical,
    'UIView identity must be preserved across compatible updates',
  );
  assert(
    consumer.commitCallCount == 1,
    'Incremental update must use exactly 1 FFI commit',
  );

  eventBridge.close();
  bindings.reset();

  stdout.writeln('========================================================');
  stdout.writeln(
    '  Low-level stub transport loop verified; run RunnerTests for UIKit.',
  );
  stdout.writeln('========================================================');
}
