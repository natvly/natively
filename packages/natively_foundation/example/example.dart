import 'package:natively_foundation/natively_foundation.dart';

void main() {
  final count = ValueNotifier<int>(0);
  count.addListener(() => print('Count changed to ${count.value}'));
  count.value++;
  count.dispose();
}
