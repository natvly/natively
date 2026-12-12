import 'dart:math' as math;

import 'package:natively_foundation/natively_foundation.dart' show ValueChanged;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'lazy_viewport.dart';
import 'primary_scroll.dart';
import 'scroll_controller.dart';
import 'sliver_child_delegate.dart';

/// A native scroll viewport whose children each fill one page.
class PageView extends StatefulWidget {
  PageView({
    super.key,
    this.scrollDirection = Axis.horizontal,
    this.reverse = false,
    this.controller,
    this.pageSnapping = true,
    this.onPageChanged,
    List<Widget> children = const [],
  }) : childrenDelegate = SliverChildListDelegate(children);

  /// Builds pages on demand within a finite range.
  PageView.builder({
    super.key,
    this.scrollDirection = Axis.horizontal,
    this.reverse = false,
    this.controller,
    this.pageSnapping = true,
    this.onPageChanged,
    required IndexedWidgetBuilder itemBuilder,
    ChildIndexGetter? findChildIndexCallback,
    required int itemCount,
  }) : childrenDelegate = SliverChildBuilderDelegate(
         itemBuilder,
         childCount: itemCount,
         findChildIndexCallback: findChildIndexCallback,
       ) {
    if (itemCount < 0) throw ArgumentError.value(itemCount, 'itemCount');
  }

  final Axis scrollDirection;
  final bool reverse;
  final PageController? controller;

  /// Whether user scrolling settles at page boundaries.
  final bool pageSnapping;

  /// Called when the page nearest the viewport center changes.
  final ValueChanged<int>? onPageChanged;

  final SliverChildDelegate childrenDelegate;

  @override
  State<PageView> createState() => _PageViewState();
}

class _PageViewState extends State<PageView> {
  late PageController _controller;
  late int _lastPage;

  @override
  void initState() {
    super.initState();
    _attachListener();
  }

  void _attachListener() {
    _controller = widget.controller ?? PageController();
    final lastIndex = math.max(
      0,
      widget.childrenDelegate.estimatedChildCount! - 1,
    );
    _lastPage = _controller.initialPage.clamp(0, lastIndex);
    _controller.addListener(_reportCenteredPage);
  }

  void _reportCenteredPage() {
    if (!_controller.hasClients) return;
    final page = _controller.page?.round();
    if (page == null || page == _lastPage) return;

    _lastPage = page;
    widget.onPageChanged?.call(page);
  }

  @override
  void didUpdateWidget(covariant PageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      _controller.removeListener(_reportCenteredPage);
      if (oldWidget.controller == null) _controller.dispose();
      _attachListener();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_reportCenteredPage);
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NativelyPrimaryScroll(
      vertical: widget.scrollDirection == Axis.vertical,
      candidate: false,

      content: LazyScrollView(
        scrollDirection: widget.scrollDirection,
        reverse: widget.reverse,
        controller: _controller,
        pageSnapping: widget.pageSnapping,
        childrenDelegate: widget.childrenDelegate,
        strategy: ListViewportStrategy(fillsViewport: true),
      ),
    );
  }
}
