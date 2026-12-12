import 'package:natively_ffi/natively_ffi.dart';
import 'package:natively_native_model/natively_native_model.dart';

void main() {
  final batch = MutationBatch([
    const SetFrameMutation(
      id: NativeNodeId(1),
      frame: Rect.fromLTWH(10, 20, 120, 44),
    ),
  ]);

  final bytes = const BinaryMutationBatchEncoder().encode(batch);
  final decoded = const BinaryMutationBatchDecoder().decode(bytes);
  final change = decoded.mutations.single as SetFrameMutation;
  print('Node ${change.id.value} has width ${change.frame.width}.');
}
