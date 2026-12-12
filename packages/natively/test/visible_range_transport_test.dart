import 'dart:ffi';
import 'dart:typed_data';

import 'package:natively_engine/natively_engine.dart';
import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';
import 'package:natively_native_model/natively_native_model.dart';
import 'package:test/test.dart';

class _DirectConsumer implements MutationConsumer {
  final batches = <MutationBatch>[];
  bool fail = false;

  @override
  void consume(MutationBatch batch) {
    if (fail) throw StateError('injected native rejection');
    batches.add(batch);
  }
}

class _Bindings implements NativelyFfiBindings {
  final batches = <MutationBatch>[];
  bool fail = false;

  @override
  int Function(Pointer<Uint8>, int) get applyMutations => (bytes, length) {
    if (fail) return -12;
    batches.add(
      const BinaryMutationBatchDecoder().decode(
        Uint8List.fromList(bytes.asTypedList(length)),
      ),
    );
    return 0;
  };

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Widget extends Widget {
  const _Widget();

  @override
  Element createElement() => _Element(this);
}

class _Element extends Element {
  _Element(super.widget);
}

void main() {
  test(
    'direct and FFI scoped transactions share batches and failure barriers',
    () {
      final direct = _DirectConsumer();
      final bindings = _Bindings();
      final outcomes = <List<Object>>[];
      for (final consumer in <MutationConsumer>[
        direct,
        FfiMutationConsumer(bindings: bindings),
      ]) {
        final owner = LayoutOwner();
        final layout = SizedBoxLayoutNode(width: 100, height: 200);
        owner.rootNode = layout;
        layout.layout(const BoxConstraints.tightFor(width: 100, height: 200));
        owner.flushLayout();
        final engine = NativelyEngine(layoutOwner: owner, consumer: consumer);
        final element = const _Widget().createElement();
        element.assignScheduler(engine.dirtyQueue);
        element.mount(null, null);
        engine.dirtyQueue.flush();
        engine.rootElement = element;
        var text = 'before';
        const id = NativeNodeId(0);
        NativeTreeSnapshot snapshot() => NativeTreeSnapshot(
          rootId: id,
          nodes: {
            id: NativeNode(
              id: id,
              viewType: const NativeViewType('UILabel'),
              properties: {'text': NativeValue.string(text)},
              frame: const Rect.fromLTWH(0, 0, 100, 200),
            ),
          },
        );
        engine.materializer = DelegateNativeTreeMaterializer((_) => snapshot());
        engine.flush();
        final errors = <Object>[];
        RangePreparationResult request(String value) =>
            engine.prepareVisibleRange(
              scope: element,
              layoutScope: layout,
              nativeScope: id,
              prepare: () {
                text = value;
              },
              isReady: () => true,
              materialise: (_) =>
                  NativeMaterializationResult(snapshot: snapshot()),
              onError: (error, _) => errors.add(error),
            );
        expect(request('visible'), RangePreparationResult.complete);
        final retained = engine.committedSnapshot;
        direct.fail = true;
        bindings.fail = true;
        final failed = request('rejected');
        final blocked = request('must not run');
        expect(identical(engine.committedSnapshot, retained), isTrue);
        outcomes.add([failed, blocked, errors.length, text]);
        expect(errors, hasLength(1));
        direct.fail = false;
        bindings.fail = false;
        element.deactivate();
        element.unmount();
      }
      expect(
        bindings.batches.map((batch) => batch.mutations).toList(),
        direct.batches.map((batch) => batch.mutations).toList(),
      );
      expect(outcomes[0], outcomes[1]);
      expect(outcomes[0], [
        RangePreparationResult.failed,
        RangePreparationResult.failureBarrier,
        1,
        'rejected',
      ]);
    },
  );
}
