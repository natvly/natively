# natively_widgets

Compose native screens with text, buttons, images, text fields, lists, and navigation. Use this package directly when building reusable UI components for Natively apps.

## Describe a text label

Widget constructors describe content. You can inspect a label in a Dart test before mounting it in an application.

```dart
import 'package:natively_widgets/natively_widgets.dart';

void main() {
  const greeting = Text('Hello from Natively');
  print(greeting.data);
}
```

The example prints `Hello from Natively`. To display it on screen, use the `Text` widget as a child of `Center` inside `NativeApp` and launch it with `runApp`. See the [app example](https://pub.dev/packages/natively/example).

## Using this package

Add it with `dart pub add natively_widgets` in a Dart project. For a complete iOS or Android app, start with [natively](https://pub.dev/packages/natively).
