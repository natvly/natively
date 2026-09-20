// SliverChildDelegate and implementations for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/API_FIDELITY.md, and ADR-0018.

import 'package:natively_framework/natively_framework.dart';

/// Signature for a function that creates a widget for a given index, but may return null.
typedef NullableIndexedWidgetBuilder =
    Widget? Function(BuildContext context, int index);

/// Signature for a function that creates a widget for a given index.
typedef IndexedWidgetBuilder = Widget Function(BuildContext context, int index);

/// Signature for finding the index of a child given a [Key].
typedef ChildIndexGetter = int? Function(Key key);

/// An abstract delegate that supplies children for lazy scroll containers.
abstract class SliverChildDelegate {
  /// Abstract const constructor.
  const SliverChildDelegate();

  /// Returns the child for the given [index], or `null` if [index] is out of range.
  Widget? build(BuildContext context, int index);

  /// Returns the estimated number of children, or `null` if the count is unknown/infinite.
  int? get estimatedChildCount => null;

  /// Returns the key for the child at [index], if known without building it.
  Key? keyForIndex(int index) => null;

  /// Returns the current logical index for [key], when the delegate can answer
  /// that question without relying on the previous physical slot.
  int? findIndexByKey(Key key) => null;

  /// Returns whether this delegate has changed in a way that requires rebuilding children.
  bool shouldRebuild(covariant SliverChildDelegate oldDelegate);
}

/// A [SliverChildDelegate] that uses a builder callback to construct children lazily.
class SliverChildBuilderDelegate extends SliverChildDelegate {
  /// Creates a delegate that supplies children using the given [builder].
  SliverChildBuilderDelegate(
    this.builder, {
    this.childCount,
    this.findChildIndexCallback,
  }) {
    if (childCount != null && childCount! < 0) {
      throw ArgumentError.value(
        childCount,
        'childCount',
        'childCount must be non-negative',
      );
    }
  }

  /// The builder callback used to create children lazily.
  final NullableIndexedWidgetBuilder builder;

  /// The total number of children, or `null` if unbounded.
  final int? childCount;

  /// Optional callback to find the index of a child with the given key.
  final ChildIndexGetter? findChildIndexCallback;

  @override
  Widget? build(BuildContext context, int index) {
    if (index < 0 || (childCount != null && index >= childCount!)) {
      return null;
    }
    return builder(context, index);
  }

  @override
  int? get estimatedChildCount => childCount;

  @override
  int? findIndexByKey(Key key) => findChildIndexCallback?.call(key);

  @override
  bool shouldRebuild(covariant SliverChildBuilderDelegate oldDelegate) => true;
}

/// A [SliverChildDelegate] that wraps an explicit list of child widgets.
class SliverChildListDelegate extends SliverChildDelegate {
  /// Creates a delegate that supplies children from the given [children] list.
  const SliverChildListDelegate(this.children);

  /// The list of child widgets.
  final List<Widget> children;

  @override
  Widget? build(BuildContext context, int index) {
    if (index < 0 || index >= children.length) {
      return null;
    }
    return children[index];
  }

  @override
  int? get estimatedChildCount => children.length;

  @override
  Key? keyForIndex(int index) {
    if (index >= 0 && index < children.length) {
      return children[index].key;
    }
    return null;
  }

  @override
  int? findIndexByKey(Key key) {
    for (var index = 0; index < children.length; index++) {
      if (children[index].key == key) return index;
    }
    return null;
  }

  @override
  bool shouldRebuild(covariant SliverChildListDelegate oldDelegate) {
    return oldDelegate.children != children;
  }
}
