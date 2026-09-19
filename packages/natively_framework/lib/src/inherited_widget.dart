// InheritedWidget base class for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'inherited_element.dart';
import 'widget.dart';

/// Base class for widgets that efficiently propagate information down the tree.
abstract class InheritedWidget extends Widget {
  /// Abstract const constructor.
  const InheritedWidget({super.key, required this.child});

  /// The widget below this widget in the tree.
  final Widget child;

  @override
  InheritedElement createElement() => InheritedElement(this);

  /// Whether the framework should notify widgets that inherit from this widget.
  bool updateShouldNotify(covariant InheritedWidget oldWidget);
}
