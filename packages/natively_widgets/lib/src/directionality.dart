// Directionality widget implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';
import 'package:natively_framework/natively_framework.dart';

/// A widget that determines the ambient directionality of text and geometry.
class Directionality extends InheritedWidget {
  /// Creates a widget that determines the ambient directionality.
  const Directionality({
    super.key,
    required this.textDirection,
    required super.child,
  });

  /// The text direction to apply to subtree descendants.
  final TextDirection textDirection;

  /// Returns the [TextDirection] from the closest [Directionality] ancestor.
  static TextDirection of(BuildContext context) {
    final directionality = context
        .dependOnInheritedWidgetOfExactType<Directionality>();
    assert(
      directionality != null,
      'No Directionality widget found.\n'
      'Directionality-dependent widgets require a Directionality ancestor.',
    );
    return directionality!.textDirection;
  }

  /// Returns the [TextDirection] from the closest [Directionality] ancestor, or null
  /// if none is found.
  static TextDirection? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<Directionality>()
        ?.textDirection;
  }

  @override
  bool updateShouldNotify(Directionality oldWidget) =>
      textDirection != oldWidget.textDirection;
}
