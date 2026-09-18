import 'package:natively/natively.dart';

import 'box_decoration_surface.dart';
import 'counter.dart';
import 'images.dart';

void main() {
  runApp(const CounterApp());
}

/// Canonical Counter application widget using the public bootstrap.
class CounterApp extends StatelessWidget {
  const CounterApp({super.key, this.showBoxDecorationSurface = false});

  final bool showBoxDecorationSurface;

  @override
  Widget build(BuildContext context) {
    if (showBoxDecorationSurface) {
      return const BoxDecorationAcceptanceSurface();
    }
    return const Counter();
  }
}
