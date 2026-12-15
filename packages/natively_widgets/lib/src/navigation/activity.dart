import 'package:natively_framework/natively_framework.dart';

/// Initial route signals for the direct Navigator of one measured tab pane.
class NavigationBranchActivity extends InheritedWidget {
  const NavigationBranchActivity({
    required this.navigatorKey,
    required this.onReady,
    required this.onFailure,
    this.onPageCommitted,
    this.legacyAccessoryClearance,
    required super.child,
  });

  final Key navigatorKey;
  final void Function() onReady;
  final bool Function() onFailure;
  final void Function(Future<void> Function(String) goPath, Uri? location)?
  onPageCommitted;
  final double? legacyAccessoryClearance;

  @override
  bool updateShouldNotify(NavigationBranchActivity oldWidget) =>
      oldWidget.navigatorKey != navigatorKey ||
      oldWidget.legacyAccessoryClearance != legacyAccessoryClearance;
}

void associateNavigationContentFailure(
  Iterable<Widget> ancestry,
  Object exception,
  StackTrace stack,
) => ancestry
    .whereType<NavigationActivity>()
    .firstOrNull
    ?.onContentFailure
    ?.call(exception, stack);

String? describeNavigationContentFailure(Iterable<Widget> ancestry) => ancestry
    .whereType<NavigationActivity>()
    .firstOrNull
    ?.describeContentFailure
    ?.call();

/// Internal route eligibility: the committed top route accepts actions. While
/// the platform runs its own transition, the page it reveals accepts them too,
/// because the platform already routes input to it.
/// Outside a Navigator, controls retain their ordinary application eligibility.
class NavigationActivity extends InheritedWidget {
  const NavigationActivity({
    required this.active,
    this.nativeActionEligible,
    this.canRequestDetachedOrdinaryRemoval,
    this.pageCanPop = false,
    this.isSheet = false,
    this.fitsScaffoldContent = false,
    this.isTabPage = false,
    this.belowBarPrimaryScroll = false,
    this.preparesInitialTabForAppearance = false,
    this.hasMeasuredViewport = true,
    this.onContentFailure,
    this.blocksFailedLayoutRetry,
    this.describeContentFailure,
    required super.child,
  });
  final bool active;
  final bool hasMeasuredViewport;

  /// Page-stack position only; a presented sheet is not an implied up target.
  final bool pageCanPop;

  /// Whether this route is presented as a sheet. Internal: Scaffold uses it to
  /// reject compositions not admitted inside sheets (ADR-0042 stage 2).
  final bool isSheet;

  /// Lets the outer Scaffold use the Android content-only sheet offer.
  final bool fitsScaffoldContent;

  /// A page of the direct Navigator attached to a paired tab pane.
  final bool isTabPage;

  /// Whether the native route recommends allocating its primary body below
  /// the managed AppBar for the current metrics generation.
  final bool belowBarPrimaryScroll;

  /// Allows an already-resolved initial tab request to join the enclosing
  /// UIKit page's first appearance after its pane has committed.
  final bool preparesInitialTabForAppearance;

  /// Associates a failed projection with the route's active preparation.
  final void Function(Object exception, StackTrace stack)? onContentFailure;

  final bool Function()? blocksFailedLayoutRetry;

  /// Describes this route for diagnostics.
  final String Function()? describeContentFailure;

  static bool isSheetOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NavigationActivity>()
          ?.isSheet ??
      false;

  static bool canImplyPageBack(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<NavigationActivity>()
          ?.pageCanPop ??
      false;

  /// Reads current route ownership at event delivery, including the interval
  /// before a committed transition has rebuilt the mounted widget tree.
  final bool Function()? nativeActionEligible;

  /// Whether this retained page may ask the native owner for commit-time proof.
  final bool Function()? canRequestDetachedOrdinaryRemoval;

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
      active != oldWidget.active ||
      hasMeasuredViewport != oldWidget.hasMeasuredViewport ||
      pageCanPop != oldWidget.pageCanPop ||
      isSheet != oldWidget.isSheet ||
      fitsScaffoldContent != oldWidget.fitsScaffoldContent ||
      isTabPage != oldWidget.isTabPage ||
      belowBarPrimaryScroll != oldWidget.belowBarPrimaryScroll;
}
