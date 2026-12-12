# natively_geometry

Use `Offset`, `Size`, `Rect`, and `EdgeInsets` to calculate positions and bounds in Dart. These values work without a running app, so you can test geometry independently of the screen.

## Check whether a point falls inside a tile

`Rect.fromLTWH` takes the left edge, top edge, width, and height in that order.

```dart
import 'package:natively_geometry/natively_geometry.dart';

void main() {
  const tile = Rect.fromLTWH(20, 40, 100, 60);
  print(tile.center);
  print(tile.contains(const Offset(50, 55)));
}
```

The center is `(70, 70)` and the point `(50, 55)` is inside. `contains` includes the top and left edges and excludes the bottom and right edges.

## Using this package

Add it with `dart pub add natively_geometry` in a Dart project. For a complete iOS or Android app, start with [natively](https://pub.dev/packages/natively).
