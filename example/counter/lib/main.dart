import 'package:counter/form_screen.dart';
import 'package:natively/natively.dart';

import 'box_decoration_surface.dart';
import 'counter.dart';
import 'environment_surface.dart';
import 'scroll_surface.dart';
import 'text_input_surface.dart';
import 'text_selection_surface.dart';

void main() {
  runApp(const FormScreen());
}

/// Canonical Counter application widget using the public bootstrap.
class CounterApp extends StatelessWidget {
  const CounterApp({
    super.key,
    this.showBoxDecorationSurface = false,
    this.showEnvironmentSurface = false,
    this.showScrollSurface = false,
    this.showTextSelectionSurface = false,
    this.showTextInputSurface = false,
  });

  final bool showBoxDecorationSurface;
  final bool showEnvironmentSurface;
  final bool showScrollSurface;
  final bool showTextSelectionSurface;
  final bool showTextInputSurface;

  @override
  Widget build(BuildContext context) {
    if (showTextInputSurface) {
      return const TextInputAcceptanceSurface();
    }
    if (showTextSelectionSurface) {
      return const TextSelectionAcceptanceSurface();
    }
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
