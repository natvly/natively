// Internal validation/translation helpers for Flutter-compatible ScrollView API.
// Not exported from package:natively_widgets/natively_widgets.dart.

import 'decoration.dart';
import 'scroll_view.dart';

/// Resolves the Phase 11 cache extent in pixels.
double resolveNativelyCacheExtent(ScrollView view) {
  final modern = view.scrollCacheExtent;
  if (modern != null) {
    if (view.cacheExtent != null) {
      throw ArgumentError(
        'cacheExtent and scrollCacheExtent cannot both be provided.',
      );
    }
    if (modern.value < 0.0) {
      throw ArgumentError.value(
        modern.value,
        'scrollCacheExtent',
        'must be non-negative',
      );
    }
    if (modern.style != CacheExtentStyle.pixel) {
      throw UnsupportedError(
        'ScrollCacheExtent.viewport is not yet supported by Natively. '
        'Use ScrollCacheExtent.pixels until viewport-relative cache sizing is implemented.',
      );
    }
    return modern.value;
  }
  final legacy = view.cacheExtent;
  if (legacy != null && legacy < 0.0) {
    throw ArgumentError.value(legacy, 'cacheExtent', 'must be non-negative');
  }
  return legacy ?? 250.0;
}

/// Fails loudly for Flutter public options that Phase 11 cannot honour yet.
void validateNativelyBoxScrollView(BoxScrollView view) {
  if (view.primary == true) {
    throw UnsupportedError(
      'primary: true requires PrimaryScrollController support, which is not yet implemented.',
    );
  }
  if (view.physics != null) {
    throw UnsupportedError(
      'Custom ScrollPhysics are not yet supported by Natively native scrolling.',
    );
  }
  if (view.shrinkWrap) {
    throw UnsupportedError(
      'shrinkWrap is not yet supported by Natively ScrollView.',
    );
  }
  if (view.dragStartBehavior != DragStartBehavior.start) {
    throw UnsupportedError('DragStartBehavior.down is not yet supported.');
  }
  if (view.keyboardDismissBehavior != null) {
    throw UnsupportedError(
      'ScrollViewKeyboardDismissBehavior is not yet supported.',
    );
  }
  if (view.restorationId != null) {
    throw UnsupportedError('Scroll restoration is not yet supported.');
  }
  if (view.clipBehavior != Clip.hardEdge) {
    throw UnsupportedError(
      'Scrollable clipBehavior currently supports only Clip.hardEdge.',
    );
  }
  if (view.hitTestBehavior != HitTestBehavior.opaque) {
    throw UnsupportedError(
      'Custom scroll hitTestBehavior is not yet supported.',
    );
  }
  resolveNativelyCacheExtent(view);
}
