// Public scroll-view contracts for Natively.
//
// ScrollView and BoxScrollView are the shared base types of ListView and
// GridView. Only options Natively's native-backed scrolling model currently
// implements are exposed on the public API (ADR-0017, ADR-0018, ADR-0049).

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'scroll_controller.dart';

/// Native UIScrollView safe-area adjustment policy.
enum IOSContentInsetAdjustmentBehavior {
  /// Let UIKit account for the scrollable axes and controller hierarchy.
  automatic,

  /// Adjust only along axes that scroll or always bounce.
  scrollableAxes,

  /// Leave content insets unchanged, including underneath system bars.
  never,

  /// Include safe-area insets on every edge, even for short content.
  always,
}

/// How a scroll view dismisses the on-screen keyboard.
///
/// Used by [ScrollView.keyboardDismissBehavior] and
/// `SingleChildScrollView.keyboardDismissBehavior`.
enum ScrollViewKeyboardDismissBehavior {
  /// Scrolling does not automatically dismiss the keyboard.
  manual,

  /// The native host dismisses the keyboard once a real drag begins.
  ///
  /// On iOS this is UIKit's immediate on-drag dismissal. On Android the host
  /// requests that the IME hide only after the touch has moved past the
  /// platform touch slop and become a drag; a tap does not dismiss the
  /// keyboard.
  onDrag,

  /// The keyboard follows the drag and the dismissal can be reversed.
  ///
  /// On iOS this is UIKit's interactive dismissal: the keyboard tracks the
  /// finger and returns if the drag is reversed. Android has no reversible
  /// interaction and behaves exactly as [onDrag].
  ///
  /// Experimental. The native host must report scroll keyboard-dismissal
  /// capability 1; on an older host, using this value throws an
  /// [UnsupportedError] when the scroll view's native properties are built.
  interactive,
}

