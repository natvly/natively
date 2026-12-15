// SafeArea widget implementation for Natively.
//
// Conforms to the pinned Flutter 3.47.2 / Dart 3.13.2 compatibility baseline.

import 'dart:math' as math;

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart';

import 'media_query.dart';
import 'padding.dart';

/// A widget that insets its child by sufficient padding to avoid intrusions by the
/// operating system.
///
/// For example, this will indent the child by enough to avoid the status bar at
/// the top of the screen, or the notch, or home indicator.
class SafeArea extends StatelessWidget {
  /// Creates a widget that avoids operating system intrusions.
  const SafeArea({
    super.key,
    this.left = true,
    this.top = true,
    this.right = true,
    this.bottom = true,
    this.minimum = EdgeInsets.zero,
    this.maintainBottomViewPadding = false,
    required this.child,
  });

  /// Whether to avoid system intrusions on the left.
  final bool left;

  /// Whether to avoid system intrusions on the top.
  final bool top;

  /// Whether to avoid system intrusions on the right.
  final bool right;

  /// Whether to avoid system intrusions on the bottom.
  final bool bottom;

  /// This minimum padding to apply.
  final EdgeInsets minimum;

  /// Uses [MediaQueryData.viewPadding] for the bottom edge so its safe-area gap
  /// stays stable when the on-screen keyboard opens or closes.
  ///
  /// This controls the safe-area gap. The surrounding layout handles keyboard
  /// avoidance separately.
  final bool maintainBottomViewPadding;

  /// The widget below this widget in the tree.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    EdgeInsets padding = MediaQuery.paddingOf(context);
    if (maintainBottomViewPadding) {
      padding = padding.copyWith(
        bottom: MediaQuery.viewPaddingOf(context).bottom,
      );
    }

    return Padding(
      padding: EdgeInsets.only(
        left: math.max(left ? padding.left : 0.0, minimum.left),
        top: math.max(top ? padding.top : 0.0, minimum.top),
        right: math.max(right ? padding.right : 0.0, minimum.right),
        bottom: math.max(bottom ? padding.bottom : 0.0, minimum.bottom),
      ),
      // Use the canonical MediaQuery transformation instead of taking a
      // non-subscribing snapshot. SafeArea creates a descendant MediaQuery, so
      // it must stay current for *all* ambient media fields (size, DPR,
      // viewInsets, etc.), not only the fields used to compute this Padding.
      child: MediaQuery.removePadding(
        context: context,
        removeLeft: left,
        removeTop: top,
        removeRight: right,
        removeBottom: bottom,
        child: child,
      ),
    );
  }
}
