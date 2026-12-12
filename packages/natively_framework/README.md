# natively_framework

Define reusable widgets and manage state with `StatelessWidget`, `StatefulWidget`, `State`, and `BuildContext`. Keys help keep a widget’s state attached to the right item as a list changes.

## Identify the same item across rebuilds

Use a stable data identifier for a `ValueKey`. A newly constructed key for the same invoice compares equal to the original.

```dart
import 'package:natively_framework/natively_framework.dart';

void main() {
  const first = ValueKey<String>('invoice-42');
  const rebuilt = ValueKey<String>('invoice-42');
  const other = ValueKey<String>('invoice-43');

  final selection = <Key>{first};
  print(selection.contains(rebuilt));
  print(selection.contains(other));
}
```

The example prints `true` and then `false`. Widget updates also check the widget type. A matching key alone cannot preserve state across a change of widget type.

## Using this package

Add it with `dart pub add natively_framework` in a Dart project. For a complete iOS or Android app, start with [natively](https://pub.dev/packages/natively).
