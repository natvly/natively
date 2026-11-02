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
    this.cacheExtent,
    this.keyboardDismissBehavior,
  });

  final Axis scrollDirection;
  final bool reverse;
  final ScrollController? controller;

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
