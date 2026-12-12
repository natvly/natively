# natively_native_model

Describe native views, their properties, events, and updates as Dart values. Use these types to inspect a proposed screen update in tests or build tooling that works with native view trees.

## Inspect a frame update

`SetFrameMutation` describes new bounds for an existing view. A `MutationBatch` keeps updates in order.

```dart
import 'package:natively_native_model/natively_native_model.dart';

void main() {
  const id = NativeNodeId(1);
  final batch = MutationBatch([
    const SetFrameMutation(id: id, frame: Rect.fromLTWH(8, 8, 120, 44)),
  ]);

  final frame = batch.mutations.single as SetFrameMutation;
  print('Node ${frame.id.value} moves to ${frame.frame.topLeft}.');
}
```

This example reads the requested position without moving an actual view. Keep the same `NativeNodeId` for subsequent updates to the same view.

## Using this package

Add it with `dart pub add natively_native_model` in a Dart project. For a complete iOS or Android app, start with [natively](https://pub.dev/packages/natively).
