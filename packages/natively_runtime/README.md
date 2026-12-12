# natively_runtime

Integrate a Natively app with a runtime that schedules work and delivers hot reload and restart events. `RuntimeAdapter` describes the host callbacks and `RuntimeSession` coordinates the lifetime of one running application.

## Read a creation location when available

Debug tools can use `readWidgetCreationLocation` to look up the source of a widget. Treat the result as optional.

```dart
import 'package:natively_runtime/natively_runtime.dart';

void main() {
  // Standalone Dart has no managed debug compiler, so metadata is optional.
  final location = readWidgetCreationLocation(Object());
  if (location == null) {
    print('No creation location available');
    return;
  }
  print('${location.file}:${location.line}:${location.column}');
}
```

Standalone Dart prints `No creation location available`. In a managed debug session, pass a widget instance to inspect its source location when the compiler provides it.

## Using this package

Add it with `dart pub add natively_runtime` in a Dart project. For a complete iOS or Android app, start with [natively](https://pub.dev/packages/natively).
