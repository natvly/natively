// Element lifecycle and hierarchy implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'package:natively_foundation/natively_foundation.dart';

import 'build_context.dart';
import 'inherited_element.dart';
import 'inherited_widget.dart';
import 'scheduler.dart';
import 'widget.dart';

/// Signature for callbacks that visit elements in [Element.visitChildren].
typedef ElementVisitor = void Function(Element element);

enum _ElementLifecycle { initial, active, inactive, defunct }

/// An instantiation of a [Widget] at a particular location in the tree.
///
/// Elements persist across compatible widget updates. They form the underlying
/// logical tree that manages state and lifecycle.
abstract class Element implements BuildContext {
  /// Creates an element that uses the given widget as its configuration.
  Element(Widget widget) : _widget = widget;

  _ElementLifecycle _lifecycleState = _ElementLifecycle.initial;

  Element? _parent;

  /// The parent element in the tree, or `null` if this is the root.
  Element? get parent => _parent;

  int _depth = 0;

  /// An integer that is guaranteed to be greater than the parent's, if any.
  int get depth => _depth;

  Object? _slot;

  /// Information set by the parent to define where this child fits in its
  /// parent's child list.
  Object? get slot => _slot;

  ElementScheduler? _scheduler;

  /// The scheduler responsible for processing dirty rebuilds for this element.
  ElementScheduler? get scheduler => _scheduler;

  /// Assigns the scheduler for this element (typically used on root elements).
  void assignScheduler(ElementScheduler scheduler) {
    _scheduler = scheduler;
  }

  /// The map of [InheritedElement] ancestors available to this element.
  Map<Type, InheritedElement>? inheritedElements;

  Set<InheritedElement>? _dependencies;

  /// Updates the [inheritedElements] map.
  void updateInheritance() {
    assert(_lifecycleState == _ElementLifecycle.active);
    inheritedElements = _parent?.inheritedElements;
  }

  Widget? _widget;

  @override
  Widget get widget => _widget!;

  /// Matches Flutter's Element.mounted contract for the supported subset:
  /// an element remains mounted while inactive and becomes unmounted only after
  /// its widget reference is cleared during [unmount].
  @override
  bool get mounted => _widget != null;

  /// Internal scheduler membership; inactive native-leased elements are excluded.
  bool get isActive => _lifecycleState == _ElementLifecycle.active;

  /// Whether this active element belongs to the retained layout configuration scope.
  bool isActiveDescendantOf(Element scopeRoot) {
    if (!isActive) return false;
    for (Element? current = this; current != null; current = current.parent) {
      if (!current.isActive) return false;
      if (identical(current, scopeRoot)) return true;
    }
    return false;
  }

  /// Failure recovery only: directly updated dirty descendants need queue records
  /// even when markNeedsBuild's already-dirty early return would do nothing.
  void scheduleDirtyDescendantsForRetry() {
    if (!isActive) return;
    if (dirty) _scheduler?.scheduleBuildFor(this);
    visitChildren((child) => child.scheduleDirtyDescendantsForRetry());
  }

  /// Whether this element has been marked as needing a rebuild.
  bool get dirty => _dirty;
  bool _dirty = true;

  /// Unresolved build work waits for fresh input, not another frame.
  bool get buildFailed => _buildFailed;
  bool _buildFailed = false;

  void retainBuildFailure() {
    _buildFailed = true;
    _dirty = true;
  }

  void permitBuildRecovery() {
    _buildFailed = false;
    visitChildren((child) => child.permitBuildRecovery());
  }

  bool get hasFailedBuildInSubtree {
    var failed = _buildFailed;
    visitChildren((child) => failed |= child.hasFailedBuildInSubtree);
    return failed;
  }

  /// Marks the element as dirty and schedules it for rebuild.
  void markNeedsBuild() {
    assert(
      _lifecycleState != _ElementLifecycle.defunct,
      'markNeedsBuild() called on defunct element: $this',
    );
    if (_lifecycleState != _ElementLifecycle.active) {
      return;
    }
    if (_dirty && !_buildFailed) {
      // A child may already be dirty when an ancestor's build fails. Fresh
      // input on that child must still make the retained build eligible.
      Element? ancestor = _parent;
      while (ancestor != null && !ancestor.buildFailed) {
        ancestor = ancestor.parent;
      }
      if (ancestor == null) return;
    }
    _buildFailed = false;
    _dirty = true;
    _scheduler?.scheduleBuildFor(this);
  }

