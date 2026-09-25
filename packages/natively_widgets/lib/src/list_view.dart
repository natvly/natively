// ListView widget implementations for Natively.
//
// ListView keeps Flutter's public type hierarchy where it maps cleanly to
// Natively, while exposing only scrolling options the native-backed lazy
// viewport currently implements.

import 'dart:math';

import 'package:natively_framework/natively_framework.dart';
import 'lazy_viewport.dart';
import 'scroll_view.dart';
import 'scroll_view_internal.dart';
import 'sliver_child_delegate.dart';

/// A scrollable, linear list of widgets that creates its children lazily.
class ListView extends BoxScrollView {
  ListView({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.padding,
    this.itemExtent,
    super.cacheExtent,
    super.keyboardDismissBehavior,
    List<Widget> children = const <Widget>[],
  }) : childrenDelegate = SliverChildListDelegate(children),
       _estimatePatternLength = 1,
       _learnPatternFromLeadingCycle = false {
    _validateListInputs();
  }

  ListView.builder({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.padding,
    this.itemExtent,
    required NullableIndexedWidgetBuilder itemBuilder,
    required int itemCount,
    ChildIndexGetter? findChildIndexCallback,
    super.cacheExtent,
    super.keyboardDismissBehavior,
  }) : childrenDelegate = SliverChildBuilderDelegate(
         itemBuilder,
         childCount: itemCount,
         findChildIndexCallback: findChildIndexCallback,
       ),
       _estimatePatternLength = 1,
       _learnPatternFromLeadingCycle = false {
    if (itemCount < 0) {
      throw ArgumentError.value(itemCount, 'itemCount', 'must be non-negative');
    }
    _validateListInputs();
  }

  ListView.separated({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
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
  }) : itemExtent = null,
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

  ListView.custom({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.padding,
    this.itemExtent,
    required this.childrenDelegate,
    super.cacheExtent,
    super.keyboardDismissBehavior,
  }) : _estimatePatternLength = 1,
       _learnPatternFromLeadingCycle = false {
    if (childrenDelegate.estimatedChildCount == null) {
      throw UnsupportedError(
        'ListView.custom currently requires a delegate with a finite child count.',
      );
    }
    _validateListInputs();
  }

  final double? itemExtent;
  final SliverChildDelegate childrenDelegate;
  final int _estimatePatternLength;
  final bool _learnPatternFromLeadingCycle;

  void _validateListInputs() {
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
        strategy: ListViewportStrategy(
          itemExtent: itemExtent,
          estimatePatternLength: _estimatePatternLength,
          learnPatternFromLeadingCycle: _learnPatternFromLeadingCycle,
        ),
      ),
    );
  }
}
