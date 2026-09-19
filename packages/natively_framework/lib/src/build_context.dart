// BuildContext interface for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'inherited_element.dart';
import 'inherited_widget.dart';
import 'widget.dart';

/// A handle to the location of a widget in the widget tree.
///
/// This interface is implemented by [Element].
abstract interface class BuildContext {
  /// The current configuration of the [Element] that is this [BuildContext].
  Widget get widget;

  /// Whether the [Widget] this context is associated with is currently
  /// mounted in the widget tree.
  bool get mounted;

  /// Obtains the nearest widget of the given type [T], which must be the type of an
  /// [InheritedWidget] subclass, and registers this build context with that widget.
  T? dependOnInheritedWidgetOfExactType<T extends InheritedWidget>({
    Object? aspect,
  });

  /// Obtains the nearest [InheritedElement] of the given type [T], without registering
  /// a dependency on it.
  InheritedElement?
  getElementForInheritedWidgetOfExactType<T extends InheritedWidget>();

  /// Registers this context as a dependent of the given inherited [ancestor].
  ///
  /// This mirrors Flutter's low-level inherited dependency primitive and is used
  /// by [InheritedModel] when an aspect is provided by an ancestor above a
  /// nearer model that does not support that aspect.
  InheritedWidget dependOnInheritedElement(
    InheritedElement ancestor, {
    Object? aspect,
  });

  /// Obtains the nearest widget of the given type [T], which must be the type of an
  /// [InheritedWidget] subclass, without registering this build context with that widget.
  T? getInheritedWidgetOfExactType<T extends InheritedWidget>();
}
