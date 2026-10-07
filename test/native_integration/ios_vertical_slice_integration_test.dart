// End-to-end integration test for Natively iOS Vertical Slice.
//
// Proves the entire pipeline:
// Dart UI -> Layout -> NativeNode -> NativeDiffer -> MutationBatch
// -> Binary Wire Buffer -> Single C ABI Commit -> iOS Host -> Native Object
// -> Native Event -> C Callback -> Dart dispatchEvent -> setState
// -> Incremental MutationBatch -> Single C ABI Commit -> Same Native Object Updated.

import 'dart:ffi';
import 'dart:io';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

class _AcceptanceTestElement extends Element {
  _AcceptanceTestElement({required Widget widget}) : super(widget);

  void Function()? onRebuildCallback;

  void simulateMount(ElementScheduler scheduler) {
    assignScheduler(scheduler);
    mount(null, null);
    performRebuild();
  }

  @override
  void performRebuild() {
    super.performRebuild();
    onRebuildCallback?.call();
  }
}

class _AcceptanceTestWidget extends Widget {
  const _AcceptanceTestWidget();

  @override
  Element createElement() => throw UnimplementedError();
}

void main() {
  group('iOS Vertical Slice End-to-End Acceptance Loop', () {
    late DynamicLibrary dylib;
    late NativelyFfiBindings bindings;

    setUpAll(() {
      final dylibPath = Platform.environment['NATIVELY_IOS_TEST_LIBRARY'];
      expect(
        dylibPath,
        isNotNull,
        reason:
            'Run through `bash tool/verify.sh`, or set NATIVELY_IOS_TEST_LIBRARY to the freshly built Swift product',
      );
      final file = File(dylibPath!);
      expect(
        file.existsSync(),
        isTrue,
        reason:
            'libNativelyIos.dylib must be built via `swift build --package-path native/ios` before running integration tests',
      );
      dylib = DynamicLibrary.open(file.absolute.path);
      bindings = NativelyFfiBindings(dylib);
    });

    setUp(() {
      bindings.reset();
    });

    tearDown(() {
      bindings.reset();
    });

    test('ABI version negotiation', () {
      expect(bindings.abiVersion(), equals(nativelyWireAbiVersion));
    });

    test(
      'Full Acceptance Loop: Dart UI -> FFI Batch -> Host Object -> Native Tap -> Dart State -> Incremental Update -> Same Host Object',
      () {
        final consumer = FfiMutationConsumer(bindings: bindings);
        final dirtyQueue = ProductionDirtyQueue();
        final layoutOwner = LayoutOwner();

        final engine = NativelyEngine(
          dirtyQueue: dirtyQueue,
          layoutOwner: layoutOwner,
          consumer: consumer,
        );

        final eventBridge = FfiEventBridge(
          bindings: bindings,
          onEvent: (descriptor, [payload]) {
            engine.dispatchEvent(descriptor, payload);
          },
        );

        // State tracking
        String appState = 'INITIAL';
        const testNodeId = NativeNodeId(42);
        const tapDescriptor = NativeEventDescriptor(
          nodeId: testNodeId,
          eventType: 'onTap',
        );

        Rect currentFrame = const Rect.fromLTWH(20.0, 40.0, 200.0, 100.0);
        int currentColor = 0xFFFF0000; // Red
        int tapCount = 0;

        // Materializer maps logical state to NativeTreeSnapshot
        engine.materializer = DelegateNativeTreeMaterializer((rootElement) {
          return NativeTreeSnapshot(
            rootId: testNodeId,
            nodes: {
              testNodeId: NativeNode(
                id: testNodeId,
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

        // Mount logical element
        final rootElement = _AcceptanceTestElement(
          widget: const _AcceptanceTestWidget(),
        );
        engine.rootElement = rootElement;
        rootElement.simulateMount(dirtyQueue);

        // Register Dart tap callback with engine
        engine.registerEventCallback(tapDescriptor, (payload) {
          tapCount++;
          appState = 'TAPPED';
          currentColor = 0xFF00FF00; // Green
          currentFrame = const Rect.fromLTWH(20.0, 40.0, 250.0, 120.0);
          // Schedule state update rebuild
          rootElement.markNeedsBuild();
        });

        // ==========================================
        // Step 1-12: Initial Mount & Commit
        // ==========================================
        expect(consumer.commitCallCount, equals(0));
        expect(bindings.viewCount(), equals(0));

        final initialBatch = engine.flush();
        expect(initialBatch.length, greaterThan(0));

        // Verify exactly ONE FFI render commit was executed
        expect(consumer.commitCallCount, equals(1));
        expect(consumer.lastEncodedByteSize, greaterThan(0));

        // Verify native object was created in iOS host registry
        expect(bindings.viewCount(), equals(1));
        final viewPointer1 = bindings.getView(42);
        expect(
          viewPointer1.address,
          isNot(0),
          reason: 'UIView pointer must be non-null',
        );

        // ==========================================
        // Step 15-16: Native Event Dispatched to Dart
        // ==========================================
        expect(tapCount, equals(0));
        expect(appState, equals('INITIAL'));

        // Simulate native tap from iOS host via FFI event bridge
        final triggerResult = eventBridge.triggerEvent(42, 'onTap');
        expect(triggerResult, equals(0));

        // Verify Dart callback was invoked synchronously via FFI event bridge
        expect(tapCount, equals(1));
        expect(appState, equals('TAPPED'));
        expect(dirtyQueue.hasScheduledWork, isTrue);

        // ==========================================
        // Step 17-19: Incremental Update to Same Native Object
        // ==========================================
        final updateBatch = engine.flush();
        expect(updateBatch.length, greaterThan(0));

        // Verify that the update batch did NOT recreate the node (0 CreateNodeMutation)
        expect(
          updateBatch.mutations.whereType<CreateNodeMutation>(),
          isEmpty,
          reason: 'Update batch must NOT recreate existing node',
        );

        // Verify exactly ONE FFI commit call was made for the update (total: 2)
        expect(consumer.commitCallCount, equals(2));

        // MANDATORY ACCEPTANCE INVARIANT:
        // The exact same native object pointer must be preserved across updates!
        final viewPointer2 = bindings.getView(42);
        expect(
          viewPointer2.address,
          equals(viewPointer1.address),
          reason:
              'Compatible property/frame update MUST mutate the same native object without recreation',
        );
        expect(bindings.viewCount(), equals(1));

        // Clean up event bridge
        eventBridge.close();
      },
    );

    test(
      'Atomic Commit Safety: Rejected invalid batch does not corrupt host state',
      () {
        final consumer = FfiMutationConsumer(bindings: bindings);
        final dirtyQueue = ProductionDirtyQueue();
        final layoutOwner = LayoutOwner();

        final engine = NativelyEngine(
          dirtyQueue: dirtyQueue,
          layoutOwner: layoutOwner,
          consumer: consumer,
        );

        const nodeId = NativeNodeId(10);
        engine.materializer = DelegateNativeTreeMaterializer(
          (_) => NativeTreeSnapshot(
            rootId: nodeId,
            nodes: {
              nodeId: NativeNode(
                id: nodeId,
                viewType: const NativeViewType('UIView'),
                frame: const Rect.fromLTWH(0, 0, 100, 100),
              ),
            },
          ),
        );

        final rootElement = _AcceptanceTestElement(
          widget: const _AcceptanceTestWidget(),
        );
        engine.rootElement = rootElement;
        rootElement.simulateMount(dirtyQueue);

        // Initial valid commit
        engine.flush();
        expect(bindings.viewCount(), equals(1));
        final originalPtr = bindings.getView(10);
        expect(originalPtr.address, isNot(0));

        // Attempt invalid batch directly via raw FFI
        // Batch contains duplicate create for node 10
        final invalidBatch = MutationBatch([
          const SetFrameMutation(
            id: nodeId,
            frame: Rect.fromLTWH(50, 50, 500, 500),
          ),
          const CreateNodeMutation(
            id: nodeId,
            viewType: NativeViewType('UIView'),
          ), // Duplicate!
        ]);

        expect(
          () => consumer.consume(invalidBatch),
          throwsA(isA<NativelyHostException>()),
        );

        // Host must preserve exact prior state
        expect(bindings.viewCount(), equals(1));
        expect(bindings.getView(10).address, equals(originalPtr.address));
      },
    );

    test('Retained-child reparenting preserves native object identity', () {
      final consumer = FfiMutationConsumer(bindings: bindings);

      // Step 1: Create old parent 1, child 2, and new parent 3.
      // NativeNodeId(0) is intentionally not involved: 0 is an ordinary
      // logical node ID and must never act as a synthetic platform root.
      final batch1 = MutationBatch([
        const CreateNodeMutation(
          id: NativeNodeId(1),
          viewType: NativeViewType('UIView'),
        ),
        const CreateNodeMutation(
          id: NativeNodeId(2),
          viewType: NativeViewType('UIView'),
        ),
        const CreateNodeMutation(
          id: NativeNodeId(3),
          viewType: NativeViewType('UIView'),
        ),
        const InsertChildMutation(
          parentId: NativeNodeId(1),
          childId: NativeNodeId(2),
          index: 0,
        ),
      ]);
      consumer.consume(batch1);

      expect(bindings.viewCount(), equals(3));
      final childPtrBefore = bindings.getView(2);
      expect(childPtrBefore.address, isNot(0));

      // Step 2: Canonical reparenting is explicit:
      // RemoveChild(oldParent, child) -> InsertChild(newParent, child).
      // The child remains registered throughout, so its native identity must
      // survive deleting the old parent.
      final batch2 = MutationBatch([
        const RemoveChildMutation(
          parentId: NativeNodeId(1),
          childId: NativeNodeId(2),
        ),
        const InsertChildMutation(
          parentId: NativeNodeId(3),
          childId: NativeNodeId(2),
          index: 0,
        ),
        const DeleteNodeMutation(id: NativeNodeId(1)),
      ]);
      consumer.consume(batch2);

      expect(bindings.viewCount(), equals(2));
      final childPtrAfter = bindings.getView(2);

      // Child 2 preserved its native pointer across reparenting and parent deletion!
      expect(childPtrAfter.address, equals(childPtrBefore.address));
      expect(bindings.getView(1).address, equals(0));
    });

    test('Host reset cleans all state', () {
      final consumer = FfiMutationConsumer(bindings: bindings);
      consumer.consume(
        MutationBatch([
          const CreateNodeMutation(
            id: NativeNodeId(1),
            viewType: NativeViewType('UIView'),
          ),
          const CreateNodeMutation(
            id: NativeNodeId(2),
            viewType: NativeViewType('UIView'),
          ),
        ]),
      );

      expect(bindings.viewCount(), equals(2));
      bindings.reset();
      expect(bindings.viewCount(), equals(0));
      expect(bindings.getView(1).address, equals(0));
    });
  });
}
