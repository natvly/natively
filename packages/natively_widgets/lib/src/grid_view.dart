// GridView widget implementations for Natively.
//
// Conforms to docs/MODULE_BOUNDARIES.md, docs/API_FIDELITY.md, and ADR-0018.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'lazy_viewport.dart';
import 'scroll_controller.dart';
import 'sliver_child_delegate.dart';
import 'sliver_grid_delegate.dart';

/// A scrollable, 2D array of widgets that creates its children lazily.
class GridView extends StatelessWidget {
  /// Creates a scrollable, 2D array of widgets with a custom [SliverGridDelegate].
  GridView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.padding,
    required this.gridDelegate,
    this.cacheExtent = 250.0,
    List<Widget> children = const <Widget>[],
  }) : childrenDelegate = SliverChildListDelegate(children) {
    _validateCacheExtent(cacheExtent);
  }

  /// Creates a scrollable, 2D array of widgets that are created on demand.
  GridView.builder({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.padding,
    required this.gridDelegate,
    required NullableIndexedWidgetBuilder itemBuilder,
    int? itemCount,
    ChildIndexGetter? findChildIndexCallback,
    this.cacheExtent = 250.0,
  }) : childrenDelegate = SliverChildBuilderDelegate(
         itemBuilder,
         childCount: itemCount,
         findChildIndexCallback: findChildIndexCallback,
       ) {
    if (itemCount == null) {
      throw UnsupportedError(
        'GridView.builder currently requires itemCount for bounded virtualisation.',
      );
    }
    _validateCacheExtent(cacheExtent);
  }

  /// Creates a scrollable, 2D array of widgets with a fixed number of tiles in the cross axis.
  GridView.count({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.padding,
    required int crossAxisCount,
    double mainAxisSpacing = 0.0,
    double crossAxisSpacing = 0.0,
    double childAspectRatio = 1.0,
    double? mainAxisExtent,
    this.cacheExtent = 250.0,
    List<Widget> children = const <Widget>[],
  }) : gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
         crossAxisCount: crossAxisCount,
         mainAxisSpacing: mainAxisSpacing,
         crossAxisSpacing: crossAxisSpacing,
         childAspectRatio: childAspectRatio,
         mainAxisExtent: mainAxisExtent,
       ),
       childrenDelegate = SliverChildListDelegate(children) {
    _validateCacheExtent(cacheExtent);
  }

  /// Creates a scrollable, 2D array of widgets with tiles that each have a maximum cross-axis extent.
  GridView.extent({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.padding,
    required double maxCrossAxisExtent,
    double mainAxisSpacing = 0.0,
    double crossAxisSpacing = 0.0,
    double childAspectRatio = 1.0,
    double? mainAxisExtent,
    this.cacheExtent = 250.0,
    List<Widget> children = const <Widget>[],
  }) : gridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
         maxCrossAxisExtent: maxCrossAxisExtent,
         mainAxisSpacing: mainAxisSpacing,
         crossAxisSpacing: crossAxisSpacing,
         childAspectRatio: childAspectRatio,
         mainAxisExtent: mainAxisExtent,
       ),
       childrenDelegate = SliverChildListDelegate(children) {
    _validateCacheExtent(cacheExtent);
  }

  /// Creates a scrollable, 2D array of widgets with both custom delegates.
  GridView.custom({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.padding,
    required this.gridDelegate,
    required this.childrenDelegate,
    this.cacheExtent = 250.0,
  }) {
    _validateCacheExtent(cacheExtent);
    if (childrenDelegate.estimatedChildCount == null) {
      throw UnsupportedError(
        'GridView.custom currently requires a delegate with a finite child count.',
      );
    }
  }

  static void _validateCacheExtent(double cacheExtent) {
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

  /// A delegate that controls the layout of the children within the [GridView].
  final SliverGridDelegate gridDelegate;

  /// A delegate that provides the children for the [GridView].
  final SliverChildDelegate childrenDelegate;

  /// The extent of the cache area in logical pixels before and after the viewport.
  final double cacheExtent;

  @override
  Widget build(BuildContext context) {
    return LazyScrollView(
      scrollDirection: scrollDirection,
      reverse: reverse,
      padding: padding,
      controller: controller,
      cacheExtent: cacheExtent,
      childrenDelegate: childrenDelegate,
      strategy: GridViewportStrategy(gridDelegate: gridDelegate),
    );
  }
}
