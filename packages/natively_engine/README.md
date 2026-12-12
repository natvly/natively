# natively_engine

Compare two descriptions of a screen and inspect the changes needed to update native views. This is useful for testing whether a rebuild reuses an existing view or creates a new one.

## Compare an empty screen with a single view

The example uses [natively_native_model](https://pub.dev/packages/natively_native_model) for the snapshots. Declare it as a direct dependency when importing it in your own project.

```dart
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
```

The first comparison produces a `CreateNodeMutation`. Pass `next` as both snapshots to see how an unchanged tree produces an empty batch.

## Using this package

Add it with `dart pub add natively_engine` in a Dart project. For a complete iOS or Android app, start with [natively](https://pub.dev/packages/natively).
