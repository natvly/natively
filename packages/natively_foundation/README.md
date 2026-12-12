# natively_foundation

Share values and change notifications across Dart code without mounting a screen. The package includes keys, colors, text selections, app-link configuration, and listenable values.

## Listen for a value change

Use `ValueNotifier` when one value changes independently, such as an unread count.

```dart
import 'package:natively_foundation/natively_foundation.dart';

void main() {
  final count = ValueNotifier<int>(0);
  count.addListener(() => print('Count changed to ${count.value}'));
  count.value++;
  count.dispose();
}
```

The listener prints `Count changed to 1`. Assigning an equal value does not trigger another notification. Dispose the notifier when its owner no longer needs it.

## Using this package

Add it with `dart pub add natively_foundation` in a Dart project. For a complete iOS or Android app, start with [natively](https://pub.dev/packages/natively).
