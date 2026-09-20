// Internal inherited scope used to connect the public Scrollbar to Natively's
// native-backed scroll views. This file is intentionally not exported from the
// package barrel.

import 'package:natively_framework/natively_framework.dart';

import 'scroll_controller.dart';

class NativelyScrollbarScope extends InheritedWidget {
  const NativelyScrollbarScope({
    required this.controller,
    required super.child,
  });

  final ScrollController? controller;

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
  bool updateShouldNotify(NativelyScrollbarScope oldWidget) =>
      !identical(oldWidget.controller, controller);
}
