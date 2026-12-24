// ListView widget implementations for Natively.
//
// ListView is a BoxScrollView backed by Natively's lazy viewport. It exposes
// only scrolling options the native-backed lazy viewport currently implements
// (ADR-0017, ADR-0018).

import 'dart:math';

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart' show Axis;

import 'grouped_section_list.dart';
import 'lazy_viewport.dart';
import 'list_tile.dart' show ListTileSeparatorScope, groupedSectionRootOf;
import 'scroll_view.dart';
import 'scroll_view_internal.dart';
import 'section.dart';
import 'sliver_child_delegate.dart';

/// UIKit-specific list presentation.
class IOSListViewStyle {
  const IOSListViewStyle({this.showsSeparators = true});

  /// Whether UIKit may use the native separator policy for ListTile rows.
  final bool showsSeparators;
}

/// A scrollable, linear list of widgets that creates its children lazily.
///
/// Only the children inside the visible viewport plus [cacheExtent] on each
/// side are built, laid out and given native views. Children that scroll out
/// of that range are unmounted and their [State] is disposed; a child that
/// scrolls back in is built afresh. Memory therefore stays proportional to
/// the viewport rather than to the number of items.
///
/// Physical scrolling is native: `UIScrollView` on iOS and
/// `NativelyScrollView` on Android. See [ScrollView] for the platform
/// differences and the controller contract.
///
/// ## Child layout
///
/// Each child is laid out with a tight cross-axis constraint equal to the
/// viewport's cross-axis extent minus [padding]. Along the main axis a child
/// is unconstrained and sizes itself, unless [itemExtent] is set, in which
/// case every child is forced to exactly that extent.
///
/// Without [itemExtent], children not yet built are given an estimated extent:
/// the measured extent of the first child when the list starts at its first
/// child, otherwise a fixed default. The estimate does not change once any
/// later child is measured. The scroll range is refined as children are
/// measured, so [ScrollController.position]'s `maxScrollExtent` can change
/// while the user scrolls through items for the first time. Setting
/// [itemExtent] makes the scroll range exact and lets large jumps compute the
/// destination range directly, without building intermediate items.
///
/// ## Viewport size
///
/// By default the list fills the maximum of its incoming constraints on each
/// axis, so give it bounded constraints on both axes. On an axis whose
/// maximum is unbounded it takes the minimum constraint instead, which is
/// usually zero. With [shrinkWrap]
/// the main-axis extent follows the content instead.
///
/// ## Child count
///
/// Every constructor requires a finite number of children. Builders and
/// delegates without a known child count are not supported.
///
/// ## Keys
///
/// Keys among the built children must be unique; duplicate keys throw a
/// `FrameworkError`. When the list rebuilds, each built child is matched to an
/// existing child first by the index reported for its key (the `children`
/// list is searched automatically; builder constructors use
/// `findChildIndexCallback` or `findItemIndexCallback`), then by index, then
/// by key. A matched child keeps its [State] and native view.
class ListView extends BoxScrollView {
  /// Creates a list from an explicit [children] list.
  ///
  /// The widget objects in [children] already exist, but their elements and
  /// native views are still created lazily as they enter the cached range.
  /// [children] defaults to an empty list. Prefer [ListView.builder] for long
  /// lists so that widgets are also created on demand.
  ///
  /// A direct Section with ListTile rows requests native grouped
  /// presentation. Grouped lists accept direct Sections of ListTiles and
  /// plain Text labels. The iOS table requires the default viewport layout.
  ///
  /// [scrollDirection], [reverse], [controller], [primary], [shrinkWrap],
  /// [keepsEndVisible], [cacheExtent] and
  /// [keyboardDismissBehavior] are described on [ScrollView]; [padding] on
  /// [BoxScrollView]; [itemExtent] on the field.
  ///
  /// Throws an [ArgumentError] if [cacheExtent] is negative, if [primary] is
  /// `true` while [controller] is non-null, or if [itemExtent] is zero or
  /// negative.
  ListView({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
    super.padding,
    this.itemExtent,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    this.ios,
    List<Widget> children = const <Widget>[],
  }) : _directChildren = children,
       childrenDelegate = sectionAwareListDelegate(children),
       _estimatePatternLength = 1,
       _learnPatternFromLeadingCycle = true {
    _validateListInputs();
  }

