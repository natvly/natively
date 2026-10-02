import 'package:natively/natively.dart';

import 'main.dart' show CounterApp;

// Test-only entrypoint reusing the existing SafeArea and native editing surface.
void main() {
  runApp(const CounterApp(showTextInputSurface: true));
}
