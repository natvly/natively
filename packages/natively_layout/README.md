# natively_layout

Compute sizes and positions for boxes, rows, columns, stacks, and wrapping layouts. Use this package directly to test layout calculations or implement a layout policy.

## Constrain a requested size

A parent can limit width and require a minimum height independently.

```dart
import 'package:natively_layout/natively_layout.dart';

void main() {
  const bounds = BoxConstraints(maxWidth: 320, minHeight: 44);
  const requested = Size(400, 32);
  print(bounds.constrain(requested));
}
```

The requested size becomes `320 × 44`. For ordinary app layouts, use `Row`, `Column`, `Wrap`, or `SizedBox` through the application package.

## Using this package

Add it with `dart pub add natively_layout` in a Dart project. For a complete iOS or Android app, start with [natively](https://pub.dev/packages/natively).