/// Base class for Natively scroll views that combine a native scroll host
/// with a lazily built viewport.
///
/// [ListView] and [GridView] are the concrete scroll views. Physical
/// scrolling (touch handling, momentum, deceleration, overscroll and viewport
/// clipping) is owned by the platform scroll host: `UIScrollView` on iOS and
/// Natively's `NativelyScrollView` on Android. Dart owns which children
/// exist, their layout and the content extent. Ordinary user scrolling inside
/// the already-built range causes no Dart rebuild, no layout pass and no
/// native mutation.
///
/// Platform differences in physical scrolling:
///
/// * iOS bounces on the scroll axis, including when the content is shorter
///   than the viewport.
/// * Android uses the platform edge overscroll effect (a stretch on Android
///   12 and later) and starts a drag only after the platform touch slop.
///
/// The platform scroll indicator is hidden unless the scroll view is wrapped
/// in a `Scrollbar`. A focused text field inside the scroll view is scrolled
/// into view above the on-screen keyboard by the native host.
abstract class ScrollView extends StatelessWidget {
  /// Initialises the options shared by every scroll view.
  ///
  /// [scrollDirection] defaults to [Axis.vertical]; [reverse], [shrinkWrap]
  /// and [keepsEndVisible] default to `false`. [controller], [primary],
  /// [cacheExtent] and [keyboardDismissBehavior] are optional; see each field
  /// for the value used when they are null.
  const ScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.primary,
    this.contentInsetAdjustmentBehavior,
    this.shrinkWrap = false,
    this.keepsEndVisible = false,
    this.cacheExtent,
    this.keyboardDismissBehavior,
  });

  /// The axis along which the scroll view scrolls.
  ///
  /// Defaults to [Axis.vertical]. Content is unbounded along this axis and
  /// laid out within the viewport's extent, minus padding, on the other axis.
  final Axis scrollDirection;

  /// Whether scroll offset zero is at the trailing edge.
  ///
  /// Defaults to `false`. When `false`, offset zero is the top edge for a
  /// vertical view and the leading edge for a horizontal view (the left edge
  /// in a left-to-right [Directionality], the right edge in a right-to-left
  /// one). When `true`, that edge is inverted and the first child is placed
  /// at the trailing edge.
  ///
  /// When the main axis is reversed (by [reverse], or by a right-to-left
  /// [Directionality] for a horizontal view), content shorter than the
  /// viewport sits against the trailing edge: the bottom for a vertical view.
  /// With [shrinkWrap], the view is sized to such content instead.
  ///
  /// Changing [reverse] or the ambient [Directionality] preserves the logical
  /// scroll offset and re-applies it to the native scroll host.
  final bool reverse;

  /// An optional controller for reading and changing the scroll offset.
  ///
  /// Defaults to null. Without a controller the native host does not deliver
  /// scroll events to Dart at all. With a controller attached, the host
  /// reports the logical offset, coalesced to at most the display cadence,
  /// and [ScrollController.offset] and its listeners update without
  /// rebuilding the tree.
  ///
  /// A [ScrollController] can be attached to only one scroll view at a time;
  /// attaching it to a second one throws a [StateError]. When the controller
  /// is first attached, its [ScrollController.initialScrollOffset] is applied
  /// to the native scroll host after the first layout, clamped to the scroll
  /// range (see [keepsEndVisible] for the exception). Replacing the
  /// controller with another instance on rebuild detaches the old one
  /// (resolving any in-flight `animateTo` future) and attaches the new one.
  ///
  /// Cannot be combined with `primary: true`; see [primary].
  ///
  /// When the scroll view is inside a `Scrollbar` that names a controller,
  /// this must be that same controller, otherwise a [StateError] is thrown.
  final ScrollController? controller;

  /// Whether the extent of the scroll view in the scroll direction is
  /// determined by its content, clamped to the incoming constraints, instead
  /// of filling the maximum constraint.
  ///
  /// Defaults to `false`. When the content is shorter than the maximum
  /// constraint, the view is only as long as its content and its parent
  /// decides where it is placed. Longer content fills the maximum and
  /// scrolls.
  ///
  /// Shrink-wrapping costs more layout than filling: the view re-runs layout
  /// until its size and its content extent agree. Under an unbounded main
  /// axis every row is built and measured, so the list is no longer lazy. If
  /// child extents do not settle, layout throws a [StateError].
  ///
  /// A shrink-wrapped view is never selected as a route content scroll view:
  /// a null [primary] resolves to `false`, and `primary: true` with
  /// `shrinkWrap: true` throws an [ArgumentError] when the view is built.
  final bool shrinkWrap;

  /// Whether a position at the end of the scroll extent stays at the end when
  /// the viewport or content extent changes.
  ///
  /// Defaults to `false`. "The end" is the maximum scroll offset: the
  /// trailing edge of the scroll axis in the view's own scroll direction.
  ///
  /// * If the position is at the end (within half a physical pixel) just
  ///   before the viewport size or content extent changes, it is at the new
  ///   end just after. The native scroll host applies this in the same layout
  ///   pass as the change, on both iOS and Android, so there is no visible lag
  ///   and Dart issues no scroll command for it.
  /// * A position that is not at the end is not moved.
  /// * While the platform owns the position (touch tracking, drag,
  ///   deceleration, the iOS status-bar scroll-to-top, an in-flight scroll
  ///   animation or interactive keyboard dismissal) the live position wins and
  ///   no end-following is applied.
  /// * An explicit [ScrollController.jumpTo] or [ScrollController.animateTo]
  ///   takes precedence.
  /// * The resulting position is reported through the normal scroll
  ///   observation path, so [ScrollController.offset] follows.
  ///
  /// When `true`, the view opens at its end if it has no controller or the
  /// controller's [ScrollController.initialScrollOffset] is 0.0. A nonzero
  /// initial offset is applied as usual.
  ///
  /// A reversed list already keeps its newest edge at offset zero and does
  /// not need this.
  final bool keepsEndVisible;

  /// Whether this is the route's content scroll view for native navigation
  /// chrome.
  ///
  /// Experimental. When null, the view is a candidate if it has no
  /// [controller], scrolls vertically and does not [shrinkWrap]. `false` opts
  /// out. `true` with a non-null [controller] throws an [ArgumentError] when
  /// the view is constructed.
  ///
  /// In a route with a managed native AppBar, the first candidate in tree
  /// order that is not nested inside another scroll view is selected:
  ///
  /// * On iOS it uses UIKit's automatic content insets and the route's
  ///   content-scroll association, and its viewport fills the route under the
  ///   bar. It then consumes the top and bottom [MediaQuery] padding natively
  ///   instead of in Dart; explicit [BoxScrollView.padding] still applies.
  /// * On Android, inside a Scaffold's medium or large collapsing AppBar, it
  ///   takes part in the native AppBar's nested scrolling and lift-on-scroll.
  ///
  /// On iOS 26 or later, a page in a paired navigation branch without an
  /// AppBar uses the first eligible vertical scroll for UIKit's automatic
  /// insets and scroll edges. Its explicit content padding still applies.
  ///
  /// Medium and large AppBar titles require exactly one vertical candidate in
  /// the route (or a body that does not scroll); nested, horizontal or
  /// competing scroll views throw an [UnsupportedError].
  ///
  /// This does not look up or attach an inherited controller.
  final bool? primary;

  /// How UIKit adjusts content insets for the safe area, independent of [primary].
  ///
  /// Null restores the host policy. Explicit padding still applies. Android
  /// and older hosts without inset adjustment support keep their defaults.
  final IOSContentInsetAdjustmentBehavior? contentInsetAdjustmentBehavior;

  /// The extent, in logical pixels, of the area before and after the visible
  /// viewport in which children are built and kept mounted.
  ///
  /// Defaults to 250 logical pixels when null. Must be non-negative; a
  /// negative value throws an [ArgumentError] when the scroll view is
  /// constructed. A larger value builds more offscreen children, trading
  /// memory for fewer builds while scrolling.
  ///
  /// This is the guaranteed minimum cache in both directions. While the user
  /// scrolls quickly, the viewport may temporarily build further ahead in the
  /// direction of travel, bounded to a small number of viewport extents.
  /// Children that leave the retained range are unmounted and their [State]
  /// is disposed; there is no keep-alive.
  final double? cacheExtent;

  /// How the scroll view dismisses the on-screen keyboard.
  ///
  /// A null value resolves to [ScrollViewKeyboardDismissBehavior.manual];
  /// there is no inherited scroll-behaviour policy that could supply another
  /// default. See [ScrollViewKeyboardDismissBehavior] for the iOS and Android
  /// behaviour of each value.
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;
}

