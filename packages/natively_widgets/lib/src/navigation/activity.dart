import 'package:natively_framework/natively_framework.dart';

/// Internal committed-route eligibility; never follows native gesture progress.
/// Outside a Navigator, controls retain their ordinary application eligibility.
class NavigationActivity extends InheritedWidget {
  const NavigationActivity({
    required this.active,
    this.nativeActionEligible,
    this.pageCanPop = false,
    required super.child,
  });
  final bool active;

  /// Page-stack position only; a presented sheet is not an implied up target.
  final bool pageCanPop;

  static bool canImplyPageBack(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NavigationActivity>()
          ?.pageCanPop ??
      false;

  /// Reads current route ownership at event delivery, including the interval
  /// before a committed transition has rebuilt the mounted widget tree.
  final bool Function()? nativeActionEligible;

  static bool acceptsNativeAction(BuildContext context) {
    final activity = context
        .getInheritedWidgetOfExactType<NavigationActivity>();
    if (activity == null) return true;
    return activity.nativeActionEligible?.call() ?? activity.active;
  }

  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NavigationActivity>()
          ?.active ??
      true;

  @override
  bool updateShouldNotify(NavigationActivity oldWidget) =>
      active != oldWidget.active || pageCanPop != oldWidget.pageCanPop;
}
