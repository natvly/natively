// Flutter-compatible Scrollbar public API backed by native scroll indicators.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart' show Radius;

import 'scroll_controller.dart';
import 'scrollbar_scope.dart';
import 'scrollbar_types.dart';

export 'scrollbar_types.dart';

/// Displays a scrollbar for the closest descendant Natively scrollable.
///
/// The constructor mirrors Flutter 3.47.2 Material [Scrollbar]. Natively's
/// Phase 11 implementation uses the platform-native transient indicator. API
/// options that require custom thumb painting, tracks, or notification routing
/// fail explicitly until their semantics are implemented.
class Scrollbar extends StatelessWidget {
  const Scrollbar({
    super.key,
    required this.child,
    this.controller,
    this.thumbVisibility,
    this.trackVisibility,
    this.thickness,
    this.radius,
    this.notificationPredicate,
    this.interactive,
    this.scrollbarOrientation,
  });

  final Widget child;
  final ScrollController? controller;
  final bool? thumbVisibility;
  final bool? trackVisibility;
  final double? thickness;
  final Radius? radius;
  final ScrollNotificationPredicate? notificationPredicate;
  final bool? interactive;
  final ScrollbarOrientation? scrollbarOrientation;

  void _validateSupportedOptions() {
    if (thumbVisibility == true) {
      throw UnsupportedError(
        'thumbVisibility: true requires a persistently painted thumb. '
        'Natively currently exposes the platform-native transient indicator.',
      );
    }
    if (trackVisibility == true) {
      throw UnsupportedError(
        'trackVisibility: true is not supported by the native indicator backend.',
      );
    }
    if (thickness != null) {
      throw UnsupportedError(
        'Scrollbar.thickness requires custom scrollbar painting and is not yet supported.',
      );
    }
    if (radius != null) {
      throw UnsupportedError(
        'Scrollbar.radius requires custom scrollbar painting and is not yet supported.',
      );
    }
    if (notificationPredicate != null) {
      throw UnsupportedError(
        'Scrollbar.notificationPredicate requires ScrollNotification routing, which is not yet supported.',
      );
    }
    if (interactive != null) {
      throw UnsupportedError(
        'Explicit interactive scrollbar overrides are not yet supported.',
      );
    }
    if (scrollbarOrientation != null) {
      throw UnsupportedError(
        'Explicit Scrollbar.scrollbarOrientation is not yet supported by the native indicator backend.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    _validateSupportedOptions();
    return NativelyScrollbarScope(
      controller: controller,
      thumbVisibility: thumbVisibility,
      trackVisibility: trackVisibility,
      thickness: thickness,
      radius: radius,
      notificationPredicate: notificationPredicate,
      interactive: interactive,
      scrollbarOrientation: scrollbarOrientation,
      child: child,
    );
  }
}
