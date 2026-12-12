import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:natively_foundation/natively_foundation.dart'
    show Listenable, TextDirection, VoidCallback, reportFrameworkError;
import 'package:natively_framework/natively_framework.dart';
import 'package:natively_layout/natively_layout.dart'
    show EdgeInsets, EdgeInsetsDirectional;
import 'package:natively_native_model/natively_native_model.dart'
    show
        AndroidSheetOptions,
        IOSSheetDetent,
        IOSSheetOptions,
        NativeDatePickerConfiguration,
        NativeDatePickerRange,
        NativeStockDialog,
        NativeStockDialogAction,
        NativeValue,
        NativeViewType,
        nativeAndroidDatePickerPresentation,
        nativeAndroidFloatingDialogPresentation,
        nativeFirstGregorianDay,
        nativeLastCivilDay,
        nativeStockDialogPresentation,
        nativeAndroidTimePickerPresentation;

import '../center.dart';
import '../default_text_style.dart';
import '../directionality.dart';
import '../flex.dart';
import '../native_control.dart';
import '../native_theme.dart' show Theme, ThemeData, nativeThemeProperties;
import '../padding.dart';
import '../presentation_root.dart'
    show reportStockAlertTheme, reportStockAlertUpdate;
import '../safe_area.dart';
import '../scaffold.dart';
import '../single_child_scroll_view.dart';
import '../sized_box.dart';
import '../text.dart';
import '../text_button.dart';
import '../text_input_configuration.dart';
import '../time_of_day.dart';
import 'activity.dart';
import 'civil_day.dart';
import 'mounted_host.dart';
import 'transaction.dart';

part 'router.dart';
part 'date_picker.dart';
part 'dialog.dart';
part 'dialog_options.dart';
part 'time_picker.dart';

/// Publication owns release of this never-attached staged route.
VoidCallback? abandonFailedStagedNavigator(
  Element candidate, {
  required int navigatorId,
  required int presentationId,
}) {
  if (candidate is! StatefulElement || candidate.state is! NavigatorState) {
    return null;
  }

  final state = candidate.state as NavigatorState;
  final navigation = state._navigation;
  if (state._retirementCompletion != null ||
      state._routes.length != 1 ||
      navigation == null ||
      !navigation.abandonFailedStagedInitialPage(
        navigatorId: navigatorId,
        presentationId: presentationId,
      )) {
    return null;
  }

  final route = state._routes.values.single;
  final release = Completer<bool>();
  state._retirementCompletion = release.future;
  return () {
    state._boundPageResults.remove(route._spec.key);
    state._disposeFailedRoute(route);
    release.complete(true);
  };
}

typedef _RouterRequest = ({
  NavigationTransactions navigation,
  int epoch,
  int revision,
  int? topLifetime,
  int generation,
  RouterIntent intent,
});

/// Caller completion awaiting the admission of its intended routed leaf.
/// No Route or native presentation exists for this request before binding.
final class _RoutedResultRequest<T extends Object?> {
  final Completer<T?> _completion = Completer<T?>();
  bool _terminal = false;

  Type get resultType => T;
  Future<T?> get future => _completion.future;

  void bind(Route<dynamic> route) {
    if (_terminal) return;
    _terminal = true;
    unawaited(
      route.popped.then<void>((value) {
        if (value == null) {
          _completion.complete(null);
        } else if (value is T) {
          _completion.complete(value);
        } else {
          _completion.completeError(
            ArgumentError.value(
              value,
              'result',
              'Does not match the requested route result type $T',
            ),
          );
        }
      }, onError: _completion.completeNavigationError),
    );
  }

  void abandon() {
    if (_terminal) return;
    _terminal = true;
    _completion.complete(null);
  }

  void fail(Object error, StackTrace stack) {
    if (_terminal) return;
    _terminal = true;
    _completion.completeNavigationError(error, stack);
  }
}

typedef _PendingRedirectAdmission = ({
  _RedirectedIntent token,
  Key finalKey,
  bool finalDestination,
});

/// Metadata associated with one logical route lifetime.
class RouteSettings {
  const RouteSettings({this.name, this.arguments});

  /// Optional route metadata name; null does not supply a routed location.
  final String? name;

  /// Application-owned route metadata; no copying or serialization is performed.
  final Object? arguments;
}

/// A native-backed logical route. Only admitted native route kinds can be pushed.
/// Queries describe committed state; [popped] completes on native settlement.
abstract class Route<T> {
  Route({RouteSettings? settings})
    : settings = settings ?? const RouteSettings();

  /// Metadata for this one-use route lifetime; omitted settings become empty RouteSettings.
  final RouteSettings settings;
  NavigatorState? _navigator;

  /// Owning Navigator while associated; null before attachment and after disposal.
  NavigatorState? get navigator => _navigator;
  final _result = Completer<T?>();

  /// Completes with the typed result after removal settles, or errors if insertion fails.
  /// This is a route-result channel, not a signal that initial presentation completed.
  Future<T?> get popped => _result.future;

  void _completeResultError(Object error, StackTrace stack) {
    _result.completeNavigationError(error, stack);
  }

  NavigationPresentation get _presentation => NavigationPresentation.page;

  late final _ownedSpec = NavigationRouteSpec<T>(
    key: ValueKey(this),
    compatibility: runtimeType,
    presentation: _presentation,
  );
  NavigationRouteSpec<T> get _spec => _ownedSpec;
  bool _used = false;
  NavigationEntry? get _entry {
    if (_navigator?._navigation?.isRetiring ?? false) return null;
    for (final entry
        in _navigator?._navigation?.committed ?? const <NavigationEntry>[]) {
      if (entry.spec.key == _spec.key) return entry;
    }
    return null;
  }

  /// Whether this route belongs to the committed stack; retirement is not active membership.
  bool get isActive => _entry != null;

  /// Whether this is the top route of the committed stack.
  bool get isCurrent =>
      isActive && _navigator!._navigation!.committed.last == _entry;

  /// Whether this is the first route of the committed stack.
  bool get isFirst =>
      isActive && _navigator!._navigation!.committed.first == _entry;

  /// Whether committed membership includes another route below this one.
  bool get hasActiveRouteBelow => isActive && !isFirst;

  /// Observes committed coverage or a changed next route, including insertion.
  /// Pop reveal is delivered through [didPopNext] instead.
  void didChangeNext(Route<dynamic>? nextRoute) {}

  /// Observes this route becoming current after the route above commits a pop.
  /// Interactive cancellation does not deliver this hook.
  void didPopNext(Route<dynamic> nextRoute) {}

  /// Releases resources after the native host releases this route.
  ///
  /// Called by the owning Navigator, never to request navigation. Overrides
  /// must call super to clear the navigator association. The route cannot be
  /// pushed again after disposal.
  void dispose() {
    _navigator = null;
  }
}

/// A retained page presented by UIKit/FragmentManager, with native transitions.
/// This does not implement Flutter's Material/Overlay transition contracts.
class NativePageRoute<T extends Object?> extends Route<T> {
  /// Creates a one-use native route whose future completes after settlement.
  ///
  /// [presentation] defaults to a page. Use `const .sheet()` for native sheet
  /// defaults or `.sheet(ios: ..., android: ...)` for initial configuration.
  /// Native user dismissal returns null; `Navigator.pop<T>(value)` returns
  /// that typed value. Invalid topology or failed admission reports an error.
  NativePageRoute({
    required this.builder,
    super.settings,
    this.presentation = NavigationPresentation.page,
  });

  /// Native presentation and initial sheet options for this route lifetime.
  final NavigationPresentation presentation;

  /// Builds this route's content as the Navigator prepares it for presentation.
  final Widget Function(BuildContext context) builder;

  @override
  NavigationPresentation get _presentation => presentation;
}

class _PageRoute<T extends Object?> extends Route<T> {
  _PageRoute(this.page, this.occurrenceKey);

  NavigationPage<T> page;
  final Key occurrenceKey;
  late final NavigationRouteSpec<T> _pageSpec = page._spec(occurrenceKey);

  Widget build(BuildContext context) => page.builder(context);

  @override
  NavigationRouteSpec<T> get _spec => _pageSpec;
}

/// Experimental imperative native navigation. Supply the initial hierarchy
/// explicitly; no implicit path-prefix expansion or route-name matcher runs.
class Navigator extends StatefulWidget {
  const Navigator({
    super.key,
    this.initialRoute,
    required this.onGenerateInitialRoutes,
    this.router,
  });

