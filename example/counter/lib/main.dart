import 'package:natively/natively.dart';

import 'counter.dart';

void main() {
  runApp(const CounterApp());
}

/// Canonical Counter application widget using the public bootstrap.
class CounterApp extends StatelessWidget {
  const CounterApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const Counter();
  }
}