  /// Causes the element to update its configuration.
  ///
  /// Rebuilds only if [dirty] is true or [force] is true.
  @pragma('vm:notify-debugger-on-exception')
  void rebuild({bool force = false}) {
    assert(_lifecycleState != _ElementLifecycle.initial);
    if (_lifecycleState != _ElementLifecycle.active || (!_dirty && !force)) {
      return;
    }
    try {
      performRebuild();
      _buildFailed = false;
      assert(!_dirty);
    } catch (error, stack) {
      _scheduler?.recordBuildFailure(error, stack, this);
      // Rebuild failure must not silently consume dirty work. The production
      // scheduler retains it without a frame request; new affected input makes
      // the failed work eligible again.
      retainBuildFailure();
      rethrow;
    }
  }

  /// Cause the widget to update itself.
  ///
  /// The base implementation clears the [dirty] flag.
  void performRebuild() {
    _dirty = false;
  }

  /// Add this element to the tree in the given slot of the given parent.
  void mount(Element? parent, Object? newSlot) {
    assert(
      _lifecycleState == _ElementLifecycle.initial,
      'This element is no longer in its initial state ($_lifecycleState)',
    );
    assert(_parent == null, 'This element already has a parent');
    assert(
      parent == null || parent._lifecycleState == _ElementLifecycle.active,
      'Parent ($parent) must be active',
    );

    _parent = parent;
    _slot = newSlot;
    _lifecycleState = _ElementLifecycle.active;
    if (parent != null) {
      _depth = parent.depth + 1;
      _scheduler = parent.scheduler;
    } else {
      _depth = 1;
    }
    updateInheritance();
  }

  /// Change the widget used to configure this element.
  void update(covariant Widget newWidget) {
    assert(
      _lifecycleState == _ElementLifecycle.active,
      'update() called on inactive element: $this',
    );
    assert(
      Widget.canUpdate(widget, newWidget),
      'Cannot update $widget with incompatible $newWidget',
    );
    _widget = newWidget;
  }

  /// Changes the slot that this element occupies in its parent.
  void updateSlot(Object? newSlot) {
    assert(_lifecycleState == _ElementLifecycle.active);
    _slot = newSlot;
  }

  /// Transfers an active branch to the native root's temporary release lease.
  /// Its old logical parent has already removed it from child traversal.
  void detachForNativeLease(Element expectedParent) {
    if (_lifecycleState != _ElementLifecycle.active ||
        !identical(_parent, expectedParent)) {
      throw StateError('Native lease requires an active owned branch.');
    }
    _parent = null;
  }

  /// Keeps native-owned State alive without preserving its removed ancestors or
  /// their inherited Navigator lookup. No build or layout is performed here.
  void attachToNativeLease(Element root) {
    if (_lifecycleState != _ElementLifecycle.active || _parent != null) {
      throw StateError('Native lease requires a detached active branch.');
    }
    _parent = root;
    void update(Element element) {
      element._depth = (element._parent?.depth ?? 0) + 1;
      element._scheduler = root.scheduler;
      if (element._dependencies != null) {
        for (final ancestor in element._dependencies!) {
          ancestor.removeDependent(element);
        }
        element._dependencies!.clear();
      }
      element.updateInheritance();
      element.visitChildren(update);
    }

    update(this);
  }

  /// Transition from the active to the inactive lifecycle state.
  void deactivate() {
    assert(_lifecycleState == _ElementLifecycle.active);
    _lifecycleState = _ElementLifecycle.inactive;
    if (_dependencies != null) {
      for (final ancestor in _dependencies!) {
        ancestor.removeDependent(this);
      }
      _dependencies!.clear();
    }
  }

  /// Transition from the inactive to the active lifecycle state.
  void activate() {
    assert(_lifecycleState == _ElementLifecycle.inactive);
    _lifecycleState = _ElementLifecycle.active;
    updateInheritance();

    // A dirty element may have had its queued rebuild consumed while inactive.
    // Requeue it without changing its dirty state; the scheduler deduplicates
    // any already-pending work.
    if (_dirty) {
      _scheduler?.scheduleBuildFor(this);
    }
  }

  /// Called when an inherited dependency of this element changes.
  void didChangeDependencies() {
    assert(_lifecycleState == _ElementLifecycle.active);
    markNeedsBuild();
  }

  @override
  T? dependOnInheritedWidgetOfExactType<T extends InheritedWidget>({
    Object? aspect,
  }) {
    final ancestor = inheritedElements?[T];
    if (ancestor != null) {
      return dependOnInheritedElement(ancestor, aspect: aspect) as T;
    }
    return null;
  }

  @override
  InheritedElement?
  getElementForInheritedWidgetOfExactType<T extends InheritedWidget>() {
    return inheritedElements?[T];
  }