  /// Fallback initial location spelling, `/`.
  static const String defaultRouteName = '/';

  /// Initial location passed to the initial-route factory; null uses the default route name.
  final String? initialRoute;

  /// Supplies the initial imperative stack when the Navigator attaches.
  /// With a router, an empty list allows resolution of its initial location.
  final List<Route<dynamic>> Function(
    NavigatorState navigator,
    String initialRoute,
  )
  onGenerateInitialRoutes;

  /// Optional location resolver. The Navigator retains ownership of committed route lifetimes.
  final RouterDriver? router;

  /// Finds the nearest Navigator, or the root when rootNavigator is true.
  /// Returns null when absent or retiring; does not subscribe to stack changes.
  static NavigatorState? maybeOf(
    BuildContext context, {
    bool rootNavigator = false,
  }) {
    final scope = context.getInheritedWidgetOfExactType<_NavigatorScope>();
    final own = context is StatefulElement && context.state is NavigatorState
        ? context.state as NavigatorState
        : null;
    final found = rootNavigator
        ? (own?._root ?? scope?.root)
        : (own ?? scope?.state);
    return found?._navigation?.isRetiring == true ? null : found;
  }

  /// Finds the selected Navigator scope; throws StateError when absent.
  /// rootNavigator defaults false and selects the nearest scope.
  static NavigatorState of(
    BuildContext context, {
    bool rootNavigator = false,
  }) =>
      maybeOf(context, rootNavigator: rootNavigator) ??
      (throw StateError(
        'Navigator.of() called with a context that has no Navigator ancestor.',
      ));

  /// Pushes a one-use route on the nearest scope; see NavigatorState.push for result timing.
  static Future<T?> push<T extends Object?>(
    BuildContext context,
    Route<T> route,
  ) => of(context).push(route);

  /// Requests a pop on the nearest scope; see NavigatorState.pop for result validation.
  static void pop<T extends Object?>(BuildContext context, [T? result]) =>
      of(context).pop(result);

  /// Queries the nearest scope; returns false without a Navigator. See NavigatorState.canPop.
  static bool canPop(BuildContext context) =>
      maybeOf(context)?.canPop() ?? false;

  /// Whether the current Android host accepts [AndroidSheetOptions.stops].
  static bool supportsAndroidSheetStopsOf(BuildContext context) {
    return maybeOf(context)?._hasPlatformSheetOptions(2) ?? false;
  }

  /// Whether the current iOS host can fit content with [IOSSheetDetent.content].
  ///
  /// An updated iOS 15 host accepts the detent and opens at native large.
  static bool supportsIOSSheetContentDetentOf(BuildContext context) {
    return maybeOf(context)?._hasPlatformSheetOptions(1, version: 2) ?? false;
  }

  /// Pushes a routed path on the selected scope; see NavigatorState.pushPath.
  /// rootNavigator defaults false.
  static Future<T?> pushPath<T extends Object?>(
    BuildContext context,
    String path, {
    bool rootNavigator = false,
  }) => of(context, rootNavigator: rootNavigator).pushPath<T>(path);

  /// Pushes a named destination on the selected scope; see NavigatorState.pushNamed.
  /// rootNavigator defaults false; parameter maps default empty.
  static Future<T?> pushNamed<T extends Object?>(
    BuildContext context,
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters = const <String, List<String>>{},
    bool rootNavigator = false,
  }) => of(context, rootNavigator: rootNavigator).pushNamed<T>(
    name,
    pathParameters: pathParameters,
    queryParameters: queryParameters,
  );

  /// Reconciles the selected scope to a routed path; see NavigatorState.goPath.
  static Future<void> goPath(
    BuildContext context,
    String path, {
    bool rootNavigator = false,
  }) => of(context, rootNavigator: rootNavigator).goPath(path);

  /// Reconciles the selected scope to a named location; see NavigatorState.goNamed.
  static Future<void> goNamed(
    BuildContext context,
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters = const <String, List<String>>{},
    bool rootNavigator = false,
  }) => of(context, rootNavigator: rootNavigator).goNamed(
    name,
    pathParameters: pathParameters,
    queryParameters: queryParameters,
  );

  /// Replaces the selected scope destination; see NavigatorState.replacePath.
  static Future<T?> replacePath<T extends Object?>(
    BuildContext context,
    String path, {
    bool rootNavigator = false,
  }) => of(context, rootNavigator: rootNavigator).replacePath<T>(path);

  /// Replaces using a route name and decoded parameters; see NavigatorState.replaceNamed.
  static Future<T?> replaceNamed<T extends Object?>(
    BuildContext context,
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters = const <String, List<String>>{},
    bool rootNavigator = false,
  }) => of(context, rootNavigator: rootNavigator).replaceNamed<T>(
    name,
    pathParameters: pathParameters,
    queryParameters: queryParameters,
  );

  @override
  NavigatorState createState() => NavigatorState();
}

/// Owns the committed route stack and route-result lifetimes for a [Navigator].
///
/// Obtain the nearest scope with [Navigator.of]. Application operations express
/// intent; UIKit or Android owns native presentation and accepted interactive
/// transitions. A [RouterDriver] supplies desired page configuration rather than
/// maintaining a second mutable stack. Use a route's result Future for its
/// eventual result, not as evidence that an initial presentation just finished.
class NavigatorState extends State<Navigator> {
  NavigationTransactions? _navigation;
  Future<bool> Function(List<Future<bool>>)? _retireMountedHost;
  Future<bool>? _retirementCompletion;
  Listenable? _refreshSource;
  RouterDriver? _refreshDriver;
  VoidCallback? _refreshCallback;
  bool _refreshQueued = false;

  final _routes = <Key, Route<dynamic>>{};
  final _boundPageResults = <Key>{};

  final _pendingRoutedPushes =
      <
        ({
          int revision,
          int? source,
          Uri location,
          Type resultType,
          Future<Object?> result,
        })
      >[];

  _RedirectedIntent? _redirectedIntent;
  _PendingRedirectAdmission? _pendingRedirectAdmission;

  _RedirectedIntent? get _currentRedirectedIntent {
    final token = _redirectedIntent;
    if (token != null && !_redirectedIntentIsCurrent(token)) {
      token.resultRequest?.abandon();
      _redirectedIntent = null;
    }
    return _redirectedIntent;
  }

  NavigatorState? _root;

  int? _pendingPublicPopLifetime;

