// ComponentElement implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'element.dart';
import 'widget.dart';

/// An [Element] that composes other [Element]s.
abstract class ComponentElement extends Element {
  /// Creates an element that uses the given widget as its configuration.
  ComponentElement(super.widget);

  Element? _child;

  /// The current child element of this component.
  Element? get child => _child;

  /// Removes a child from logical traversal without deactivating it. The
  /// native root must immediately adopt and later release the returned branch.
  /// This is reserved for platform-owned presentation retirement.
  Element detachChildForNativeLease(Element child) {
    if (!identical(_child, child)) {
      throw StateError('Native lease child is not owned by this component.');
    }
    _child = null;
    child.detachForNativeLease(this);
    return child;
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    firstBuild();
  }

  /// Initial build pass called during [mount].
  void firstBuild() {
    rebuild();
  }

  @override
  void performRebuild() {
    late final Widget built;
    try {
      built = build();
    } finally {
      // Keep the element dirty throughout build(). This prevents a mark-needs-
      // build request raised from within build from scheduling a redundant pass.
      super.performRebuild();
    }
    try {
      _child = updateChild(_child, built, slot);
    } catch (_) {
      // Incompatible replacement may retire the former child before the new
      // scoped terminal is rejected. Never retain a defunct child for retry.
      if (_child?.isActive == false) _child = null;
      rethrow;
    }
    scopedChildReconciled();
  }

  /// Subclasses should override this method to return the widget subtree.
  Widget build();

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_child != null) {
      visitor(_child!);
    }
  }
}
