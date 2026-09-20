// ListView widget implementations for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/API_FIDELITY.md, and ADR-0018.

import 'dart:math';

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'lazy_viewport.dart';
import 'scroll_controller.dart';
import 'sliver_child_delegate.dart';

/// A scrollable, linear list of widgets that creates its children lazily.
class ListView extends StatelessWidget {
  /// Creates a scrollable, linear array of widgets from an explicit [List].
  ListView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.padding,
    this.itemExtent,
    Widget? prototypeItem,
    double cacheExtent = 250.0,
    List<Widget> children = const <Widget>[],
  }) : childrenDelegate = SliverChildListDelegate(children),
       cacheExtent = cacheExtent {
    _validateInputs(itemExtent, prototypeItem, cacheExtent);
  }

  /// Creates a scrollable, linear array of widgets that are created on demand.
  ListView.builder({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.padding,
    this.itemExtent,
    Widget? prototypeItem,
    double cacheExtent = 250.0,
    required NullableIndexedWidgetBuilder itemBuilder,
    int? itemCount,
    ChildIndexGetter? findChildIndexCallback,
  }) : childrenDelegate = SliverChildBuilderDelegate(
         itemBuilder,
         childCount: itemCount,
         findChildIndexCallback: findChildIndexCallback,
       ),
       cacheExtent = cacheExtent {
    if (itemCount == null) {
      throw UnsupportedError(
        'ListView.builder currently requires itemCount for bounded virtualisation.',
      );
    }
    _validateInputs(itemExtent, prototypeItem, cacheExtent);
  }

  /// Creates a scrollable, linear array of widgets with a separator between each item.
  ListView.separated({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.padding,
    double cacheExtent = 250.0,
    required NullableIndexedWidgetBuilder itemBuilder,
    required IndexedWidgetBuilder separatorBuilder,
    required int itemCount,
    ChildIndexGetter? findChildIndexCallback,
  }) : itemExtent = null,
       childrenDelegate = SliverChildBuilderDelegate(
         (BuildContext context, int index) {
           final itemIndex = index ~/ 2;
           if (index.isEven) {
             return itemBuilder(context, itemIndex);
           }
           return separatorBuilder(context, itemIndex);
         },
         childCount: max(0, itemCount * 2 - 1),
         findChildIndexCallback: findChildIndexCallback == null
             ? null
             : (Key key) {
                 final itemIndex = findChildIndexCallback(key);
                 return itemIndex == null ? null : itemIndex * 2;
               },
       ),
       cacheExtent = cacheExtent {
    if (itemCount < 0) {
      throw ArgumentError.value(
        itemCount,
        'itemCount',
        'itemCount must be non-negative',
      );
    }
    _validateInputs(null, null, cacheExtent);
  }

  /// Creates a scrollable, linear array of widgets that uses a custom [SliverChildDelegate].
  ListView.custom({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.padding,
    this.itemExtent,
    Widget? prototypeItem,
    this.cacheExtent = 250.0,
    required this.childrenDelegate,
  }) {
    _validateInputs(itemExtent, prototypeItem, cacheExtent);
    if (childrenDelegate.estimatedChildCount == null) {
      throw UnsupportedError(
        'ListView.custom currently requires a delegate with a finite child count.',
      );
    }
  }

  static void _validateInputs(
    double? itemExtent,
    Widget? prototypeItem,
    double cacheExtent,
  ) {
    if (itemExtent != null && itemExtent <= 0.0) {
      throw ArgumentError.value(
        itemExtent,
        'itemExtent',
        'itemExtent must be greater than zero if specified',
      );
    }
    if (prototypeItem != null) {
      throw UnsupportedError(
        'prototypeItem is deferred until prototype measurement can be implemented truthfully.',
      );
    }
    if (cacheExtent < 0.0) {
      throw ArgumentError.value(
        cacheExtent,
        'cacheExtent',
        'cacheExtent must be non-negative',
      );
    }
  }

  /// The axis along which the scroll view scrolls.
  final Axis scrollDirection;

  /// Whether the scroll view scrolls in the reading direction.
  final bool reverse;

  /// An object that can be used to control the position of this scroll view.
  final ScrollController? controller;

  /// The amount of space by which to inset the children.
  final EdgeInsetsGeometry? padding;

  /// If non-null, forces the children to have the given extent in the scroll direction.
  final double? itemExtent;

  /// The extent of the cache area in logical pixels before and after the viewport.
  final double cacheExtent;

  /// A delegate that provides the children for the [ListView].
  final SliverChildDelegate childrenDelegate;

  @override
  Widget build(BuildContext context) {
    return LazyScrollView(
      scrollDirection: scrollDirection,
      reverse: reverse,
      padding: padding,
      controller: controller,
      cacheExtent: cacheExtent,
      childrenDelegate: childrenDelegate,
      strategy: ListViewportStrategy(itemExtent: itemExtent),
    );
  }
}
