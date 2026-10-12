import 'package:natively/natively.dart';

import 'main.dart' show CounterApp;

// Dedicated entrypoint for the native canonical-counter acceptance suites.
// Keep interactive FormScreen development independent of their launch contract.
void main() {
  runApp(const CounterApp());
}
