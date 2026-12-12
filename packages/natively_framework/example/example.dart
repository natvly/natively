import 'package:natively_framework/natively_framework.dart';

void main() {
  const first = ValueKey<String>('invoice-42');
  const rebuilt = ValueKey<String>('invoice-42');
  const other = ValueKey<String>('invoice-43');

  final selection = <Key>{first};
  print(selection.contains(rebuilt));
  print(selection.contains(other));
}