  /// Creates a list whose children are built on demand by [itemBuilder].
  ///
  /// [itemBuilder] is called with an index from 0 to `itemCount - 1` only
  /// when that index enters the cached range, and may be called again for
  /// the same index after it has left and re-entered the range. Returning
  /// null leaves that index without a child.
  ///
  /// [itemCount] is required and must be non-negative and finite; a negative
  /// value throws an [ArgumentError].
  ///
  /// [findChildIndexCallback] maps a child's [Key] to its current index. It
  /// lets a keyed child keep its [State] and native view when items are
  /// inserted, removed or reordered within the built range. Return null for a
  /// key that no longer exists. It defaults to null, in which case built
  /// children are matched by index first and then by key. Two keys mapped to
  /// the same index throw a `FrameworkError`.
  ///
  /// The remaining options are described on [ScrollView], [BoxScrollView] and
  /// [itemExtent].
  ///
  /// Throws an [ArgumentError] if [cacheExtent] is negative, if [primary] is
  /// `true` while [controller] is non-null, or if [itemExtent] is zero or
  /// negative.
  ListView.builder({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
    super.padding,
    this.itemExtent,
    required NullableIndexedWidgetBuilder itemBuilder,
    required int itemCount,
    ChildIndexGetter? findChildIndexCallback,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    this.ios,
  }) : _directChildren = null,
       childrenDelegate = SliverChildBuilderDelegate(
         itemBuilder,
         childCount: itemCount,
         findChildIndexCallback: findChildIndexCallback,
       ),
       _estimatePatternLength = 1,
       _learnPatternFromLeadingCycle = true {
    if (itemCount < 0) {
      throw ArgumentError.value(itemCount, 'itemCount', 'must be non-negative');
    }
    _validateListInputs();
  }

  /// Creates a list of items with a separator between each adjacent pair.
  ///
  /// [itemBuilder] builds the item at each index from 0 to `itemCount - 1`.
  /// [separatorBuilder] builds the separator that follows the item at the
  /// same index, for indices 0 to `itemCount - 2`; no separator is built
  /// before the first item or after the last. Both are called lazily, as for
  /// [ListView.builder].
  ///
  /// [itemCount] is required and must be non-negative; a negative value
  /// throws an [ArgumentError]. A count of zero produces an empty list.
  ///
  /// [findItemIndexCallback] maps a [Key] to an item index (not counting
  /// separators), so that keyed items keep their [State] and native view
  /// across inserts, removals and reorders. [findChildIndexCallback] is the
  /// deprecated form, which must return a child index that counts separators
  /// (item `i` is child `2 * i`). Passing both throws an [ArgumentError].
  ///
  /// This constructor has no `itemExtent`, because items and separators
  /// usually differ in size. Unmeasured items and separators are estimated
  /// separately: the measured extents of the first item and the first
  /// separator become the estimates for the rest.
  ///
  /// The remaining options are described on [ScrollView] and
  /// [BoxScrollView].
  ///
  /// Throws an [ArgumentError] if [cacheExtent] is negative, or if [primary] is
  /// `true` while [controller] is non-null.
  ListView.separated({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
    super.padding,
    required NullableIndexedWidgetBuilder itemBuilder,
    @Deprecated(
      'Use findItemIndexCallback instead. findChildIndexCallback returns child '
      'indices including separators.',
    )
    ChildIndexGetter? findChildIndexCallback,
    ChildIndexGetter? findItemIndexCallback,
    required IndexedWidgetBuilder separatorBuilder,
    required int itemCount,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    this.ios,
  }) : _directChildren = null,
       itemExtent = null,
       _estimatePatternLength = 2,
       _learnPatternFromLeadingCycle = true,
       childrenDelegate = SliverChildBuilderDelegate(
         (BuildContext context, int index) {
           final itemIndex = index ~/ 2;
           return index.isEven
               ? itemBuilder(context, itemIndex)
               : separatorBuilder(context, itemIndex);
         },
         childCount: max(0, itemCount * 2 - 1),
         findChildIndexCallback: findItemIndexCallback != null
             ? (Key key) {
                 final itemIndex = findItemIndexCallback(key);
                 return itemIndex == null ? null : itemIndex * 2;
               }
             : findChildIndexCallback,
       ) {
    if (itemCount < 0) {
      throw ArgumentError.value(itemCount, 'itemCount', 'must be non-negative');
    }
    if (findChildIndexCallback != null && findItemIndexCallback != null) {
      throw ArgumentError(
        'Cannot provide both findChildIndexCallback and findItemIndexCallback.',
      );
    }
    _validateListInputs();
  }

  /// Creates a list whose children come from a custom [childrenDelegate].
  ///
  /// The delegate must report a finite
  /// [SliverChildDelegate.estimatedChildCount]; a delegate that returns null
  /// throws an [UnsupportedError]. For example, a
  /// [SliverChildBuilderDelegate] must be given a `childCount`.
  ///
  /// The remaining options are described on [ScrollView], [BoxScrollView] and
  /// [itemExtent].
  ///
  /// Throws an [ArgumentError] if [cacheExtent] is negative, if [primary] is
  /// `true` while [controller] is non-null, or if [itemExtent] is zero or
  /// negative.
  ListView.custom({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
    super.padding,
    this.itemExtent,
    required this.childrenDelegate,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    this.ios,
  }) : _directChildren = null,
       _estimatePatternLength = 1,
       _learnPatternFromLeadingCycle = true {
    if (childrenDelegate.estimatedChildCount == null) {
      throw UnsupportedError(
        'ListView.custom currently requires a delegate with a finite child count.',
      );
    }
    _validateListInputs();
  }