  @override
  T? getInheritedWidgetOfExactType<T extends InheritedWidget>() {
    return inheritedElements?[T]?.widget as T?;
  }

  /// Registers this element as a dependent of [ancestor].
  @override
  InheritedWidget dependOnInheritedElement(
    InheritedElement ancestor, {
    Object? aspect,
  }) {
    _dependencies ??= <InheritedElement>{};
    _dependencies!.add(ancestor);
    ancestor.updateDependencies(this, aspect);
    return ancestor.widget as InheritedWidget;
  }

  /// Transition from the inactive to the defunct lifecycle state.
  void unmount() {
    assert(_lifecycleState == _ElementLifecycle.inactive);
    _widget = null;
    _lifecycleState = _ElementLifecycle.defunct;
  }

  /// Walks the children of this element.
  void visitChildren(ElementVisitor visitor) {}

  /// Gives the application root one synchronous observation of a changed
  /// child slot. Either side may be absent for insertion or removal. No
  /// native work is performed during reconciliation.
  void Function(Element? replacement)? prepareIncompatibleChildReplacement(
    Element? oldChild,
    Widget? newWidget,
  ) => parent?.prepareIncompatibleChildReplacement(oldChild, newWidget);

  /// Update the given child with the given new configuration.
  Element? updateChild(Element? child, Widget? newWidget, Object? newSlot) {
    if (newWidget == null) {
      if (child != null) {
        final completeReplacement = prepareIncompatibleChildReplacement(
          child,
          null,
        );
        deactivateChild(child);
        completeReplacement?.call(null);
      }
      return null;
    }

    final Element newChild;
    if (child != null) {
      if (child.widget == newWidget) {
        if (child.slot != newSlot) {
          child.updateSlot(newSlot);
        }
        newChild = child;
      } else if (Widget.canUpdate(child.widget, newWidget)) {
        if (child.slot != newSlot) {
          child.updateSlot(newSlot);
        }
        try {
          child.update(newWidget);
        } catch (error, stack) {
          _scheduler?.recordBuildFailure(error, stack, child);
          rethrow;
        }
        assert(child.widget == newWidget);
        newChild = child;
      } else {
        final completeReplacement = prepareIncompatibleChildReplacement(
          child,
          newWidget,
        );
        deactivateChild(child);
        newChild = inflateWidget(newWidget, newSlot);
        completeReplacement?.call(newChild);
      }
    } else {
      final completeInsertion = prepareIncompatibleChildReplacement(
        null,
        newWidget,
      );
      newChild = inflateWidget(newWidget, newSlot);
      completeInsertion?.call(newChild);
    }

    return newChild;
  }

  /// Inflates the given widget into a new element and mounts it as a child.
  @pragma('vm:notify-debugger-on-exception')
  Element inflateWidget(Widget newWidget, Object? newSlot) {
    Element? newChild;
    try {
      newChild = scopedChildElement(newWidget) ?? newWidget.createElement();
      newChild.mount(this, newSlot);
      return newChild;
    } catch (error, stack) {
      _scheduler?.recordBuildFailure(error, stack, this, child: newWidget);
      // The parent has not published this child yet. It still owns cleanup of
      // State created before an initial build failed.
      if (newChild?._lifecycleState == _ElementLifecycle.active) {
        deactivateChild(newChild!);
      }
      rethrow;
    }
  }

  /// Opt-in logical content selection before a native/layout leaf is registered.
  /// Ordinary branches return null; scoped owners validate each admitted wrapper.
  Element? scopedChildElement(Widget child) =>
      parent?.scopedChildElement(child);

  /// Completes normal component reconciliation inside an opted-in content scope.
  /// The scope may schedule its configuration through the existing dirty queue.
  void scopedChildReconciled() => parent?.scopedChildReconciled();

  /// Deactivates and permanently unmounts the child element.
  void deactivateChild(Element child) {
    assert(child._parent == this);
    child._parent = null;
    _deactivateSubtree(child);
    _unmountSubtree(child);
  }

  static void _deactivateSubtree(Element element) {
    element.deactivate();
    element.visitChildren(_deactivateSubtree);
  }

  static void _unmountSubtree(Element element) {
    element.visitChildren(_unmountSubtree);
    element.unmount();
  }

