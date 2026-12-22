// GridView widget implementations for Natively.
//
// GridView is a BoxScrollView backed by Natively's lazy viewport. It exposes
// only scrolling options the native-backed lazy viewport currently implements
// (ADR-0017, ADR-0018).

import 'package:natively_framework/natively_framework.dart';
import 'lazy_viewport.dart';
import 'scroll_view.dart';
import 'scroll_view_internal.dart';
import 'sliver_child_delegate.dart';
import 'sliver_grid_delegate.dart';

/// A scrollable, 2D array of widgets that creates its children lazily.
///
/// Children are placed in rows (for a vertical grid) or columns (for a
/// horizontal grid) whose tile geometry comes from [gridDelegate]. Only the
/// children inside the visible viewport plus [cacheExtent] on each side are
/// built, laid out and given native views. Children that scroll out of that
/// range are unmounted and their [State] is disposed; a child that scrolls
/// back in is built afresh.
///
/// Physical scrolling is native: `UIScrollView` on iOS and
/// `NativelyScrollView` on Android. See [ScrollView] for the platform
/// differences and the controller contract.
///
/// ## Child layout
///
/// Every child is laid out with tight constraints equal to its tile size, so
/// children cannot choose their own size. Because tiles are regular, the
/// scroll range is exact and [ScrollController.jumpTo] computes the
/// destination range directly, building only the children at the destination.
///
/// ## Viewport size
///
/// By default the grid fills the maximum of its incoming constraints on each
/// axis, so give it bounded constraints on both axes. On an axis whose
/// maximum is unbounded it takes the minimum constraint instead, which is
/// usually zero. With [shrinkWrap]
/// the main-axis extent follows the content instead.
///
/// ## Child count and keys
///
/// Every constructor requires a finite number of children. Keys among the
/// built children must be unique; duplicate keys throw a `FrameworkError`.
class GridView extends BoxScrollView {
  /// Creates a grid from an explicit [children] list laid out by
  /// [gridDelegate].
  ///
  /// The widget objects in [children] already exist, but their elements and
  /// native views are still created lazily as they enter the cached range.
  /// [children] defaults to an empty list. Prefer [GridView.builder] for large
  /// grids so that widgets are also created on demand.
  ///
  /// [scrollDirection], [reverse], [controller], [primary], [shrinkWrap],
  /// [keepsEndVisible], [cacheExtent] and
  /// [keyboardDismissBehavior] are described on [ScrollView]; [padding] on
  /// [BoxScrollView].
  ///
  /// Throws an [ArgumentError] if [cacheExtent] is negative, or if [primary] is
  /// `true` while [controller] is non-null.
  GridView({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
    super.padding,
    required this.gridDelegate,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    List<Widget> children = const <Widget>[],
  }) : childrenDelegate = SliverChildListDelegate(children) {
    _validateGridInputs();
  }

