import 'package:natively_engine/natively_engine.dart';
import 'package:natively_native_model/natively_native_model.dart';

void main() {
  const id = NativeNodeId(1);
  final next = NativeTreeSnapshot(
    rootId: id,
    nodes: {id: NativeNode(id: id, viewType: const NativeViewType('Text'))},
  );

  final batch = const NativeDiffer().diff(
    previous: const NativeTreeSnapshot.empty(),
    next: next,
  );
  for (final mutation in batch.mutations) {
    print(mutation.runtimeType);
  }
}
