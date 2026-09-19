import 'package:natively/natively.dart';

import 'box_decoration_surface.dart';
import 'counter.dart';
import 'environment_surface.dart';
import 'images.dart';

void main() {
  runApp(const CounterApp());
}

/// Canonical Counter application widget using the public bootstrap.
class CounterApp extends StatelessWidget {
  const CounterApp({
    super.key,
    this.showBoxDecorationSurface = false,
    this.showEnvironmentSurface = false,
  });

  final bool showBoxDecorationSurface;
  final bool showEnvironmentSurface;

  @override
  Widget build(BuildContext context) {
    if (showEnvironmentSurface) {
      return const EnvironmentAcceptanceSurface();
    }
    if (showBoxDecorationSurface) {
      return const BoxDecorationAcceptanceSurface();
    }
    return const Counter();
  }
}