/// A [ScrollView] whose children use box layout.
///
/// [BoxScrollView] adds [padding], including the automatic avoidance of
/// system obstructions such as the status bar, display cutout and home
/// indicator when no explicit padding is given.
abstract class BoxScrollView extends ScrollView {
  /// Initialises the options shared by every box scroll view.
  ///
  /// See [ScrollView.new] for the inherited options and [padding] for the
  /// default inset behaviour.
  const BoxScrollView({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.contentInsetAdjustmentBehavior,
    super.shrinkWrap,
    super.keepsEndVisible,
    this.padding,
    super.cacheExtent,
    super.keyboardDismissBehavior,
  });

  /// The amount of space by which to inset the children.
  ///
  /// When null, the ambient [MediaQueryData.padding] is consumed on the main
  /// scroll axis only: a vertical view insets its content by the top and
  /// bottom padding, a horizontal view by the left and right padding.
  /// Cross-axis padding remains available to descendants through
  /// [MediaQuery]. An ancestor that has already consumed an inset is not
  /// inset again. Without an ambient [MediaQuery], no padding is applied.
  ///
  /// An explicit value, including [EdgeInsets.zero], replaces this automatic
  /// obstruction avoidance, and descendants then see the ambient
  /// [MediaQuery] unchanged. [EdgeInsetsDirectional] values resolve against
  /// the ambient [Directionality].
  ///
  /// When the view is selected as the route content scroll view (see
  /// [primary]), a null padding adds no insets in Dart and descendants see
  /// the top and bottom padding removed; on iOS, UIKit's automatic content
  /// insets keep the content clear of the bars. Otherwise, all insets are
  /// applied in Dart layout.
  final EdgeInsetsGeometry? padding;
}
