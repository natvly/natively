import 'package:natively/natively.dart';

import 'box_decoration_surface.dart';
import 'counter.dart';
import 'environment_surface.dart';
import 'images.dart';
import 'scroll_surface.dart';

void main() {
  runApp(const CounterApp(showScrollSurface: true));
}

/// Canonical Counter application widget using the public bootstrap.
class CounterApp extends StatelessWidget {
  const CounterApp({
    super.key,
    this.showBoxDecorationSurface = false,
    this.showEnvironmentSurface = false,
    this.showScrollSurface = false,
  });

  final bool showBoxDecorationSurface;
  final bool showEnvironmentSurface;
  final bool showScrollSurface;

  @override
  Widget build(BuildContext context) {
    if (showScrollSurface) {
      return const ScrollAcceptanceSurface();
    }
    if (showEnvironmentSurface) {
      return const EnvironmentAcceptanceSurface();
    }
    if (showBoxDecorationSurface) {
      return const BoxDecorationAcceptanceSurface();
    }
    return const Counter();
  }
}