  final _pendingPublicPushes = <({int source, Route<dynamic> route})>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _root = Navigator.maybeOf(context, rootNavigator: true) ?? this;
    _debugConfigureRouter();
  }

  @override
  void didUpdateWidget(covariant Navigator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.router, widget.router)) {
      _navigation?.newRouterIntent();
      _redirectedIntent?.resultRequest?.abandon();
      _redirectedIntent = null;
    }
    _debugConfigureRouter();
    _syncRefreshSubscription();
  }

  void _debugConfigureRouter() {
    assert(() {
      final driver = widget.router;
      if (driver is! Router) return true;
      final parentNavigator = context
          .getInheritedWidgetOfExactType<_NavigatorScope>()
          ?.state;
      final parent = parentNavigator?.widget.router;
      final marker = (context as Element).parent?.widget;
      driver._debugAttachDiagnostics(
        parent is Router ? parent : null,
        nested: parentNavigator != null,
        shellBranch:
            marker is NavigationBranchActivity &&
            marker.navigatorKey == widget.key,
      );
      return true;
    }());
  }

  void _syncRefreshSubscription() {
    final driver = widget.router;
    final source = driver is Router ? driver.refreshListenable : null;
    if (identical(_refreshSource, source) &&
        identical(_refreshDriver, driver)) {
      return;
    }
    _removeRefreshSubscription();
    final navigation = _navigation;
    if (source == null || navigation == null || navigation.isRetiring) return;

    final errorZone = Zone.current;
    void refresh() {
      if (_refreshQueued) return;
      _refreshQueued = true;
      final generation = navigation.routerGeneration;
      scheduleMicrotask(() {
        if (!identical(_refreshCallback, refresh)) return;
        _refreshQueued = false;
        if (!mounted ||
            !identical(_navigation, navigation) ||
            navigation.isRetiring ||
            !identical(widget.router, driver) ||
            !identical(_refreshSource, source) ||
            navigation.routerGeneration != generation) {
          return;
        }
        if (navigation.committed.isNotEmpty && committedLocation == null) {
          return;
        }
        Future<void> operation;
        try {
          operation = _reevaluateCurrentLocation();
        } catch (error, stack) {
          reportFrameworkError('router refresh', error, stack, zone: errorZone);
          return;
        }
        unawaited(
          operation.then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (error is NavigationFailure &&
                  error.message == 'Router intent was superseded') {
                return;
              }
              if (!isReportedNavigationFailure(error)) {
                reportFrameworkError(
                  'router refresh',
                  error,
                  stack,
                  zone: errorZone,
                );
              }
            },
          ),
        );
      });
    }

    _refreshSource = source;
    _refreshDriver = driver;
    _refreshCallback = refresh;
    source.addListener(refresh);
  }

  void _removeRefreshSubscription() {
    final source = _refreshSource;
    final callback = _refreshCallback;
    _refreshSource = null;
    _refreshDriver = null;
    _refreshCallback = null;
    _refreshQueued = false;
    if (source != null && callback != null) source.removeListener(callback);
  }

  void _mounted(NavigationTransactions navigation) {
    _navigation = navigation;
    _redirectedIntent?.resultRequest?.abandon();
    _redirectedIntent = null;
    _pendingRedirectAdmission = null;
    _pendingPublicPopLifetime = null;
    _pendingPublicPushes.clear();
    _pendingRoutedPushes.clear();
    _syncRefreshSubscription();

    final routes = widget.onGenerateInitialRoutes(
      this,
      widget.initialRoute ?? Navigator.defaultRouteName,
    );

    final ingress = identical(_root, this)
        ? context.getInheritedWidgetOfExactType<NavigationIngressScope>()
        : null;

    if (ingress?.initialError case final error?) {
      ingress!.onRootReady(
        this,
        Future<void>.error(error, ingress.initialErrorStack),
      );
      return;
    }

    if (ingress?.initialLocation != null && widget.router == null) {
      throw StateError('An external location requires a RouterDriver.');
    }

    if (routes.isEmpty && widget.router != null) {
      final startup = _goLocation(
        ingress?.initialLocation ?? widget.router!.defaultLocation,
      );
      if (ingress != null) {
        ingress.onRootReady(this, startup);
        return;
      }
      final startupZone = Zone.current;
      unawaited(
        startup.then<void>(
          (_) {},
          onError: (Object error, StackTrace stack) {
            if (error is NavigationFailure &&
                error.message == 'Router intent was superseded') {
              return;
            }
            if (!isReportedNavigationFailure(error)) {
              reportFrameworkError(
                'initial route resolution',
                error,
                stack,
                zone: startupZone,
              );
            }
          },
        ),
      );
      return;
    }

    if (routes.isEmpty) {
      throw StateError('Navigator requires at least one initial route.');
    }

    final seen = <Route<dynamic>>{};

    for (final route in routes) {
      _validate(route);
      if (!seen.add(route)) {
        throw StateError('Initial route instances must be distinct.');
      }
    }

    for (final route in routes) {
      // Initial routes have no push caller.
      unawaited(
        _pushRoute(route, coalesce: false).then<void>(
          (_) {},
          onError: (Object error, StackTrace stack) {
            if (navigation.isRetiring &&
                error is NavigationFailure &&
                error.message == 'Navigator is retiring') {
              return;
            }
            if (!isReportedNavigationFailure(error)) {
              reportFrameworkError('initial route preparation', error, stack);
            }
          },
        ),
      );
    }

    // An imperative root still owns the application ingress boundary. Binding
    // it lets unsupported warm locations report an error and be acknowledged
    // without changing the existing imperative route stack.
    ingress?.onRootReady(this, Future<void>.value());
  }

  void _validate(Route<dynamic> route) {
    if (!mounted || _navigation == null || _navigation!.isRetiring) {
      throw StateError('Navigator is not mounted.');
    }

    if (route is! NativePageRoute<dynamic> && route is! _PageRoute<dynamic>) {
      throw UnsupportedError(
        'Only NativePageRoute has an admitted native mapping.',
      );
    }

    if (route._used) {
      throw StateError('A Route instance can only be pushed once.');
    }
    _validateSheetOptions(route._spec.presentation);
  }

  NativeControlRootElement? get _nativeRoot {
    Element? owner = context as Element;
    while (owner != null && owner is! NativeControlRootElement) {
      owner = owner.parent;
    }
    return owner as NativeControlRootElement?;
  }

  bool _hasPlatformSheetOptions(int platform, {int version = 1}) {
    final context = _nativeRoot?.measurementContext;
    return context != null &&
        context.platform == platform &&
        context.platformSheetOptionsVersion >= version;
  }

  void _validateSheetOptions(NavigationPresentation presentation) {
    final androidStops = presentation.android?.stops != null;
    final iosContent =
        presentation.ios?.detents?.contains(IOSSheetDetent.content) ?? false;
    if (!androidStops && !iosContent) return;

    final context = _nativeRoot?.measurementContext;
    if (context == null || (context.platform != 1 && context.platform != 2)) {
      throw UnsupportedError(
        'The native host platform is unavailable for platform sheet sizing. '
        'Use the default sheet or rebuild the native host.',
      );
    }
    if (context.platformSheetOptionsVersion >= 1) return;

    if (context.platform == 2 && androidStops) {
      throw UnsupportedError(
        'This Android host does not support AndroidSheetOptions.stops. '
        'Rebuild the host or use the native Android geometry options.',
      );
    }
    if (context.platform == 1 && iosContent) {
      throw UnsupportedError(
        'This iOS host does not support IOSSheetDetent.content. '
        'Rebuild the host or use another iOS detent.',
      );
    }
  }

  RouterDriver get _driver =>
      widget.router ?? (throw StateError('Navigator has no RouterDriver'));

  RouterSnapshot get _snapshot {
    final navigation = _navigation;
    final entries = navigation?.committed ?? const <NavigationEntry>[];
    final routed = <RouterEntry>[];
    for (final entry in entries) {
      final route = _routes[entry.spec.key];
      final spec = entry.spec;
      routed.add(
        RouterEntry(
          spec.key,
          route is _PageRoute<dynamic> ? route.page : null,
          spec is _RoutedSpec<dynamic> ? spec.page.location : null,
        ),
      );
    }
    return RouterSnapshot(
      revision: navigation?.revision ?? 0,
      entries: routed,
      committedLocation: routed.lastOrNull?.location,
    );
  }

  /// The top committed route's location, or null when the stack is empty or
  /// its top is an unaddressed imperative route.
  /// Pending resolution and presentation do not change this value.
  Uri? get committedLocation => _snapshot.committedLocation;

  /// Re-runs policy for a pending redirected intent or the current location.
  Future<void> reevaluateRoutes() {
    return _reevaluateCurrentLocation();
  }

  Future<void> _reevaluateCurrentLocation() {
    final redirected = _currentRedirectedIntent;
    if (redirected != null) return _retryRedirectedIntent(redirected);

    final location = committedLocation;
    if (location == null) {
      final driver = widget.router;
      if (driver == null || _navigation?.committed.isNotEmpty == true) {
        throw StateError('Navigator has no committed routed location.');
      }
      return _goLocation(driver.defaultLocation, reevaluation: true);
    }
    return _goLocation(location, reevaluation: true);
  }

  Future<void> _retryRedirectedIntent(_RedirectedIntent token) {
    final request = _beginRouterRequest(
      token.originalIntent.kind,
      token.originalIntent.location,
      reevaluation: true,
    );
    final resolved = _resolve(request);
    if (resolved is Future<RouterConfiguration>) {
      return resolved.then(
        (configuration) => _retryResolved(token, request, configuration),
      );
    }
    try {
      return _retryResolved(token, request, resolved);
    } catch (error, stack) {
      return Future<void>.error(error, stack);
    }
  }

  Future<void> _retryResolved(
    _RedirectedIntent token,
    _RouterRequest request,
    RouterConfiguration configuration,
  ) {
    if (!_requestIsCurrent(request) ||
        !identical(_currentRedirectedIntent, token) ||
        !_resumeStackIsCurrent(token)) {
      throw const NavigationFailure('Router intent was superseded');
    }
    if (configuration.redirectedFrom != null &&
        _redirectTargetUnchanged(token, configuration)) {
      return Future<void>.value();
    }
    final pendingResult = token.resultRequest;
    if (configuration.redirectedFrom == null && pendingResult != null) {
      try {
        _checkRequestedResultType(
          pendingResult.resultType,
          configuration.hierarchy.last,
        );
      } catch (error, stack) {
        pendingResult.fail(error, stack);
        _redirectedIntent = null;
        return Future<void>.error(error, stack);
      }
    }
    return _resumeResolved(token, request, configuration);
  }

  bool _redirectTargetUnchanged(
    _RedirectedIntent token,
    RouterConfiguration configuration,
  ) {
    final current = _navigation!.committed;
    final suffix = current.skip(token._anchorLifetimes.length).toList();
    final pages = configuration.hierarchy;
    if (suffix.isEmpty || pages.length < suffix.length) return false;

    if (token.kind == RouterIntentKind.go) {
      return pages.length == current.length && _sameRoutedPages(pages, current);
    }

    if (token.kind == RouterIntentKind.replace) {
      final parentCount = pages.length - 1;
      if (suffix.length != 1 ||
          parentCount > token._anchorLifetimes.length ||
          !_sameRoutedPages(
            pages.take(parentCount),
            current
                .take(token._anchorLifetimes.length)
                .skip(token._anchorLifetimes.length - parentCount),
          )) {
        return false;
      }
      return _sameRoutedPages(pages.skip(parentCount), suffix);
    }

    final anchorLength = token._anchorLifetimes.length;
    var branchStart = anchorLength;
    while (branchStart > 0 &&
        _routes[current[branchStart - 1].spec.key] is _PageRoute<dynamic>) {
      branchStart--;
    }
    final parentCount = pages.length - suffix.length;
    if (parentCount > anchorLength - branchStart) return false;
    if (!_sameRoutedPages(
      pages.take(parentCount),
      current.skip(anchorLength - parentCount).take(parentCount),
    )) {
      return false;
    }
    return _sameRoutedPages(pages.skip(parentCount), suffix);
  }

  bool _sameRoutedPages(
    Iterable<NavigationPage<dynamic>> pages,
    Iterable<NavigationEntry> entries,
  ) {
    final expected = pages.toList();
    final actual = entries.toList();
    if (expected.length != actual.length) return false;
    for (var i = 0; i < expected.length; i++) {
      final page = expected[i];
      final old = _routes[actual[i].spec.key];
      if (old is! _PageRoute<dynamic> ||
          old.page.key != page.key ||
          old.page._resultType != page._resultType ||
          old.page.presentation != page.presentation ||
          old.page.location != page.location ||
          old.page.configuration != page.configuration) {
        return false;
      }
    }
    return true;
  }

  Future<void> _resumeResolved(
    _RedirectedIntent token,
    _RouterRequest request,
    RouterConfiguration configuration,
  ) {
    if (!_requestIsCurrent(request) || !_resumeStackIsCurrent(token)) {
      throw const NavigationFailure('Router intent was superseded');
    }
    if (token.kind == RouterIntentKind.go) {
      return _goResolved(configuration, request);
    }

    final navigation = request.navigation;
    final current = navigation.committed;
    final anchorLength = token._anchorLifetimes.length;
    final pages = configuration.hierarchy;
    final desired = <NavigationRouteSpec<Object?>>[
      for (final entry in current.take(anchorLength)) entry.spec,
    ];
    final created = <_PageRoute<dynamic>>[];
    final used = current.map((entry) => entry.spec.key).toSet();

    if (token.kind == RouterIntentKind.replace) {
      if (pages.length > anchorLength + 1) {
        throw StateError('Replacement parents are not committed.');
      }
      for (var i = 0; i < pages.length - 1; i++) {
        final old =
            _routes[current[anchorLength - pages.length + 1 + i].spec.key];
        if (old is! _PageRoute<dynamic> ||
            old.page.key != pages[i].key ||
            old.page._resultType != pages[i]._resultType) {
          throw StateError('Replacement parents are incompatible.');
        }
      }
      final leaf = pages.last;
      _validatePresentationHierarchy([
        ...desired.map((spec) => spec.presentation),
        leaf.presentation,
      ]);
      final route = _registerPage(leaf, _occurrenceKey(leaf.key, used));
      created.add(route);
      desired.add(route._spec);
    } else {
      var anchorReusable = 0;
      var branchStart = anchorLength;
      while (branchStart > 0 &&
          _routes[current[branchStart - 1].spec.key] is _PageRoute<dynamic>) {
        branchStart--;
      }
      for (var count = pages.length - 1; count > 0; count--) {
        for (var start = anchorLength - count; start >= branchStart; start--) {
          if (_pagesMatchEntries(
            pages.take(count),
            current.skip(start).take(count),
          )) {
            anchorReusable = count;
            break;
          }
        }
        if (anchorReusable != 0) break;
      }

      var suffixReusable = 0;
      while (anchorReusable + suffixReusable < pages.length - 1 &&
          anchorLength + suffixReusable < current.length &&
          _pagesMatchEntries(
            [pages[anchorReusable + suffixReusable]],
            [current[anchorLength + suffixReusable]],
          )) {
        suffixReusable++;
      }
      _validatePresentationHierarchy([
        ...desired.map((spec) => spec.presentation),
        ...pages.skip(anchorReusable).map((page) => page.presentation),
      ]);
      for (var i = 0; i < suffixReusable; i++) {
        desired.add(
          pages[anchorReusable + i]._spec(current[anchorLength + i].spec.key),
        );
      }
      for (var i = anchorReusable + suffixReusable; i < pages.length; i++) {
        final page = pages[i];
        final key = _occurrenceKey(page.key, used);
        used.add(key);
        final route = _registerPage(page, key);
        created.add(route);
        desired.add(route._spec);
      }
    }

    final admission = (
      token: token,
      finalKey: desired.last.key,
      finalDestination: configuration.redirectedFrom == null,
    );
    _pendingRedirectAdmission = admission;
    late final Future<void> operation;
    try {
      operation = navigation.reconcile(
        desired,
        routerGeneration: request.generation,
        validateRequest: () =>
            _requestIsCurrent(request) && _resumeStackIsCurrent(token),
      );
    } catch (_) {
      if (identical(_pendingRedirectAdmission, admission)) {
        _pendingRedirectAdmission = null;
      }
      rethrow;
    }
    _watchRoutedOperation(
      operation,
      created,
      onCommitted: () {
        if (identical(_pendingRedirectAdmission, admission)) {
          _pendingRedirectAdmission = null;
        }
        _publishRedirectedIntent(
          request,
          configuration,
          token._anchorLifetimes,
          token.resultRequest,
        );
      },
      onFailed: (error, stack) {
        if (identical(_pendingRedirectAdmission, admission)) {
          _pendingRedirectAdmission = null;
        }
      },
    );
    return operation;
  }

  bool _resumeStackIsCurrent(_RedirectedIntent token) {
    final lifetimes = _navigation?.committed.map((entry) => entry.lifetimeId);
    return lifetimes != null &&
        _sameIntSequence(lifetimes, [
          ...token._anchorLifetimes,
          ...token._suffixLifetimes,
        ]);
  }

  bool _pagesMatchEntries(
    Iterable<NavigationPage<dynamic>> pages,
    Iterable<NavigationEntry> entries,
  ) {
    final left = pages.toList();
    final right = entries.toList();
    if (left.length != right.length) return false;
    for (var i = 0; i < left.length; i++) {
      final old = _routes[right[i].spec.key];
      if (old is! _PageRoute<dynamic> ||
          old.page.key != left[i].key ||
          old.page._resultType != left[i]._resultType) {
        return false;
      }
    }
    return true;
  }

  _RouterRequest _beginRouterRequest(
    RouterIntentKind kind,
    Uri location, {
    bool reevaluation = false,
  }) {
    final resolvesUnmatchedLocations = widget.router is Router;
    _validateUri(location, allowFragment: resolvesUnmatchedLocations);
    final requested = resolvesUnmatchedLocations
        ? location
        : _location(
            location.pathSegments,
            _immutableQuery(location.queryParametersAll),
          );
    final navigation = _navigation;
    if (!mounted || navigation == null || navigation.isRetiring) {
      throw StateError('Navigator is not mounted.');
    }
    return (
      navigation: navigation,
      epoch: navigation.epoch,
      revision: navigation.revision,
      topLifetime: navigation.committed.lastOrNull?.lifetimeId,
      generation: navigation.newRouterIntent(),
      intent: RouterIntent(kind, requested),
    );
  }

  bool _requestIsCurrent(_RouterRequest request) {
    final navigation = request.navigation;
    return _requestHasCurrentOwner(request) &&
        navigation.revision == request.revision &&
        navigation.committed.lastOrNull?.lifetimeId == request.topLifetime;
  }

  bool _requestHasCurrentOwner(_RouterRequest request) {
    final navigation = request.navigation;
    return mounted &&
        identical(_navigation, navigation) &&
        !navigation.isRetiring &&
        navigation.epoch == request.epoch &&
        navigation.routerGeneration == request.generation;
  }

  bool _redirectedIntentIsCurrent(_RedirectedIntent token) {
    final navigation = _navigation;
    if (!mounted ||
        !identical(token._owner, this) ||
        !identical(token._navigation, navigation) ||
        navigation == null ||
        navigation.isRetiring ||
        navigation.epoch != token._epoch ||
        navigation.revision != token._revision) {
      return false;
    }
    final lifetimes = navigation.committed.map((entry) => entry.lifetimeId);
    final expected = [...token._anchorLifetimes, ...token._suffixLifetimes];
    return token._suffixLifetimes.isNotEmpty &&
        lifetimes.length == expected.length &&
        _sameIntSequence(lifetimes, expected);
  }

  void _publishRedirectedIntent(
    _RouterRequest request,
    RouterConfiguration configuration,
    List<int> anchorLifetimes, [
    _RoutedResultRequest<dynamic>? resultRequest,
  ]) {
    if (configuration.redirectedFrom == null) return;
    final navigation = request.navigation;
    // A later request may advance the generation while this accepted redirect
    // settles. Its committed route retains the caller result until a later
    // navigation actually commits or the redirect is dismissed.
    if (!mounted ||
        !identical(_navigation, navigation) ||
        navigation.isRetiring ||
        navigation.epoch != request.epoch ||
        navigation.committed.lastOrNull?.spec.routeConfiguration !=
            configuration.hierarchy.last
                ._spec(navigation.committed.last.spec.key)
                .routeConfiguration) {
      return;
    }
    final lifetimes = navigation.committed
        .map((entry) => entry.lifetimeId)
        .toList();
    if (lifetimes.length <= anchorLifetimes.length ||
        !_sameIntSequence(
          lifetimes.take(anchorLifetimes.length),
          anchorLifetimes,
        )) {
      return;
    }
    _redirectedIntent = _RedirectedIntent(
      request.intent,
      this,
      navigation,
      navigation.epoch,
      navigation.revision,
      anchorLifetimes,
      lifetimes.skip(anchorLifetimes.length).toList(),
      resultRequest,
    );
  }

  FutureOr<RouterConfiguration> _resolve(_RouterRequest request) {
    final driver = _driver;
    FutureOr<RouterConfiguration> resolved;
    try {
      resolved = driver.resolve(request.intent, _snapshot);
    } catch (error, stack) {
      return Future<RouterConfiguration>.error(error, stack);
    }
    if (resolved is Future<RouterConfiguration>) {
      return resolved.then(
        (configuration) {
          if (!_requestIsCurrent(request)) {
            throw const NavigationFailure('Router intent was superseded');
          }
          return _validateConfiguration(request, configuration);
        },
        onError: (Object error, StackTrace stack) {
          if (!_requestIsCurrent(request)) {
            Error.throwWithStackTrace(
              const NavigationFailure('Router intent was superseded'),
              stack,
            );
          }
          Error.throwWithStackTrace(error, stack);
        },
      );
    }
    try {
      return _validateConfiguration(request, resolved);
    } catch (error, stack) {
      return Future<RouterConfiguration>.error(error, stack);
    }
  }

  RouterConfiguration _validateConfiguration(
    _RouterRequest request,
    RouterConfiguration configuration,
  ) {
    final allowFragment = widget.router is Router;
    _validateUri(configuration.location, allowFragment: allowFragment);
    if (configuration.location != configuration.hierarchy.last.location) {
      throw ArgumentError('Router hierarchy must end at its location.');
    }
    final keys = <Key>{};
    for (final page in configuration.hierarchy) {
      _validateUri(page.location, allowFragment: allowFragment);
      if (!keys.add(page.key)) {
        throw ArgumentError('Router hierarchy has duplicate page keys.');
      }
    }
    if (configuration.redirectedFrom case final source?) {
      if (source.kind != request.intent.kind ||
          source.location != request.intent.location) {
        throw ArgumentError('Redirect provenance does not match the request.');
      }
    }
    return configuration;
  }

  void _validatePresentationHierarchy(
    Iterable<NavigationPresentation> presentations,
  ) {
    final hierarchy = presentations.toList();
    if (hierarchy.isEmpty || hierarchy.first != NavigationPresentation.page) {
      throw ArgumentError('Navigation requires a base page presenter.');
    }
    _validateSheetOptions(hierarchy.last);
    for (var i = 0; i < hierarchy.length - 1; i++) {
      if (hierarchy[i] != NavigationPresentation.page) {
        throw ArgumentError('Only a terminal route may be an overlay.');
      }
    }
  }

  _PageRoute<dynamic> _registerPage(
    NavigationPage<dynamic> page,
    Key occurrenceKey,
  ) {
    final route = page._route(occurrenceKey);
    _validate(route);
    route._used = true;
    route._navigator = this;
    _routes[route._spec.key] = route;
    // Intermediate declarative pages have no public caller awaiting a result.
    unawaited(route.popped.then<void>((_) {}, onError: (Object _) {}));
    return route;
  }

  Key _occurrenceKey(Key base, Set<Key> used) =>
      used.contains(base) || _routes.containsKey(base)
      // A non-const object keeps duplicate occurrences distinct.
      // ignore: prefer_const_constructors
      ? ValueKey(Object())
      : base;

  /// Resolves and pushes a location through the attached RouterDriver.
  /// Returns the intended route result, including deferred admission after a guard
  /// redirect; handle errors on the Future. Pre-policy invalid input can throw.
  Future<T?> pushPath<T extends Object?>(String path) =>
      _pushLocation<T>(_parseLocation(path));

  /// Builds a location from a route name and decoded parameter maps, then pushes it.
  /// Repeated query values use lists; both maps default empty. Returns the route result.
  Future<T?> pushNamed<T extends Object?>(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters = const <String, List<String>>{},
  }) => _pushLocation<T>(
    _driver.locationForName(
      name,
      pathParameters: pathParameters,
      queryParameters: queryParameters,
    ),
  );

  Future<T?> _pushLocation<T extends Object?>(Uri location) {
    final navigation = _navigation;
    if (!mounted || navigation == null || navigation.isRetiring) {
      throw StateError('Navigator is not mounted.');
    }
    final source = navigation.committed.lastOrNull?.lifetimeId;
    for (final pending in _pendingRoutedPushes) {
      if (pending.revision == navigation.revision &&
          pending.source == source &&
          pending.location == location &&
          pending.resultType == T) {
        return pending.result as Future<T?>;
      }
    }

    final request = _beginRouterRequest(RouterIntentKind.push, location);

    // The platform owns a running transition and already routes input to the
    // page it reveals. A push requested meanwhile applies to the stack that
    // transition settles, not to the one it is leaving (ADR-0023, 2026-11-17).
    if (navigation.active?.native == true) {
      final result = Completer<T?>();
      final pending = (
        revision: request.revision,
        source: source,
        location: location,
        resultType: T,
        result: result.future as Future<Object?>,
      );
      _pendingRoutedPushes.add(pending);

      unawaited(
        navigation
            .whenReadyForRouterIntent(request.generation, () {
              _pendingRoutedPushes.remove(pending);
              if (!_requestHasCurrentOwner(request)) {
                throw const NavigationFailure('Router intent was superseded');
              }

              _pushLocation<T>(location).then<void>(
                result.complete,
                onError: result.completeNavigationError,
              );
              return Future<void>.value();
            })
            .then<void>(
              (_) {},
              onError: (Object error, StackTrace stack) {
                _pendingRoutedPushes.remove(pending);
                result.completeNavigationError(error, stack);
              },
            ),
      );
      return result.future;
    }

    final resolved = _resolve(request);
    if (resolved is Future<RouterConfiguration>) {
      final result = Completer<T?>();
      final pending = (
        revision: request.revision,
        source: source,
        location: location,
        resultType: T,
        result: result.future as Future<Object?>,
      );
      _pendingRoutedPushes.add(pending);
      unawaited(
        resolved.then<void>(
          (configuration) {
            _pendingRoutedPushes.remove(pending);
            try {
              final routeResult = _pushResolved<T>(configuration, request);
              unawaited(
                routeResult.then<void>(
                  result.complete,
                  onError: result.completeNavigationError,
                ),
              );
            } catch (error, stack) {
              result.completeNavigationError(error, stack);
            }
          },
          onError: (Object error, StackTrace stack) {
            _pendingRoutedPushes.remove(pending);
            result.completeNavigationError(error, stack);
          },
        ),
      );
      return result.future;
    }
    if (resolved.redirectedFrom != null) {
      try {
        return _pushResolved<T>(resolved, request);
      } catch (error, stack) {
        return Future<T?>.error(error, stack);
      }
    }
    return _pushResolved<T>(resolved, request);
  }

  Future<T?> _pushResolved<T extends Object?>(
    RouterConfiguration configuration,
    _RouterRequest request,
  ) {
    if (!_requestIsCurrent(request)) {
      throw const NavigationFailure('Router intent was superseded');
    }
    final navigation = request.navigation;
    final leaf = configuration.hierarchy.last;
    if (configuration.redirectedFrom == null) _checkResultType<T>(leaf);
    final resultRequest =
        configuration.redirectedFrom != null || leaf._hasBroadResultType
        ? _RoutedResultRequest<T>()
        : null;
    final source = navigation.committed.lastOrNull?.lifetimeId;

    final current = navigation.committed;
    final pages = configuration.hierarchy;
    var reusable = 0;
    // Only the active routed branch can supply existing ancestors. Its leaf may
    // be a sibling of the destination rather than the destination's parent.
    var branchStart = current.length;
    while (branchStart > 0 &&
        _routes[current[branchStart - 1].spec.key] is _PageRoute<dynamic>) {
      branchStart--;
    }
    for (var count = pages.length - 1; count > 0; count--) {
      for (var start = current.length - count; start >= branchStart; start--) {
        var matches = true;
        for (var i = 0; i < count; i++) {
          final entry = current[start + i];
          final old = _routes[entry.spec.key];
          if (old is! _PageRoute<dynamic> ||
              old.page.key != pages[i].key ||
              old.page._resultType != pages[i]._resultType) {
            matches = false;
            break;
          }
        }
        if (matches) {
          reusable = count;
          break;
        }
      }
      if (reusable != 0) break;
    }
    _validatePresentationHierarchy([
      ...current.map((entry) => entry.spec.presentation),
      ...pages.skip(reusable).map((page) => page.presentation),
    ]);
    final used = current.map((entry) => entry.spec.key).toSet();
    final created = <_PageRoute<dynamic>>[];
    final desired = current.map((entry) => entry.spec).toList();
    for (var i = reusable; i < pages.length; i++) {
      final page = pages[i];
      final key = _occurrenceKey(page.key, used);
      used.add(key);
      final route = _registerPage(page, key);
      created.add(route);
      desired.add(route._spec);
    }
    final result = resultRequest?.future ?? created.last.popped as Future<T?>;
    if (resultRequest != null) {
      // The intermediate route owns its own result, but has no public caller.
      unawaited(created.last.popped.then<void>((_) {}, onError: (Object _) {}));
    }
    final pending = (
      revision: request.revision,
      source: source,
      location: request.intent.location,
      resultType: T,
      result: result as Future<Object?>,
    );
    _pendingRoutedPushes.add(pending);
    final operation = navigation.reconcile(
      desired,
      routerGeneration: request.generation,
      validateRequest: () => _requestIsCurrent(request),
    );
    _watchRoutedOperation(
      operation,
      created,
      onDone: () {
        _pendingRoutedPushes.remove(pending);
      },
      onCommitted: () {
        if (configuration.redirectedFrom == null) {
          resultRequest?.bind(created.last);
        } else {
          _publishRedirectedIntent(
            request,
            configuration,
            current.map((entry) => entry.lifetimeId).toList(),
            resultRequest,
          );
        }
      },
      onFailed: (error, stack) => resultRequest?.fail(error, stack),
    );
    return result;
  }

  /// Resolves and reconciles to the desired location hierarchy. The Future reports
  /// the navigation operation, not a future page result. Policy failures error it.
  Future<void> goPath(String path) => _goLocation(_parseLocation(path));

  /// Resolves a named location with decoded path/query parameters, then applies goPath semantics.
  Future<void> goNamed(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters = const <String, List<String>>{},
  }) => _goLocation(
    _driver.locationForName(
      name,
      pathParameters: pathParameters,
      queryParameters: queryParameters,
    ),
  );

  Future<void> _goLocation(Uri location, {bool reevaluation = false}) {
    final navigation = _navigation;
    if (!mounted || navigation == null || navigation.isRetiring) {
      throw StateError('Navigator is not mounted.');
    }
    // A root without a RouterDriver cannot defer a routed request.
    _driver;
    final request = _beginRouterRequest(
      RouterIntentKind.go,
      location,
      reevaluation: reevaluation,
    );
    if (navigation.hasPendingTransactions) {
      return navigation.whenReadyForRouterIntent(request.generation, () {
        if (!_requestHasCurrentOwner(request)) {
          throw const NavigationFailure('Router intent was superseded');
        }
        final rebased = (
          navigation: navigation,
          epoch: request.epoch,
          revision: navigation.revision,
          topLifetime: navigation.committed.lastOrNull?.lifetimeId,
          generation: request.generation,
          intent: request.intent,
        );
        return _resolveAndGo(rebased);
      });
    }
    return _resolveAndGo(request);
  }

  Future<void> _resolveAndGo(_RouterRequest request) {
    final resolved = _resolve(request);
    if (resolved is Future<RouterConfiguration>) {
      return resolved.then(
        (configuration) => _goResolved(configuration, request),
      );
    }
    if (resolved.redirectedFrom != null) {
      try {
        return _goResolved(resolved, request);
      } catch (error, stack) {
        return Future<void>.error(error, stack);
      }
    }
    return _goResolved(resolved, request);
  }

  Future<void> _goResolved(
    RouterConfiguration configuration,
    _RouterRequest request,
  ) {
    if (!_requestIsCurrent(request)) {
      throw const NavigationFailure('Router intent was superseded');
    }
    final navigation = request.navigation;
    final pages = configuration.hierarchy;
    _validatePresentationHierarchy(pages.map((page) => page.presentation));
    final current = navigation.committed;
    final desired = <NavigationRouteSpec<Object?>>[];
    final created = <_PageRoute<dynamic>>[];
    final used = <Key>{};
    var compatible = true;
    for (var i = 0; i < pages.length; i++) {
      final page = pages[i];
      final old = i < current.length ? _routes[current[i].spec.key] : null;
      compatible =
          compatible &&
          old is _PageRoute<dynamic> &&
          old.page.key == page.key &&
          old.page._resultType == page._resultType;
      if (compatible) {
        desired.add(page._spec(old._spec.key));
        used.add(old._spec.key);
      } else {
        final key = _occurrenceKey(page.key, used);
        used.add(key);
        final route = _registerPage(page, key);
        created.add(route);
        desired.add(route._spec);
      }
    }
    final operation = navigation.reconcile(
      desired,
      routerGeneration: request.generation,
      validateRequest: () => _requestIsCurrent(request),
    );
    _watchRoutedOperation(
      operation,
      created,
      onCommitted: () =>
          _publishRedirectedIntent(request, configuration, const <int>[]),
    );
    return operation;
  }

  /// Resolves a location for replacement and returns the new route result.
  /// This is not a synchronous native-view replacement.
  Future<T?> replacePath<T extends Object?>(String path) =>
      _replaceLocation<T>(_parseLocation(path));

  /// Resolves a named replacement with decoded parameter maps; returns the new route result.
  Future<T?> replaceNamed<T extends Object?>(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters = const <String, List<String>>{},
  }) => _replaceLocation<T>(
    _driver.locationForName(
      name,
      pathParameters: pathParameters,
      queryParameters: queryParameters,
    ),
  );

  Future<T?> _replaceLocation<T extends Object?>(Uri location) {
    final navigation = _navigation;
    if (!mounted ||
        navigation == null ||
        navigation.isRetiring ||
        navigation.committed.isEmpty) {
      throw StateError('Navigator has no committed route to replace.');
    }
    final request = _beginRouterRequest(RouterIntentKind.replace, location);
    final resolved = _resolve(request);
    if (resolved is Future<RouterConfiguration>) {
      final result = Completer<T?>();
      unawaited(
        resolved.then<void>((configuration) {
          try {
            final routeResult = _replaceResolved<T>(configuration, request);
            unawaited(
              routeResult.then<void>(
                result.complete,
                onError: result.completeNavigationError,
              ),
            );
          } catch (error, stack) {
            result.completeNavigationError(error, stack);
          }
        }, onError: result.completeNavigationError),
      );
      return result.future;
    }
    if (resolved.redirectedFrom != null) {
      try {
        return _replaceResolved<T>(resolved, request);
      } catch (error, stack) {
        return Future<T?>.error(error, stack);
      }
    }
    return _replaceResolved<T>(resolved, request);
  }

  Future<T?> _replaceResolved<T extends Object?>(
    RouterConfiguration configuration,
    _RouterRequest request,
  ) {
    if (!_requestIsCurrent(request)) {
      throw const NavigationFailure('Router intent was superseded');
    }
    final navigation = request.navigation;
    final pages = configuration.hierarchy;
    final current = navigation.committed;
    final leaf = pages.last;
    if (configuration.redirectedFrom == null) _checkResultType<T>(leaf);
    final resultRequest =
        configuration.redirectedFrom != null || leaf._hasBroadResultType
        ? _RoutedResultRequest<T>()
        : null;
    if (pages.length > current.length) {
      throw StateError('Replacement parents are not committed.');
    }
    for (var i = 0; i < pages.length - 1; i++) {
      final existing =
          _routes[current[current.length - pages.length + i].spec.key];
      if (existing is! _PageRoute<dynamic> ||
          existing.page.key != pages[i].key ||
          existing.page._resultType != pages[i]._resultType) {
        throw StateError('Replacement parents are incompatible.');
      }
    }
    _validatePresentationHierarchy([
      ...current
          .take(current.length - 1)
          .map((entry) => entry.spec.presentation),
      leaf.presentation,
    ]);
    final key = _occurrenceKey(
      leaf.key,
      current.map((entry) => entry.spec.key).toSet(),
    );
    final route = _registerPage(leaf, key);
    if (resultRequest != null) {
      unawaited(route.popped.then<void>((_) {}, onError: (Object _) {}));
    }
    final operation = navigation.replaceTail(
      current.last.lifetimeId,
      route._spec,
      routerGeneration: request.generation,
      validateRequest: () => _requestIsCurrent(request),
    );
    _watchRoutedOperation(
      operation.committed,
      [route],
      onCommitted: () {
        if (configuration.redirectedFrom == null) {
          resultRequest?.bind(route);
        } else {
          _publishRedirectedIntent(
            request,
            configuration,
            current
                .take(current.length - 1)
                .map((entry) => entry.lifetimeId)
                .toList(),
            resultRequest,
          );
        }
      },
      onFailed: (error, stack) => resultRequest?.fail(error, stack),
    );
    unawaited(operation.result.then<void>((_) {}, onError: (Object _) {}));
    return resultRequest?.future ?? route.popped as Future<T?>;
  }

  void _checkResultType<T extends Object?>(NavigationPage<dynamic> page) =>
      _checkRequestedResultType(T, page);

  void _checkRequestedResultType(
    Type requestedType,
    NavigationPage<dynamic> page,
  ) {
    if (!page._hasBroadResultType &&
        requestedType != _resultTypeOf<Object?>() &&
        requestedType != page._resultType) {
      throw ArgumentError(
        'Requested result type does not match route definition.',
      );
    }
  }

  void _watchRoutedOperation(
    Future<void> operation,
    List<_PageRoute<dynamic>> created, {
    void Function()? onDone,
    void Function()? onCommitted,
    void Function(Object, StackTrace)? onFailed,
  }) {
    unawaited(
      operation.then<void>(
        (_) {
          onDone?.call();
          onCommitted?.call();
        },
        onError: (Object error, StackTrace stack) {
          onDone?.call();
          onFailed?.call(error, stack);
          for (final route in created) {
            final retained =
                _navigation?.active?.desired.any(
                  (entry) => entry.spec.key == route._spec.key,
                ) ??
                false;
            if (!route._result.isCompleted) {
              route._completeResultError(error, stack);
            }
            if (!retained) _disposeFailedRoute(route);
          }
        },
      ),
    );
  }

  /// Admits a one-use native route and returns its eventual typed result.
  /// Do not reuse a Route instance. Compatible duplicate pending requests may share
  /// a result and presentation; native transitions retain their ownership.
  Future<T?> push<T extends Object?>(Route<T> route) =>
      _pushRoute(route, coalesce: true);

  Future<T?> _pushRoute<T extends Object?>(
    Route<T> route, {
    required bool coalesce,
  }) {
    _validate(route);
    final source = _navigation!.committed.lastOrNull?.lifetimeId;
    if (coalesce && source != null) {
      for (final pending in _pendingPublicPushes) {
        final earlier = pending.route;
        if (pending.source == source &&
            earlier.runtimeType == route.runtimeType &&
            earlier._spec.resultType == route._spec.resultType &&
            earlier.settings.name == route.settings.name &&
            earlier.settings.arguments == route.settings.arguments) {
          // The same source route has already admitted this destination.
          // Preserve its one result Future and one native presentation.
          return earlier.popped as Future<T?>;
        }
      }
    }
    route._used = true;
    route._navigator = this;
    _routes[route._spec.key] = route;
    final operation = _navigation!.push(route._spec);

    final pending = source == null || !coalesce
        ? null
        : (source: source, route: route as Route<dynamic>);
    if (pending != null) _pendingPublicPushes.add(pending);

    // The transaction core has separate operation and result channels. The
    // public push result carries insertion failure, so consume the redundant
    // operation failure internally rather than exposing commit acknowledgements.
    unawaited(
      operation.committed.then<void>(
        (_) {
          if (pending != null) _pendingPublicPushes.remove(pending);
        },
        onError: (Object error, StackTrace stack) {
          if (pending != null) _pendingPublicPushes.remove(pending);
        },
      ),
    );

    unawaited(
      operation.result.then<void>(
        route._result.complete,
        onError: (Object error, StackTrace stack) {
          // A failed accepted insertion still owns native resources until its
          // release event. Queued failures have no such ownership to await.
          final retained =
              _navigation?.active?.desired.any(
                (entry) => entry.spec.key == route._spec.key,
              ) ??
              false;
          route._completeResultError(error, stack);
          if (!retained) _disposeFailedRoute(route);
        },
      ),
    );
    return route.popped;
  }

  void _disposeFailedRoute(Route<dynamic> route) {
    final removed = _routes.remove(route._spec.key);
    try {
      removed?.dispose();
    } catch (error, stack) {
      reportFrameworkError(
        'disposal of failed ${route.runtimeType}',
        error,
        stack,
      );
    }
  }

  /// Whether the current scope permits a pop; false while absent or retiring.
  /// This is a snapshot query, not a guarantee a later gesture or command succeeds.
  bool canPop() =>
      !(_navigation?.isRetiring ?? true) && (_navigation?.canPop ?? false);

  /// Requests native removal of the current route, delivering result when settled.
  /// An incompatible result type throws ArgumentError; an unmounted/retiring owner
  /// throws StateError. Calling pop does not synchronously dispose the route.
  void pop<T extends Object?>([T? result]) {
    final navigation = _navigation;

    if (!mounted || navigation == null || navigation.isRetiring) {
      throw StateError('Navigator is not mounted.');
    }

    if (navigation.committed.isNotEmpty &&
        !navigation.committed.last.spec.accepts(result)) {
      throw ArgumentError.value(
        result,
        'result',
        'Does not match the current route result type',
      );
    }

    if (!navigation.canPop) return;
    final target = navigation.committed.last.lifetimeId;

    // A native pop or an earlier press already owns this route's departure.
    // Repeated control events must not enqueue another logical pop.
    if (_pendingPublicPopLifetime == target ||
        (navigation.active?.isPop == true &&
            navigation.active!.before.last.lifetimeId == target)) {
      return;
    }

    _pendingPublicPopLifetime = target;
    final callerZone = Zone.current;

    unawaited(
      navigation
          .pop(result)
          .then<void>(
            (_) {
              if (identical(_navigation, navigation) &&
                  _pendingPublicPopLifetime == target) {
                _pendingPublicPopLifetime = null;
              }
            },
            onError: (Object error, StackTrace stack) {
              if (identical(_navigation, navigation) &&
                  _pendingPublicPopLifetime == target) {
                _pendingPublicPopLifetime = null;
              }
              if (error is NavigationFailure &&
                  error.message ==
                      'Pop target is no longer the committed top route' &&
                  (navigation.committed.isEmpty ||
                      navigation.committed.last.lifetimeId != target)) {
                return;
              }
              if (!isReportedNavigationFailure(error)) {
                reportFrameworkError(
                  'navigation pop',
                  error,
                  stack,
                  zone: callerZone,
                );
              }
            },
          ),
    );
  }

  void _committed(NavigationTransaction transaction) {
    final before = transaction.before;
    final after = transaction.desired;
    final token = _redirectedIntent;
    final admission = _pendingRedirectAdmission;

    if (token != null) {
      final expectedBefore = [
        ...token._anchorLifetimes,
        ...token._suffixLifetimes,
      ];
      final admitsOriginal =
          admission != null &&
          identical(admission.token, token) &&
          _sameIntSequence(
            before.map((entry) => entry.lifetimeId),
            expectedBefore,
          ) &&
          after.isNotEmpty &&
          after.last.spec.key == admission.finalKey;

      _redirectedIntent = null;
      if (admitsOriginal) {
        if (admission.finalDestination) {
          token.resultRequest?.bind(_routes[admission.finalKey]!);
        }
        _pendingRedirectAdmission = null;
      } else {
        token.resultRequest?.abandon();
        _pendingRedirectAdmission = null;
      }
    }

    Route<dynamic>? routeAt(List<NavigationEntry> entries, int index) =>
        index < 0 || index >= entries.length
        ? null
        : _routes[entries[index].spec.key];

    for (var index = 0; index < after.length; index++) {
      final entry = after[index];
      final route = _routes[entry.spec.key]!;
      if (route is _PageRoute<dynamic> && entry.spec is _RoutedSpec<dynamic>) {
        route.page = (entry.spec as _RoutedSpec<dynamic>).page;
      }
      if (route is _PageRoute<dynamic> &&
          _boundPageResults.add(entry.spec.key)) {
        unawaited(
          entry.popped.then<void>(
            route._result.complete,
            onError: (Object error, StackTrace stack) {
              if (!route._result.isCompleted) {
                route._completeResultError(error, stack);
              }
            },
          ),
        );
      }
      final oldIndex = before.indexWhere(
        (old) => old.lifetimeId == entry.lifetimeId,
      );

      final next = routeAt(after, index + 1);
      final oldNext = oldIndex < 0 ? null : routeAt(before, oldIndex + 1);

      if (oldIndex < 0 || !identical(next, oldNext)) {
        if (transaction.isPop && next == null && oldNext != null) {
          route.didPopNext(oldNext);
        } else {
          route.didChangeNext(next);
        }
      }
    }
    if (widget.router case final driver?) {
      driver.didCommit(_snapshot);
    }
    final parent = (context as Element).parent?.widget;
    if (parent case NavigationBranchActivity(
      :final navigatorKey,
      onPageCommitted: final publish?,
    ) when navigatorKey == widget.key) {
      final page = after.reversed
          .map((entry) => entry.spec)
          .where((spec) => spec.presentation == NavigationPresentation.page)
          .firstOrNull;
      Uri? sectionLocation;
      final router = widget.router;
      if (page is _RoutedSpec<dynamic> && router is Router) {
        try {
          final hierarchy = router._match(page.page.location).hierarchy;
          sectionLocation = hierarchy[hierarchy.length == 1 ? 0 : 1].location;
        } on ArgumentError {
          // A compatible Router update may have removed a retained page's path.
        }
      }
      publish(goPath, sectionLocation);
    }
  }

  @override
  void deactivate() {
    _removeRefreshSubscription();
    _retireRemovedTree();
    super.deactivate();
  }

  @override
  void dispose() {
    _removeRefreshSubscription();
    super.dispose();
  }

  Future<bool> _retireRemovedTree() {
    _removeRefreshSubscription();
    final existing = _retirementCompletion;
    if (existing != null) return existing;
    final pendingResult = _redirectedIntent?.resultRequest;
    _redirectedIntent = null;
    _pendingRedirectAdmission = null;
    final descendants = <NavigatorState>[];
    void find(Element element) {
      element.visitChildren((child) {
        if (child is StatefulElement && child.state is NavigatorState) {
          descendants.add(child.state as NavigatorState);
        } else {
          find(child);
        }
      });
    }

    find(context as Element);
    final releaseProofs = [
      for (final descendant in descendants) descendant._retireRemovedTree(),
    ];
    final release =
        _retireMountedHost?.call(releaseProofs) ?? Future.value(false);
    return _retirementCompletion = release.then(
      (released) {
        pendingResult?.abandon();
        return released;
      },
      onError: (Object error, StackTrace stack) {
        pendingResult?.abandon();
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final parent = (context as Element).parent?.widget;
    final branch =
        parent is NavigationBranchActivity && parent.navigatorKey == widget.key
        ? parent
        : null;

    return _NavigatorScope(
      state: this,
      root: _root ?? this,
      child: NavigationMountedHost(
        onRetirementReady: (retire) => _retireMountedHost = retire,
        onMounted: _mounted,
        onCommitted: _committed,
        initialBranch: branch,

        onReleased: (entry) {
          _boundPageResults.remove(entry.spec.key);
          final route = _routes.remove(entry.spec.key);
          route?.dispose();
        },
        onSessionReset: () {
          _removeRefreshSubscription();
          _redirectedIntent?.resultRequest?.abandon();
          _redirectedIntent = null;
          _pendingRedirectAdmission = null;
          for (final route in _routes.values.toList()) {
            route.dispose();
          }
          _routes.clear();
          _boundPageResults.clear();
        },

        diagnostic: (message) => reportFrameworkError(
          'navigation protocol',
          StateError(message),
          StackTrace.current,
        ),

        content: (entry) => _RouteContent(route: _routes[entry.spec.key]!),
        routeName: (entry) => _routes[entry.spec.key]?.settings.name,
      ),
    );
  }
}

extension _NavigationResultCompletion<T> on Completer<T> {
  void completeNavigationError(Object error, StackTrace stack) {
    if (isReportedNavigationFailure(error)) {
      // Each framework-returned Future still rejects. An ignored result
      // should not repeat a fault or rollback already reported by its owner.
      unawaited(future.then<void>((_) {}, onError: (Object _) {}));
    }
    completeError(error, stack);
  }
}

Type _resultTypeOf<T>() => T;

bool _sameIntSequence(Iterable<int> left, Iterable<int> right) {
  final a = left.iterator;
  final b = right.iterator;
  while (true) {
    final hasA = a.moveNext();
    final hasB = b.moveNext();
    if (hasA != hasB) return false;
    if (!hasA) return true;
    if (a.current != b.current) return false;
  }
}

class _NavigatorScope extends InheritedWidget {
  const _NavigatorScope({
    required this.state,
    required this.root,
    required super.child,
  });
  final NavigatorState state;
  final NavigatorState root;

  @override
  bool updateShouldNotify(_NavigatorScope oldWidget) =>
      state != oldWidget.state || root != oldWidget.root;
}

/// Internal bootstrap handoff for the application's root Router Navigator.
/// It supplies only a canonical location and a delivery hook; Navigator retains
/// all policy, transaction, and route authority.
class NavigationIngressScope extends InheritedWidget {
  const NavigationIngressScope({
    super.key,
    required this.initialLocation,
    this.initialError,
    this.initialErrorStack,
    required this.onRootReady,
    required super.child,
  });

  final Uri? initialLocation;
  final Object? initialError;
  final StackTrace? initialErrorStack;
  final void Function(NavigatorState navigator, Future<void> startup)
  onRootReady;

  @override
  bool updateShouldNotify(NavigationIngressScope oldWidget) =>
      initialLocation != oldWidget.initialLocation ||
      initialError != oldWidget.initialError ||
      initialErrorStack != oldWidget.initialErrorStack ||
      onRootReady != oldWidget.onRootReady;
}

class _RouteContent extends StatelessWidget {
  const _RouteContent({required this.route});

  final Route<dynamic> route;

  @override
  Widget build(BuildContext context) {
    final current = route;
    final content = current is NativePageRoute<dynamic>
        ? current.builder(context)
        : (current as _PageRoute<dynamic>).build(context);
    final activity = context
        .getInheritedWidgetOfExactType<NavigationActivity>();
    return activity?.isSheet == true
        ? content
        : OrdinaryPageBody(child: content);
  }
}
