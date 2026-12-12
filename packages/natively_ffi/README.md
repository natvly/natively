# natively_ffi

Encode and decode Natively view updates in Dart, or connect a compatible iOS or Android host through Dart FFI. The binary codecs can be used independently for tests.

## Round-trip a view update

This example uses [natively_native_model](https://pub.dev/packages/natively_native_model) as a direct dependency. It runs in Dart without a device or a loaded native library.

```dart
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
```

The decoded update retains node `1` and its width of `120`. To send updates to a live app, use the matching native hosts provided by the Natively SDK.

## Using this package

Add it with `dart pub add natively_ffi` in a Dart project. For a complete iOS or Android app, start with [natively](https://pub.dev/packages/natively).