  /// Creates a grid whose children are built on demand by [itemBuilder].
  ///
  /// [itemBuilder] is called with an index from 0 to `itemCount - 1` only
  /// when that index enters the cached range, and may be called again for
  /// the same index after it has left and re-entered the range. Returning
  /// null leaves that index without a child.
  ///
  /// [itemCount] is required and must be non-negative and finite; a negative
  /// value throws an [ArgumentError].
  ///
  /// [findChildIndexCallback] maps a child's [Key] to its current index, so
  /// that a keyed child keeps its [State] and native view when items are
  /// inserted, removed or reordered within the built range. Return null for a
  /// key that no longer exists. It defaults to null, in which case built
  /// children are matched by index first and then by key. Two keys mapped to
  /// the same index throw a `FrameworkError`.
  ///
  /// The remaining options are described on [ScrollView], [BoxScrollView] and
  /// [gridDelegate].
  ///
  /// Throws an [ArgumentError] if [cacheExtent] is negative, or if [primary] is
  /// `true` while [controller] is non-null.
  GridView.builder({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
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

  /// Creates a grid whose children come from a custom [childrenDelegate].
  ///
  /// The delegate must report a finite
  /// [SliverChildDelegate.estimatedChildCount]; a delegate that returns null
  /// throws an [UnsupportedError]. For example, a
  /// [SliverChildBuilderDelegate] must be given a `childCount`.
  ///
  /// The remaining options are described on [ScrollView], [BoxScrollView] and
  /// [gridDelegate].
  ///
  /// Throws an [ArgumentError] if [cacheExtent] is negative, or if [primary] is
  /// `true` while [controller] is non-null.
  GridView.custom({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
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

  /// Creates a grid with a fixed number of tiles across the cross axis.
  ///
  /// This is shorthand for [GridView.new] with a
  /// [SliverGridDelegateWithFixedCrossAxisCount]:
  ///
  /// * [crossAxisCount] (required) is the number of tiles across the cross
  ///   axis and must be greater than zero.
  /// * [mainAxisSpacing] and [crossAxisSpacing] are the gaps, in logical
  ///   pixels, between tiles along each axis. Both default to 0.0 and must be
  ///   non-negative.
  /// * Each tile's cross-axis extent is the available cross-axis extent, after
  ///   [padding] and spacing, divided by [crossAxisCount].
  /// * [childAspectRatio] is the tile's cross-axis extent divided by its
  ///   main-axis extent. It defaults to 1.0 (square tiles) and must be greater
  ///   than zero.
  /// * [mainAxisExtent], when non-null, fixes each tile's main-axis extent in
  ///   logical pixels and overrides [childAspectRatio]. It defaults to null
  ///   and must be greater than zero when given.
  ///
  /// Invalid delegate values fail an assertion in debug builds when the grid
  /// is constructed and throw an [ArgumentError] when the grid is laid out.
  /// Throws an [ArgumentError] if [cacheExtent] is negative, or if [primary] is
  /// `true` while [controller] is non-null.
  ///
  /// [children] and the remaining options are as for [GridView.new].
  GridView.count({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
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

  /// Creates a grid whose tiles are each at most [maxCrossAxisExtent] wide
  /// across the cross axis.
  ///
  /// This is shorthand for [GridView.new] with a
  /// [SliverGridDelegateWithMaxCrossAxisExtent]:
  ///
  /// * [maxCrossAxisExtent] (required) is the largest cross-axis extent, in
  ///   logical pixels, a tile may have, and must be greater than zero. The
  ///   grid uses the smallest number of tiles across (at least one) that keeps
  ///   each tile within this extent, then divides the available cross-axis
  ///   extent, after [padding] and spacing, equally among them. The number of
  ///   tiles across therefore changes as the viewport is resized.
  /// * [mainAxisSpacing] and [crossAxisSpacing] are the gaps, in logical
  ///   pixels, between tiles along each axis. Both default to 0.0 and must be
  ///   non-negative.
  /// * [childAspectRatio] is the tile's cross-axis extent divided by its
  ///   main-axis extent. It defaults to 1.0 (square tiles) and must be greater
  ///   than zero.
  /// * [mainAxisExtent], when non-null, fixes each tile's main-axis extent in
  ///   logical pixels and overrides [childAspectRatio]. It defaults to null
  ///   and must be greater than zero when given.
  ///
  /// Invalid delegate values fail an assertion in debug builds when the grid
  /// is constructed and throw an [ArgumentError] when the grid is laid out.
  /// Throws an [ArgumentError] if [cacheExtent] is negative, or if [primary] is
  /// `true` while [controller] is non-null.
  ///
  /// [children] and the remaining options are as for [GridView.new].
  GridView.extent({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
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

  /// The delegate that computes the size and position of every tile.
  ///
  /// [SliverGridDelegateWithFixedCrossAxisCount] fixes the number of tiles
  /// across; [SliverGridDelegateWithMaxCrossAxisExtent] fixes the largest tile
  /// cross-axis extent. [GridView.count] and [GridView.extent] create these
  /// for you. The delegate's values are validated when the grid is laid out;
  /// an invalid value throws an [ArgumentError].
  final SliverGridDelegate gridDelegate;

  /// The delegate that supplies this grid's children.
  ///
  /// The [GridView.new], [GridView.count] and [GridView.extent] constructors
  /// wrap their `children` in a [SliverChildListDelegate];
  /// [GridView.builder] creates a [SliverChildBuilderDelegate];
  /// [GridView.custom] uses the given delegate.
  final SliverChildDelegate childrenDelegate;

  void _validateGridInputs() {
    validateNativelyPrimary(primary, controller);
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
    return NativelyBoxScrollView(
      view: this,
      childrenDelegate: childrenDelegate,
      strategy: GridViewportStrategy(gridDelegate: gridDelegate),
    );
  }
}
