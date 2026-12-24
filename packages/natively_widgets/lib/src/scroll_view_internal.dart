// Internal composition for the supported Natively ScrollView surface.
// Not exported from package:natively_widgets/natively_widgets.dart.
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'lazy_viewport.dart';
import 'media_query.dart';
import 'primary_scroll.dart';
import 'scroll_view.dart';
import 'sliver_child_delegate.dart';

export 'primary_scroll.dart' show validateNativelyPrimary;

double resolveNativelyCacheExtent(ScrollView view) {
  final cacheExtent = view.cacheExtent;
  if (cacheExtent != null && cacheExtent < 0.0) {
    throw ArgumentError.value(
      cacheExtent,
      'cacheExtent',
      'must be non-negative',
    );
  }
  return cacheExtent ?? 250.0;
}

class NativelyBoxScrollView extends StatelessWidget {
  const NativelyBoxScrollView({
    required this.view,
    required this.childrenDelegate,
    required this.strategy,
    this.useUIKitPlainList = false,
  });

  final BoxScrollView view;
  final SliverChildDelegate childrenDelegate;
  final LazyViewportStrategy strategy;
  final bool useUIKitPlainList;

  @override
  Widget build(BuildContext context) {
    validateNativelyPrimary(view.primary, view.controller);

    // The iOS route content path fills the route under native chrome, which
    // contradicts sizing to content. Flutter has no such path; Natively makes
    // shrink-wrapped views ineligible rather than silently ignoring either.
    if (view.shrinkWrap && view.primary == true) {
      throw ArgumentError(
        'primary: true cannot be combined with shrinkWrap: true. A route '
        'content scroll view fills its route.',
      );
    }

    return NativelyPrimaryScroll(
      vertical: view.scrollDirection == Axis.vertical,
      candidate:
          view.primary ??
          (!view.shrinkWrap &&
              view.controller == null &&
              view.scrollDirection == Axis.vertical),
      content: _BoxScrollContents(
        view: view,
        childrenDelegate: childrenDelegate,
        strategy: strategy,
        useUIKitPlainList: useUIKitPlainList,
      ),
    );
  }
}

class _BoxScrollContents extends StatelessWidget {
  const _BoxScrollContents({
    required this.view,
    required this.childrenDelegate,
    required this.strategy,
    required this.useUIKitPlainList,
  });

  final BoxScrollView view;
  final SliverChildDelegate childrenDelegate;
  final LazyViewportStrategy strategy;
  final bool useUIKitPlainList;

  @override
  Widget build(BuildContext context) {
    final scope = NativelyPrimaryScrollScope.of(context);
    final adjustment = effectiveInsetAdjustment(
      context,
      view.contentInsetAdjustmentBehavior,
    );
    final media = MediaQuery.maybeOf(context);
    final vertical = view.scrollDirection == Axis.vertical;
    final managedPadding =
        scope != null && (scope.automatic || scope.ordinarySafeArea != null);
    final automaticPadding = media == null || managedPadding
        ? EdgeInsets.zero
        : vertical
        ? media.padding.copyWith(left: 0, right: 0)
        : media.padding.copyWith(top: 0, bottom: 0);
    final padding = view.padding ?? automaticPadding;
    final additionalPadding = scope?.additionalPadding ?? EdgeInsets.zero;
    final count = childrenDelegate.estimatedChildCount;
    final shared =
        useUIKitPlainList &&
        vertical &&
        !view.reverse &&
        !view.shrinkWrap &&
        !view.keepsEndVisible &&
        (view.cacheExtent == null || view.cacheExtent == 250.0) &&
        scope?.automatic != true &&
        scope?.retainsOrdinaryViewport != true &&
        scope?.materialSheet != true &&
        (scope?.standaloneBottomPadding ?? 0) == 0 &&
        view.primary != true &&
        (view.keyboardDismissBehavior == null ||
            view.keyboardDismissBehavior ==
                ScrollViewKeyboardDismissBehavior.manual) &&
        count != null &&
        count <= 0xffffffff;
    final createViewport = shared
        ? PlainUIKitLazyScrollView.new
        : LazyScrollView.new;
    final viewport = createViewport(
      scrollDirection: view.scrollDirection,
      reverse: view.reverse,
      shrinkWrap: view.shrinkWrap,
      keepsEndVisible: view.keepsEndVisible,
      contentInsetAdjustmentBehavior: adjustment,
      padding: additionalPadding == EdgeInsets.zero
          ? padding
          : padding + additionalPadding,
      controller: view.controller,
      cacheExtent: resolveNativelyCacheExtent(view),
      keyboardDismissBehavior:
          view.keyboardDismissBehavior ??
          ScrollViewKeyboardDismissBehavior.manual,
      childrenDelegate: childrenDelegate,
      strategy: strategy,
    );
    if (media == null) return viewport;

    final remaining = managedPadding
        ? scope.contentMedia(media, adjustment: adjustment)
        : view.padding != null
        ? media
        : media.copyWith(
            padding: vertical
                ? media.padding.copyWith(top: 0, bottom: 0)
                : media.padding.copyWith(left: 0, right: 0),
          );
    return MediaQuery(data: remaining, child: viewport);
  }
}
