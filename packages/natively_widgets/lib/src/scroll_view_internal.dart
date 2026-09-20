// Internal helpers for the supported Natively ScrollView surface.
// Not exported from package:natively_widgets/natively_widgets.dart.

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
