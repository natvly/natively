import 'package:natively_layout/natively_layout.dart';

void main() {
  const bounds = BoxConstraints(maxWidth: 320, minHeight: 44);
  const requested = Size(400, 32);
  print(bounds.constrain(requested));
}
