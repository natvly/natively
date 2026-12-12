// InheritedElement implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'component_element.dart';
import 'element.dart';
import 'inherited_widget.dart';
import 'widget.dart';

/// An [Element] that uses an [InheritedWidget] as its configuration.
class InheritedElement extends ComponentElement {
  /// Creates an element that uses the given widget as its configuration.
  InheritedElement(InheritedWidget super.widget);

  final Map<Element, Object?> _dependents = <Element, Object?>{};

  @override
  Widget build() => (widget as InheritedWidget).child;

  @override
  void updateInheritance() {
    assert(mounted);
    final incoming = parent?.inheritedElements;
    if (incoming != null) {
      inheritedElements = Map<Type, InheritedElement>.from(incoming);
    } else {
      inheritedElements = <Type, InheritedElement>{};
    }
    inheritedElements![widget.runtimeType] = this;
  }

  /// Sets the value of [getDependencies] for the given [dependent].
  void setDependencies(Element dependent, Object? value) {
    _dependents[dependent] = value;
  }

  /// Returns the dependencies value for the given [dependent].
  Object? getDependencies(Element dependent) => _dependents[dependent];

  /// Updates the dependencies for the given [dependent] element when using an [aspect].
  void updateDependencies(Element dependent, Object? aspect) {
    setDependencies(dependent, null);
  }

  /// Removes the given [dependent] from the set of elements depending on this element.
  void removeDependent(Element dependent) {
    _dependents.remove(dependent);
  }

  @override
  void update(covariant InheritedWidget newWidget) {
    final oldWidget = widget as InheritedWidget;
    super.update(newWidget);
    updated(oldWidget);
    rebuild(force: true);
  }

  /// Called by [update] when the configuration changes.
  void updated(InheritedWidget oldWidget) {
    if ((widget as InheritedWidget).updateShouldNotify(oldWidget)) {
      notifyClients(oldWidget);
    }
  }

  /// Notifies all dependent elements that the widget has changed.
  void notifyClients(InheritedWidget oldWidget) {
    Object? firstError;
    StackTrace? firstStack;
    for (final dependent in List<Element>.from(_dependents.keys)) {
      try {
        notifyDependent(oldWidget, dependent);
      } catch (error, stack) {
        firstError ??= error;
        firstStack ??= stack;
      }
    }
    if (firstError != null) Error.throwWithStackTrace(firstError, firstStack!);
  }

  /// Notifies a specific [dependent] element that the widget has changed.
  void notifyDependent(InheritedWidget oldWidget, Element dependent) {
    dependent.didChangeDependencies();
  }
}
