// ListView widget implementations for Natively.
//
// Public API hierarchy follows Flutter 3.47.2. The native-backed
// LazyScrollView remains the internal implementation.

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
    super.primary,
    super.physics,
    super.shrinkWrap,
    super.padding,
    this.itemExtent,
    this.itemExtentBuilder,
    this.prototypeItem,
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
  }) : childrenDelegate = SliverChildListDelegate(children),
       _requestedSemanticChildCount = semanticChildCount,
       super(semanticChildCount: semanticChildCount ?? children.length) {
    _validateListInputs();
  }

  ListView.builder({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.physics,
    super.shrinkWrap,
    super.padding,
    this.itemExtent,
    this.itemExtentBuilder,
    this.prototypeItem,
    required NullableIndexedWidgetBuilder itemBuilder,
    int? itemCount,
    ChildIndexGetter? findChildIndexCallback,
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
        'ListView.builder currently requires itemCount for bounded virtualisation.',
      );
    }
    _validateListInputs();
  }

  ListView.separated({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.physics,
    super.shrinkWrap,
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
    this._addAutomaticKeepAlives = true,
    this._addRepaintBoundaries = true,
    this._addSemanticIndexes = true,
    super.cacheExtent,
    super.scrollCacheExtent,
    super.dragStartBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.clipBehavior,
    super.hitTestBehavior,
  }) : itemExtent = null,
       itemExtentBuilder = null,
       prototypeItem = null,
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
       ),
       _requestedSemanticChildCount = null,
       super(semanticChildCount: itemCount) {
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
    super.primary,
    super.physics,
    super.shrinkWrap,
    super.padding,
    this.itemExtent,
    this.prototypeItem,
    this.itemExtentBuilder,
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
        'ListView.custom currently requires a delegate with a finite child count.',
      );
    }
    _validateListInputs();
  }

  final double? itemExtent;
  final ItemExtentBuilder? itemExtentBuilder;
  final Widget? prototypeItem;
  final SliverChildDelegate childrenDelegate;
  final bool _addAutomaticKeepAlives;
  final bool _addRepaintBoundaries;
  final bool _addSemanticIndexes;
  final int? _requestedSemanticChildCount;

  void _validateListInputs() {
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
    if (itemExtent != null && itemExtent! <= 0.0) {
      throw ArgumentError.value(
        itemExtent,
        'itemExtent',
        'must be greater than zero',
      );
    }
    final extentOptions = <Object?>[
      itemExtent,
      itemExtentBuilder,
      prototypeItem,
    ].where((value) => value != null).length;
    if (extentOptions > 1) {
      throw ArgumentError(
        'You can only pass one of itemExtent, prototypeItem and itemExtentBuilder.',
      );
    }
    if (prototypeItem != null) {
      throw UnsupportedError(
        'prototypeItem is deferred until prototype measurement can be implemented truthfully.',
      );
    }
    if (itemExtentBuilder != null) {
      throw UnsupportedError(
        'itemExtentBuilder is not yet supported by Natively.',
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
      strategy: ListViewportStrategy(itemExtent: itemExtent),
    );
  }
}
