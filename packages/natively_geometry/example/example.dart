import 'package:natively_geometry/natively_geometry.dart';

void main() {
  const tile = Rect.fromLTWH(20, 40, 100, 60);
  print(tile.center);
  print(tile.contains(const Offset(50, 55)));
}
