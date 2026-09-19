// InheritedModel implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'build_context.dart';
import 'element.dart';
import 'inherited_element.dart';
import 'inherited_widget.dart';

/// An [InheritedWidget] that's intended to be used as the base class for
/// models whose dependents may only depend on parts or "aspects" of the model.
abstract class InheritedModel<T> extends InheritedWidget {
  /// Abstract const constructor.
  const InheritedModel({super.key, required super.child});

  @override
  InheritedModelElement<T> createElement() => InheritedModelElement<T>(this);

  /// Return true if the changes between [oldWidget] and this widget warrant
  /// rebuilding the [dependencies].
  bool updateShouldNotifyDependent(
    covariant InheritedModel<T> oldWidget,
    Set<T> dependencies,
  );

  /// Is [aspect] supported by this [InheritedModel]?
  bool isSupportedAspect(Object aspect) => true;

  // Adds every model of type T from [context] up to and including the first
  // model that supports [aspect]. This matches Flutter's InheritedModel
  // shadowing semantics: a nearer model may intentionally expose only a
  // subset of aspects while an ancestor supplies the rest.
  static void _findModels<T extends InheritedModel<Object>>(
    BuildContext context,
    Object aspect,
    List<InheritedElement> results,
  ) {
    final model = context.getElementForInheritedWidgetOfExactType<T>();
    if (model == null) {
      return;
    }

    results.add(model);

    final modelWidget = model.widget;
    assert(modelWidget is T);
    if ((modelWidget as T).isSupportedAspect(aspect)) {
      return;
    }

    final modelParent = model.parent;
    if (modelParent == null) {
      return;
    }

    _findModels<T>(modelParent, aspect, results);
  }

  /// Makes [context] dependent on the requested [aspect] of an
  /// [InheritedModel] of type [T].
  ///
  /// If [aspect] is null, this is equivalent to depending on the nearest model
  /// for all aspects. If an aspect is supplied, dependencies are registered on
  /// every same-type model up to and including the first model whose
  /// [isSupportedAspect] returns true, matching Flutter 3.47.2 semantics.
  static T? inheritFrom<T extends InheritedModel<Object>>(
    BuildContext context, {
    Object? aspect,
  }) {
    if (aspect == null) {
      return context.dependOnInheritedWidgetOfExactType<T>();
    }

    final models = <InheritedElement>[];
    _findModels<T>(context, aspect, models);
    if (models.isEmpty) {
      return null;
    }

    final lastModel = models.last;
    for (final model in models) {
      final value =
          context.dependOnInheritedElement(model, aspect: aspect) as T;
      if (identical(model, lastModel)) {
        return value;
      }
    }

    assert(false, 'InheritedModel lookup ended without a supporting model.');
    return null;
  }
}

/// An [InheritedElement] for an [InheritedModel].
class InheritedModelElement<T> extends InheritedElement {
  /// Creates an element that uses the given widget as its configuration.
  InheritedModelElement(InheritedModel<T> super.widget);

  @override
  void updateDependencies(Element dependent, Object? aspect) {
    final dependencies = getDependencies(dependent) as Set<T>?;
    if (dependencies != null && dependencies.isEmpty) {
      // An empty set indicates dependency on all aspects.
      return;
    }
    if (aspect == null) {
      setDependencies(dependent, <T>{});
    } else {
      assert(aspect is T, 'Aspect $aspect is not of expected type $T');
      final newDependencies = dependencies ?? <T>{};
      newDependencies.add(aspect as T);
      setDependencies(dependent, newDependencies);
    }
  }

  @override
  void notifyDependent(
    covariant InheritedModel<T> oldWidget,
    Element dependent,
  ) {
    final dependencies = getDependencies(dependent) as Set<T>?;
    if (dependencies == null) {
      return;
    }
    if (dependencies.isEmpty ||
        (widget as InheritedModel<T>).updateShouldNotifyDependent(
          oldWidget,
          dependencies,
        )) {
      dependent.didChangeDependencies();
    }
  }
}
