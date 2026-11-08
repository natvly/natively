// Public scroll-view contracts for Natively.
//
// The type hierarchy follows Flutter where it maps cleanly to Natively's
// native-backed scrolling model. Only options Natively currently implements
// are exposed on the public API.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'scroll_controller.dart';

/// How a scroll view dismisses the on-screen keyboard.
enum ScrollViewKeyboardDismissBehavior {
  /// Scrolling does not automatically dismiss the keyboard.
  manual,

  /// The native host dismisses the keyboard once a real drag begins.
  onDrag,

  /// UIKit couples dismissal to the drag and permits reversal. Android uses
  /// immediate dismissal on drag; it does not provide reversible interaction.
  /// Requires host scrollKeyboardDismissal capability 1.
  interactive,
}

/// Base class for Natively scroll views that combine scrolling and a viewport.
abstract class ScrollView extends StatelessWidget {
  const ScrollView({
    super.key,
    this.scrollDirection = Axis.vertical,
    this.reverse = false,
    this.controller,
    this.primary,
    this.shrinkWrap = false,
    this.keepsEndVisible = false,
    this.cacheExtent,
    this.keyboardDismissBehavior,
  });

  final Axis scrollDirection;

  /// Whether scroll offset zero is at the trailing edge. Content shorter than
  /// the viewport then sits against that edge (the bottom for a vertical list).
  final bool reverse;

  final ScrollController? controller;

  /// Whether the extent of the scroll view in the scroll direction is
  /// determined by its content, clamped to the incoming constraints, instead
  /// of filling the maximum constraint.
  ///
  /// Pair with an aligning parent to position content shorter than the
  /// available space, for example `Align(alignment: Alignment.topCenter)`
  /// around a reversed list. Longer content fills the maximum and scrolls.
  /// Under an unbounded main axis every row is measured, as in Flutter.
  ///
  /// A shrink-wrapped view is not an automatic iOS route content scroll view:
  /// a null [primary] resolves to false, and `primary: true` is rejected.
  final bool shrinkWrap;

  /// Whether a position at the end of the scroll extent stays at the end when
  /// the viewport or content extent changes, for example when the keyboard
  /// opens or a message is appended to a chat. Natively extension (ADR-0049);
  /// Flutter has no equivalent parameter.
  ///
  /// The native scroll host applies it in the same layout pass as the change.
  /// A position that is not at the end is not moved. While the platform owns
  /// the position (touch, drag, fling, an in-flight animation) the live
  /// position wins, and explicit [ScrollController] commands take precedence.
  ///
  /// When true and the controller's initial scroll offset is zero (or there is
  /// no controller), the view first lays out at its end.
  final bool keepsEndVisible;

  /// Designates a route content scroll view for native navigation chrome.
  /// Null selects a controller-less vertical scroll view. This does not attach
  /// an inherited PrimaryScrollController. Currently effective on iOS only.
  final bool? primary;

  /// The extent of the cache area in logical pixels before and after the
  /// viewport.
  final double? cacheExtent;

  /// The native keyboard dismissal policy. A null value resolves to
  /// [ScrollViewKeyboardDismissBehavior.manual] because Natively does not yet
  /// expose Flutter's inherited ScrollBehavior policy.
  final ScrollViewKeyboardDismissBehavior? keyboardDismissBehavior;
}

/// A [ScrollView] whose children use box layout.
abstract class BoxScrollView extends ScrollView {
  const BoxScrollView({
    super.key,
    super.scrollDirection,
    super.reverse,
    super.controller,
    super.primary,
    super.shrinkWrap,
    super.keepsEndVisible,
    this.padding,
    super.cacheExtent,
    super.keyboardDismissBehavior,
  });

  /// The amount of space by which to inset the children.
  ///
  /// When null, the ambient [MediaQueryData.padding] is consumed on the main
  /// scroll axis. Cross-axis padding remains available to descendants. An
  /// explicit value, including [EdgeInsets.zero], replaces this automatic
  /// obstruction avoidance.
  final EdgeInsetsGeometry? padding;
}
