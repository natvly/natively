// Internal inherited scope used to connect public Scrollbar configuration to
// Natively's native-backed scroll views. This file is intentionally not
// exported from the package barrel.

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart' show Radius;

import 'scroll_controller.dart';
import 'scrollbar_types.dart';

class NativelyScrollbarScope extends InheritedWidget {
  const NativelyScrollbarScope({
    required this.controller,
    required this.thumbVisibility,
    required this.trackVisibility,
    required this.thickness,
    required this.radius,
    required this.notificationPredicate,
    required this.interactive,
    required this.scrollbarOrientation,
    required super.child,
  });

  final ScrollController? controller;
  final bool? thumbVisibility;
  final bool? trackVisibility;
  final double? thickness;
  final Radius? radius;
  final ScrollNotificationPredicate? notificationPredicate;
  final bool? interactive;
  final ScrollbarOrientation? scrollbarOrientation;

  static NativelyScrollbarScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<NativelyScrollbarScope>();
  }

  void validateForController(ScrollController? descendantController) {
    if (controller != null && descendantController == null) {
      throw StateError(
        'Scrollbar.controller was provided, but the descendant Natively '
        'scrollable has no controller. Pass the same ScrollController to both.',
      );
    }
    if (controller != null && !identical(controller, descendantController)) {
      throw StateError(
        'Scrollbar.controller must be the same ScrollController used by its '
        'descendant Natively scrollable.',
      );
    }
  }

  @override
  bool updateShouldNotify(NativelyScrollbarScope oldWidget) {
    return !identical(oldWidget.controller, controller) ||
        oldWidget.thumbVisibility != thumbVisibility ||
        oldWidget.trackVisibility != trackVisibility ||
        oldWidget.thickness != thickness ||
        oldWidget.radius != radius ||
        !identical(oldWidget.notificationPredicate, notificationPredicate) ||
        oldWidget.interactive != interactive ||
        oldWidget.scrollbarOrientation != scrollbarOrientation;
  }
}