  /// The fixed main-axis extent, in logical pixels, of every child.
  ///
  /// Defaults to null, in which case each child sizes itself along the main
  /// axis. When non-null, every child is laid out with a tight constraint of
  /// exactly this extent on the main axis, whatever size it would otherwise
  /// choose. Must be greater than zero; zero or a negative value throws an
  /// [ArgumentError] when the list is constructed.
  ///
  /// A fixed extent makes the scroll range exact from the start and lets
  /// [ScrollController.jumpTo] compute the destination range directly, so a
  /// jump of any distance builds only the children at the destination.
  ///
  /// Always null for [ListView.separated].
  final double? itemExtent;

  /// Optional UIKit presentation. Other platforms use their own list style.
  final IOSListViewStyle? ios;

  /// The delegate that supplies this list's children.
  ///
  /// [ListView.new] uses a [SliverChildListDelegate] for ordinary children.
  /// Top-level [Section] entries are indexed into the same viewport's slots.
  /// [ListView.builder] and [ListView.separated] create a
  /// [SliverChildBuilderDelegate]. [ListView.custom] uses the given delegate.
  final SliverChildDelegate childrenDelegate;

  final List<Widget>? _directChildren;
  final int _estimatePatternLength;
  final bool _learnPatternFromLeadingCycle;

  void _validateListInputs() {
    validateNativelyPrimary(primary, controller);
    if (cacheExtent != null && cacheExtent! < 0.0) {
      throw ArgumentError.value(
        cacheExtent,
        'cacheExtent',
        'must be non-negative',
      );
    }
    if (itemExtent != null && itemExtent! <= 0.0) {
      throw ArgumentError.value(
        itemExtent,
        'itemExtent',
        'must be greater than zero',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final root = groupedSectionRootOf(context);
    final host = root?.measurementContext;
    final hideSeparators = host?.platform == 1 && ios?.showsSeparators == false;
    if (hideSeparators && root?.supportsListTileStyles != true) {
      throw UnsupportedError(
        'UIKit separator control requires a style-capable host.',
      );
    }
    var delegate = childrenDelegate;
    if (_directChildren case final children?) {
      final bands = root?.supportsUIKitGroupedContent == true
          ? groupedListBands(children)
          : null;
      final requestsGrouping = requestsGroupedSections(children);
      final retainsTable =
          context is StatelessElement &&
          context.child?.widget is UIKitGroupedSectionList &&
          canRetainEmptyGroupedSections(bands?.sections ?? children);
      if (requestsGrouping || retainsTable) {
        if (root == null ||
            host == null ||
            !(root.supportsUIKitGroupedList ||
                root.supportsMaterialGroupedList)) {
          throw UnsupportedError(
            'Native grouped rows require a compatible host. '
            'Check ListTile.isSupported(context) before declaring them.',
          );
        }
        if (root.supportsMaterialGroupedList) {
          delegate = sectionAwareListDelegate(children, materialGrouping: true);
        } else if (root.supportsUIKitGroupedContent) {
          if (bands != null && _allowsUIKitGrouping(allowPadding: true)) {
            return UIKitGroupedSectionList(
              adjustment: root.supportsIOSContentInsetAdjustmentBehavior
                  ? contentInsetAdjustmentBehavior?.index
                  : null,
              sections: readGroupedSections(bands.sections, context, host),
              controller: controller,
              padding: padding,
              bands: bands,
              hideSeparators: hideSeparators,
              supportsAutomaticInsets: root.supportsUIKitGroupedAutomaticInsets,
              bodyScrollCandidate: primary ?? controller == null,
              supportsManagedAppBar: root.supportsGroupedListAppBar,
              supportsIndicatorInset: root.supportsGroupedListScrollIndicator,
            );
          }
        } else {
          if (!_allowsUIKitGrouping(allowPadding: false)) {
            throw UnsupportedError(
              'The iOS grouped ListView requires the default viewport layout.',
            );
          }
          return UIKitGroupedSectionList(
            adjustment: root.supportsIOSContentInsetAdjustmentBehavior
                ? contentInsetAdjustmentBehavior?.index
                : null,
            sections: readGroupedSections(children, context, host),
            controller: controller,
          );
        }
      }
    }

    return ListTileSeparatorScope(
      hidden: hideSeparators,

      child: NativelyBoxScrollView(
        view: this,
        childrenDelegate: delegate,
        useUIKitPlainList:
            itemExtent == null && root?.supportsUIKitPlainList == true,
        strategy: ListViewportStrategy(
          itemExtent: itemExtent,
          estimatePatternLength: _estimatePatternLength,
          learnPatternFromLeadingCycle: _learnPatternFromLeadingCycle,
        ),
      ),
    );
  }

  bool _allowsUIKitGrouping({required bool allowPadding}) =>
      scrollDirection == Axis.vertical &&
      !reverse &&
      primary != true &&
      !shrinkWrap &&
      !keepsEndVisible &&
      (allowPadding || padding == null) &&
      itemExtent == null &&
      cacheExtent == null &&
      (keyboardDismissBehavior == null ||
          keyboardDismissBehavior == ScrollViewKeyboardDismissBehavior.manual);
}
