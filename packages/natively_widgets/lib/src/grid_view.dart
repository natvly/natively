// GridView widget implementations for Natively.
//
// GridView keeps Flutter's public type hierarchy where it maps cleanly to
// Natively, while exposing only scrolling options the native-backed lazy
// viewport currently implements.

import 'package:natively_framework/natively_framework.dart';
import 'lazy_viewport.dart';
import 'scroll_view.dart';
import 'scroll_view_internal.dart';
import 'sliver_child_delegate.dart';
import 'sliver_grid_delegate.dart';

/// A scrollable, 2D array of widgets that creates its children lazily.
class GridView extends BoxScrollView {
  GridView({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.padding,
    required this.gridDelegate,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    List<Widget> children = const <Widget>[],
  }) : childrenDelegate = SliverChildListDelegate(children) {
    _validateGridInputs();
  }

  GridView.builder({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.padding,
    required this.gridDelegate,
    required NullableIndexedWidgetBuilder itemBuilder,
    ChildIndexGetter? findChildIndexCallback,
    required int itemCount,
    super.cacheExtent,
    super.keyboardDismissBehavior,
  }) : childrenDelegate = SliverChildBuilderDelegate(
         itemBuilder,
         childCount: itemCount,
         findChildIndexCallback: findChildIndexCallback,
       ) {
    if (itemCount < 0) {
      throw ArgumentError.value(itemCount, 'itemCount', 'must be non-negative');
    }
    _validateGridInputs();
  }

  GridView.custom({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.padding,
    required this.gridDelegate,
    required this.childrenDelegate,
    super.cacheExtent,
    super.keyboardDismissBehavior,
  }) {
    if (childrenDelegate.estimatedChildCount == null) {
      throw UnsupportedError(
        'GridView.custom currently requires a delegate with a finite child count.',
      );
    }
    _validateGridInputs();
  }

  GridView.count({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.padding,
    required int crossAxisCount,
    double mainAxisSpacing = 0.0,
    double crossAxisSpacing = 0.0,
    double childAspectRatio = 1.0,
    double? mainAxisExtent,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    List<Widget> children = const <Widget>[],
  }) : gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
         crossAxisCount: crossAxisCount,
         mainAxisSpacing: mainAxisSpacing,
         crossAxisSpacing: crossAxisSpacing,
         childAspectRatio: childAspectRatio,
         mainAxisExtent: mainAxisExtent,
       ),
       childrenDelegate = SliverChildListDelegate(children) {
    _validateGridInputs();
  }

  GridView.extent({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.padding,
    required double maxCrossAxisExtent,
    double mainAxisSpacing = 0.0,
    double crossAxisSpacing = 0.0,
    double childAspectRatio = 1.0,
    double? mainAxisExtent,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    List<Widget> children = const <Widget>[],
  }) : gridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
         maxCrossAxisExtent: maxCrossAxisExtent,
         mainAxisSpacing: mainAxisSpacing,
         crossAxisSpacing: crossAxisSpacing,
         childAspectRatio: childAspectRatio,
         mainAxisExtent: mainAxisExtent,
       ),
       childrenDelegate = SliverChildListDelegate(children) {
    _validateGridInputs();
  }

  final SliverGridDelegate gridDelegate;
  final SliverChildDelegate childrenDelegate;

  void _validateGridInputs() {
    if (cacheExtent != null && cacheExtent! < 0.0) {
      throw ArgumentError.value(
        cacheExtent,
        'cacheExtent',
        'must be non-negative',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return buildNativelyBoxScrollView(
      context: context,
      view: this,
      buildViewport: (effectivePadding) => LazyScrollView(
        scrollDirection: scrollDirection,
        reverse: reverse,
        padding: effectivePadding,
        controller: controller,
        cacheExtent: resolveNativelyCacheExtent(this),
        keyboardDismissBehavior:
            keyboardDismissBehavior ?? ScrollViewKeyboardDismissBehavior.manual,
        childrenDelegate: childrenDelegate,
        strategy: GridViewportStrategy(gridDelegate: gridDelegate),
      ),
    );
  }
}
