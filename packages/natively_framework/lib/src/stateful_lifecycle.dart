// StatefulWidget, State, and StatefulElement implementations for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';

import 'build_context.dart';
import 'component_element.dart';
import 'widget.dart';

enum _StateLifecycle { created, initialized, ready, defunct }

/// A widget that has mutable state.
///
/// State is information that can be read synchronously when the widget is built
/// and can change during the lifetime of the widget.
abstract class StatefulWidget extends Widget {
  /// Initializes [key] for subclasses.
  const StatefulWidget({super.key});

  /// Creates a [StatefulElement] to manage this widget's location in the tree.
  @override
  StatefulElement createElement() => StatefulElement(this);

  /// Creates the mutable state for this widget at a given location in the tree.
  State createState();
}

/// The logic and internal state for a [StatefulWidget].
abstract class State<T extends StatefulWidget> {
  T? _widget;

  /// The current configuration.
  ///
  /// Initialized before [initState] is called, and updated before
  /// [didUpdateWidget].
  T get widget => _widget!;

  StatefulElement? _element;

  /// The location in the tree where this widget builds.
  BuildContext get context {
    assert(
      _element != null,
      'This widget has been unmounted, so the State no longer has a context '
      '(and should be considered defunct).\n'
      'Consider cancelling active work during dispose or using mounted before '
      'accessing context.',
    );
    if (_element == null) {
      throw FrameworkError(
        'State.context accessed on unmounted or defunct State.',
      );
    }
    return _element!;
  }

  /// Whether this [State] object is currently associated with an element.
  bool get mounted => _element != null;

  _StateLifecycle _lifecycleState = _StateLifecycle.created;

  bool _debugTypesAreRight(Widget widget) => widget is T;

  /// Called when this object is inserted into the tree.
  void initState() {
    assert(
      _lifecycleState == _StateLifecycle.created,
      'initState() called when State is in $_lifecycleState',
    );
  }

  /// Called whenever the widget configuration changes.
  void didUpdateWidget(covariant T oldWidget) {}

  /// Called when a dependency of this [State] object changes.
  void didChangeDependencies() {}

  /// Called when this object is reinserted into the tree after being deactivated.
  void activate() {}

  /// Called when this object is removed from the tree.
  void deactivate() {}

  /// Called when this object is removed from the tree permanently.
  ///
  /// Overrides must call `super.dispose()`.
  void dispose() {
    assert(
      _lifecycleState == _StateLifecycle.ready,
      'dispose() called when State is in $_lifecycleState',
    );
    _lifecycleState = _StateLifecycle.defunct;
  }

  /// Describes the part of the user interface represented by this widget.
  Widget build(BuildContext context);

  /// Notify the framework that the internal state of this object has changed.
  void setState(void Function() fn) {
    assert(
      _lifecycleState != _StateLifecycle.defunct,
      'setState() called after dispose(): $this\n'
      'This error happens if you call setState() on a State object for a widget '
      'that no longer appears in the widget tree.',
    );
    if (_lifecycleState == _StateLifecycle.defunct) {
      throw FrameworkError('setState() called after dispose(): $this');
    }

    assert(
      _lifecycleState != _StateLifecycle.created || mounted,
      'setState() called in constructor: $this\n'
      'This happens when you call setState() on a State object for a widget that '
      'has not been inserted into the widget tree yet.',
    );
    if (_lifecycleState == _StateLifecycle.created && !mounted) {
      throw FrameworkError('setState() called in constructor: $this');
    }

    final Object? result = (fn as dynamic)();
    assert(
      result is! Future,
      'setState() callback argument returned a Future.\n'
      'The setState() method on $this was called with a closure or method that '
      'returned a Future. Maybe it is marked as async.',
    );
    if (result is Future) {
      throw FrameworkError('setState() callback argument returned a Future.');
    }

    _element?.markNeedsBuild();
  }
}

/// An [Element] that uses a [StatefulWidget] as its configuration.
class StatefulElement extends ComponentElement {
  /// Creates an element that uses the given widget as its configuration.
  StatefulElement(StatefulWidget widget) : super(widget) {
    final State<StatefulWidget> createdState = widget.createState();

    if (!createdState._debugTypesAreRight(widget)) {
      throw FrameworkError(
        '${widget.runtimeType}.createState() returned '
        '${createdState.runtimeType}, whose State type is not compatible with '
        '${widget.runtimeType}.',
      );
    }
    if (createdState._element != null || createdState._widget != null) {
      throw FrameworkError(
        '${widget.runtimeType}.createState() returned a State instance that is '
        'already associated with another StatefulElement. createState() must '
        'return a fresh State instance each time.',
      );
    }

    _state = createdState;
    createdState._element = this;
    createdState._widget = widget;
  }

  State<StatefulWidget>? _state;

  /// The [State] instance associated with this location in the tree.
  State<StatefulWidget> get state => _state!;

  @override
  Widget build() => state.build(this);

  @override
  void firstBuild() {
    state.initState();
    state._lifecycleState = _StateLifecycle.initialized;
    state.didChangeDependencies();
    state._lifecycleState = _StateLifecycle.ready;
    super.firstBuild();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    state.didChangeDependencies();
  }

  @override
  void update(StatefulWidget newWidget) {
    super.update(newWidget);
    final oldWidget = state.widget;
    state._widget = newWidget;
    state.didUpdateWidget(oldWidget);
    rebuild(force: true);
  }

  @override
  void activate() {
    super.activate();
    state.activate();
    markNeedsBuild();
  }

  @override
  void deactivate() {
    state.deactivate();
    super.deactivate();
  }

  @override
  void unmount() {
    super.unmount();
    final currentState = state;
    currentState.dispose();
    if (currentState._lifecycleState != _StateLifecycle.defunct) {
      throw FrameworkError(
        '${currentState.runtimeType}.dispose() did not call super.dispose().',
      );
    }
    currentState._element = null;
    _state = null;
  }
}