  /// Updates the children of this element to use [newWidgets].
  ///
  /// Keyed children can move while retaining Element and State identity. Sibling
  /// keys must be unique in both the existing and desired child lists.
  List<Element> updateChildren(
    List<Element> oldChildren,
    List<Widget> newWidgets,
  ) {
    _verifyUniqueWidgetKeys(
      oldChildren.map((element) => element.widget),
      'existing children',
    );
    _verifyUniqueWidgetKeys(newWidgets, 'new children');

    var newChildrenTop = 0;
    var oldChildrenTop = 0;
    var newChildrenBottom = newWidgets.length - 1;
    var oldChildrenBottom = oldChildren.length - 1;

    final newChildren = List<Element?>.filled(newWidgets.length, null);

    // 1. Sync the common prefix.
    while (oldChildrenTop <= oldChildrenBottom &&
        newChildrenTop <= newChildrenBottom) {
      final oldChild = oldChildren[oldChildrenTop];
      final newWidget = newWidgets[newChildrenTop];
      if (!Widget.canUpdate(oldChild.widget, newWidget)) {
        break;
      }
      newChildren[newChildrenTop] = updateChild(
        oldChild,
        newWidget,
        newChildrenTop,
      )!;
      oldChildrenTop++;
      newChildrenTop++;
    }

    // 2. Identify, but do not yet sync, the common suffix.
    while (oldChildrenTop <= oldChildrenBottom &&
        newChildrenTop <= newChildrenBottom) {
      final oldChild = oldChildren[oldChildrenBottom];
      final newWidget = newWidgets[newChildrenBottom];
      if (!Widget.canUpdate(oldChild.widget, newWidget)) {
        break;
      }
      oldChildrenBottom--;
      newChildrenBottom--;
    }

    // Incompatible widgets at the same positions can replace their slots in
    // one update when their keys agree. Report both sides of each replacement
    // so the root does not mistake it for a removal followed by a refill.
    while (oldChildrenBottom == newChildrenBottom &&
        newChildrenTop <= newChildrenBottom) {
      final oldChild = oldChildren[oldChildrenTop];
      final newWidget = newWidgets[newChildrenTop];
      if (oldChild.widget.key != newWidget.key ||
          Widget.canUpdate(oldChild.widget, newWidget)) {
        break;
      }

      newChildren[newChildrenTop] = updateChild(
        oldChild,
        newWidget,
        newChildrenTop,
      )!;
      oldChildrenTop++;
      newChildrenTop++;
    }

    // 3. Index keyed old children in the unmatched middle. Unkeyed children in
    // the middle cannot move by identity, so they are removed immediately.
    final oldKeyedChildren = <Key, Element>{};
    for (var i = oldChildrenTop; i <= oldChildrenBottom; i++) {
      final oldChild = oldChildren[i];
      final key = oldChild.widget.key;
      if (key == null) {
        updateChild(oldChild, null, null);
      } else {
        oldKeyedChildren[key] = oldChild;
      }
    }

    // 4. Sync the unmatched new middle, reusing keyed old children where valid.
    while (newChildrenTop <= newChildrenBottom) {
      final newWidget = newWidgets[newChildrenTop];
      Element? oldChild;
      final key = newWidget.key;
      if (key != null) {
        final candidate = oldKeyedChildren[key];
        if (candidate != null &&
            Widget.canUpdate(candidate.widget, newWidget)) {
          oldChild = candidate;
          oldKeyedChildren.remove(key);
        }
      }

      newChildren[newChildrenTop] = updateChild(
        oldChild,
        newWidget,
        newChildrenTop,
      )!;
      newChildrenTop++;
    }

    // 5. Remove any keyed old children that were not reused.
    for (final oldChild in oldKeyedChildren.values) {
      updateChild(oldChild, null, null);
    }

    // 6. Sync the suffix that was identified in step 2.
    var oldBottomCursor = oldChildrenBottom + 1;
    var newBottomCursor = newChildrenBottom + 1;
    while (oldBottomCursor < oldChildren.length &&
        newBottomCursor < newWidgets.length) {
      newChildren[newBottomCursor] = updateChild(
        oldChildren[oldBottomCursor],
        newWidgets[newBottomCursor],
        newBottomCursor,
      )!;
      oldBottomCursor++;
      newBottomCursor++;
    }

    assert(oldBottomCursor == oldChildren.length);
    assert(newBottomCursor == newWidgets.length);

    return [for (final child in newChildren) child!];
  }

  static void _verifyUniqueWidgetKeys(
    Iterable<Widget> widgets,
    String description,
  ) {
    final keys = <Key>{};
    for (final widget in widgets) {
      final key = widget.key;
      if (key != null && !keys.add(key)) {
        throw FrameworkError(
          'Duplicate sibling key $key found in $description. '
          'Keys must be unique among siblings.',
        );
      }
    }
  }

  @override
  String toString() => '$runtimeType(${_widget?.toStringShort() ?? 'DEFUNCT'})';
}
