// Internal helpers for the supported Natively ScrollView surface.
// Not exported from package:natively_widgets/natively_widgets.dart.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'media_query.dart';
import 'scroll_view.dart';

/// Resolves the lazy viewport cache extent in logical pixels.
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

/// Builds the internal viewport for a [BoxScrollView].
///
/// When [BoxScrollView.padding] is null, Flutter consumes the ambient
/// [MediaQueryData.padding] on the scroll view's main axis and leaves the
/// cross-axis padding available to descendants. Natively follows the same
/// contract so system status bars, display cutouts, home indicators, and
/// ancestors that have already consumed those insets compose naturally.
Widget buildNativelyBoxScrollView({
  required BuildContext context,
  required BoxScrollView view,
  required Widget Function(EdgeInsetsGeometry? effectivePadding) buildViewport,
}) {
  final explicitPadding = view.padding;
  if (explicitPadding != null) {
    return buildViewport(explicitPadding);
  }

  final mediaQuery = MediaQuery.maybeOf(context);
  if (mediaQuery == null) {
    return buildViewport(null);
  }

  final horizontalPadding = mediaQuery.padding.copyWith(top: 0.0, bottom: 0.0);
  final verticalPadding = mediaQuery.padding.copyWith(left: 0.0, right: 0.0);

  final isVertical = view.scrollDirection == Axis.vertical;
  final effectivePadding = isVertical ? verticalPadding : horizontalPadding;
  final remainingPadding = isVertical ? horizontalPadding : verticalPadding;

  return MediaQuery(
    data: mediaQuery.copyWith(padding: remainingPadding),
    child: buildViewport(effectivePadding),
  );
}
