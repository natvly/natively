import 'package:natively_native_model/natively_native_model.dart';

void main() {
  const id = NativeNodeId(1);
  final batch = MutationBatch([
    const SetFrameMutation(id: id, frame: Rect.fromLTWH(8, 8, 120, 44)),
  ]);

  final frame = batch.mutations.single as SetFrameMutation;
  print('Node ${frame.id.value} moves to ${frame.frame.topLeft}.');
}
