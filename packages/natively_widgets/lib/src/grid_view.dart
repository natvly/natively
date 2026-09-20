// GridView widget implementations for Natively.
//
// Public API hierarchy follows Flutter 3.47.2. The native-backed
// LazyScrollView remains the internal implementation.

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
    super.primary,
    super.physics,
    super.shrinkWrap,
    super.padding,
    required this.gridDelegate,
    this._addAutomaticKeepAlives = true,
    this._addRepaintBoundaries = true,
    this._addSemanticIndexes = true,
    super.cacheExtent,
    super.scrollCacheExtent,
    List<Widget> children = const <Widget>[],
    int? semanticChildCount,
    super.dragStartBehavior,
    super.clipBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.hitTestBehavior,
  }) : childrenDelegate = SliverChildListDelegate(children),
       _requestedSemanticChildCount = semanticChildCount,
       super(semanticChildCount: semanticChildCount ?? children.length) {
    _validateGridInputs();
  }

  GridView.builder({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.physics,
    super.shrinkWrap,
    super.padding,
    required this.gridDelegate,
    required NullableIndexedWidgetBuilder itemBuilder,
    ChildIndexGetter? findChildIndexCallback,
    int? itemCount,
    this._addAutomaticKeepAlives = true,
    this._addRepaintBoundaries = true,
    this._addSemanticIndexes = true,
    super.cacheExtent,
    super.scrollCacheExtent,
    int? semanticChildCount,
    super.dragStartBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.clipBehavior,
    super.hitTestBehavior,
  }) : childrenDelegate = SliverChildBuilderDelegate(
         itemBuilder,
         childCount: itemCount,
         findChildIndexCallback: findChildIndexCallback,
       ),
       _requestedSemanticChildCount = semanticChildCount,
       super(semanticChildCount: semanticChildCount ?? itemCount) {
    if (itemCount == null) {
      throw UnsupportedError(
        'GridView.builder currently requires itemCount for bounded virtualisation.',
      );
    }
    _validateGridInputs();
  }

  GridView.custom({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.physics,
    super.shrinkWrap,
    super.padding,
    required this.gridDelegate,
    required this.childrenDelegate,
    super.cacheExtent,
    super.scrollCacheExtent,
    super.semanticChildCount,
    super.dragStartBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.clipBehavior,
    super.hitTestBehavior,
  }) : _addAutomaticKeepAlives = true,
       _addRepaintBoundaries = true,
       _addSemanticIndexes = true,
       _requestedSemanticChildCount = semanticChildCount {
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
    super.primary,
    super.physics,
    super.shrinkWrap,
    super.padding,
    required int crossAxisCount,
    double mainAxisSpacing = 0.0,
    double crossAxisSpacing = 0.0,
    double childAspectRatio = 1.0,
    double? mainAxisExtent,
    this._addAutomaticKeepAlives = true,
    this._addRepaintBoundaries = true,
    this._addSemanticIndexes = true,
    super.cacheExtent,
    super.scrollCacheExtent,
    List<Widget> children = const <Widget>[],
    int? semanticChildCount,
    super.dragStartBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.clipBehavior,
    super.hitTestBehavior,
  }) : gridDelegate = SliverGridDelegateWithFixedCrossAxisCount(
         crossAxisCount: crossAxisCount,
         mainAxisSpacing: mainAxisSpacing,
         crossAxisSpacing: crossAxisSpacing,
         childAspectRatio: childAspectRatio,
         mainAxisExtent: mainAxisExtent,
       ),
       childrenDelegate = SliverChildListDelegate(children),
       _requestedSemanticChildCount = semanticChildCount,
       super(semanticChildCount: semanticChildCount ?? children.length) {
    _validateGridInputs();
  }

  GridView.extent({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.physics,
    super.shrinkWrap,
    super.padding,
    required double maxCrossAxisExtent,
    double mainAxisSpacing = 0.0,
    double crossAxisSpacing = 0.0,
    double childAspectRatio = 1.0,
    double? mainAxisExtent,
    this._addAutomaticKeepAlives = true,
    this._addRepaintBoundaries = true,
    this._addSemanticIndexes = true,
    super.cacheExtent,
    super.scrollCacheExtent,
    List<Widget> children = const <Widget>[],
    int? semanticChildCount,
    super.dragStartBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.clipBehavior,
    super.hitTestBehavior,
  }) : gridDelegate = SliverGridDelegateWithMaxCrossAxisExtent(
         maxCrossAxisExtent: maxCrossAxisExtent,
         mainAxisSpacing: mainAxisSpacing,
         crossAxisSpacing: crossAxisSpacing,
         childAspectRatio: childAspectRatio,
         mainAxisExtent: mainAxisExtent,
       ),
       childrenDelegate = SliverChildListDelegate(children),
       _requestedSemanticChildCount = semanticChildCount,
       super(semanticChildCount: semanticChildCount ?? children.length) {
    _validateGridInputs();
  }

  final SliverGridDelegate gridDelegate;
  final SliverChildDelegate childrenDelegate;
  final bool _addAutomaticKeepAlives;
  final bool _addRepaintBoundaries;
  final bool _addSemanticIndexes;
  final int? _requestedSemanticChildCount;

  void _validateGridInputs() {
    if (cacheExtent != null && cacheExtent! < 0.0) {
      throw ArgumentError.value(
        cacheExtent,
        'cacheExtent',
        'must be non-negative',
      );
    }
    if (scrollCacheExtent != null && scrollCacheExtent!.value < 0.0) {
      throw ArgumentError.value(
        scrollCacheExtent!.value,
        'scrollCacheExtent',
        'must be non-negative',
      );
    }
    if (!_addAutomaticKeepAlives ||
        !_addRepaintBoundaries ||
        !_addSemanticIndexes) {
      throw UnsupportedError(
        'Changing automatic keep-alives, repaint boundaries, or semantic indexes is not yet supported.',
      );
    }
    if (_requestedSemanticChildCount != null) {
      throw UnsupportedError(
        'semanticChildCount is not yet wired to Natively native accessibility.',
      );
    }
    validateNativelyBoxScrollView(this);
  }

  @override
  Widget build(BuildContext context) {
    validateNativelyBoxScrollView(this);
    return LazyScrollView(
      scrollDirection: scrollDirection,
      reverse: reverse,
      padding: padding,
      controller: controller,
      cacheExtent: resolveNativelyCacheExtent(this),
      childrenDelegate: childrenDelegate,
      strategy: GridViewportStrategy(gridDelegate: gridDelegate),
    );
  }
}
