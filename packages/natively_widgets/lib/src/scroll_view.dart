// Flutter-compatible public scroll-view contracts for Natively.
//
// The public hierarchy mirrors Flutter 3.47.2 while Natively's existing
// native-backed lazy viewport remains the implementation detail used by
// ListView and GridView.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'decoration.dart';
import 'scroll_controller.dart';

/// How a drag gesture determines its initial position.
enum DragStartBehavior { down, start }

/// How a scrollable participates in hit testing.
enum HitTestBehavior { deferToChild, opaque, translucent }

/// How a [ScrollView] dismisses the on-screen keyboard.
enum ScrollViewKeyboardDismissBehavior { manual, onDrag }

/// Paint order for slivers in a viewport.
enum SliverPaintOrder { firstIsTop, lastIsTop }

/// Units used by [ScrollCacheExtent].
enum CacheExtentStyle { pixel, viewport }

/// The amount of content cached before and after a viewport.
sealed class ScrollCacheExtent {
  const ScrollCacheExtent._();

  const factory ScrollCacheExtent.pixels(double pixels) =
      _PixelScrollCacheExtent;
  const factory ScrollCacheExtent.viewport(double value) =
      _ViewportScrollCacheExtent;

  CacheExtentStyle get style;
  double get value;
}

final class _PixelScrollCacheExtent extends ScrollCacheExtent {
  const _PixelScrollCacheExtent(this.value) : super._();

  @override
  final double value;

  @override
  CacheExtentStyle get style => CacheExtentStyle.pixel;

  @override
  bool operator ==(Object other) =>
      other is _PixelScrollCacheExtent && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'ScrollCacheExtent.pixels($value)';
}

final class _ViewportScrollCacheExtent extends ScrollCacheExtent {
  const _ViewportScrollCacheExtent(this.value) : super._();

  @override
  final double value;

  @override
  CacheExtentStyle get style => CacheExtentStyle.viewport;

  @override
  bool operator ==(Object other) =>
      other is _ViewportScrollCacheExtent && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'ScrollCacheExtent.viewport($value)';
}

/// Dimensions supplied to an [ItemExtentBuilder] in Flutter's sliver layout protocol.
class SliverLayoutDimensions {
  const SliverLayoutDimensions({
    required this.scrollOffset,
    required this.precedingScrollExtent,
    required this.viewportMainAxisExtent,
    required this.crossAxisExtent,
  });

  final double scrollOffset;
  final double precedingScrollExtent;
  final double viewportMainAxisExtent;
  final double crossAxisExtent;
}

/// Computes the main-axis extent for a list item.
typedef ItemExtentBuilder =
    double? Function(int index, SliverLayoutDimensions dimensions);

/// Base type for Flutter-compatible scroll-physics configuration.
///
/// Natively exposes the type so Flutter-shaped constructors remain source
/// familiar. Phase 11 does not yet apply custom physics; passing a non-null
/// instance to a Natively scroll view fails explicitly.
class ScrollPhysics {
  const ScrollPhysics({this.parent});

  final ScrollPhysics? parent;

  ScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      ScrollPhysics(parent: parent?.applyTo(ancestor) ?? ancestor);
}

/// Base type for Flutter-compatible scroll-behaviour configuration.
///
/// Custom behaviour is not applied by the Phase 11 native scrolling engine.
class ScrollBehavior {
  const ScrollBehavior();
}

/// A widget that combines scrolling and a viewport.
///
/// This public contract mirrors Flutter 3.47.2. Natively subclasses validate
/// unsupported behavioural options explicitly rather than silently ignoring
/// them.
abstract class ScrollView extends StatelessWidget {
  const ScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.primary,
    this.physics,
    this.scrollBehavior,
    this.shrinkWrap = false,
    this.center,
    this.anchor = 0.0,
    this.cacheExtent,
    this.scrollCacheExtent,
    this.semanticChildCount,
    this.paintOrder = SliverPaintOrder.firstIsTop,
    this.dragStartBehavior = DragStartBehavior.start,
    this.keyboardDismissBehavior,
    this.restorationId,
    this.clipBehavior = Clip.hardEdge,
    this.hitTestBehavior = HitTestBehavior.opaque,
  }) : assert(!(controller != null && (primary ?? false))),
       assert(!shrinkWrap || center == null),
       assert(anchor >= 0.0 && anchor <= 1.0),
       assert(semanticChildCount == null || semanticChildCount >= 0);

  final Axis scrollDirection;
  final bool reverse;
  final ScrollController? controller;
  final bool? primary;
  final ScrollPhysics? physics;
  final ScrollBehavior? scrollBehavior;
  final bool shrinkWrap;
  final Key? center;
  final double anchor;

  final double? cacheExtent;

  final ScrollCacheExtent? scrollCacheExtent;
  final int? semanticChildCount;
  final SliverPaintOrder paintOrder;
  final DragStartBehavior dragStartBehavior;
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;
  final String? restorationId;
  final Clip clipBehavior;
  final HitTestBehavior hitTestBehavior;
}

/// A [ScrollView] using a single box-child layout model.
abstract class BoxScrollView extends ScrollView {
  const BoxScrollView({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.physics,
    super.shrinkWrap,
    this.padding,
    super.cacheExtent,
    super.scrollCacheExtent,
    super.semanticChildCount,
    super.dragStartBehavior,
    super.keyboardDismissBehavior,
    super.restorationId,
    super.clipBehavior,
    super.hitTestBehavior,
  });

  final EdgeInsetsGeometry? padding;
}
