import 'dart:async';

import 'package:natively_framework/natively_framework.dart';

import 'mounted_host.dart';
import 'transaction.dart';

part 'router.dart';

/// Metadata associated with one logical route lifetime.
class RouteSettings {
  const RouteSettings({this.name, this.arguments});

  final String? name;
  final Object? arguments;
}

/// A native-backed logical route. Only admitted native route kinds can be pushed.
/// Queries describe committed state; [popped] completes on native settlement.
abstract class Route<T> {
  Route({RouteSettings? settings})
    : settings = settings ?? const RouteSettings();
  final RouteSettings settings;
  NavigatorState? _navigator;
  NavigatorState? get navigator => _navigator;
  final _result = Completer<T?>();
  Future<T?> get popped => _result.future;
  late final _ownedSpec = NavigationRouteSpec<T>(
    key: ValueKey(this),
    compatibility: runtimeType,
    presentation: NavigationPresentation.page,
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

  bool get isActive => _entry != null;
  bool get isCurrent =>
      isActive && _navigator!._navigation!.committed.last == _entry;
  bool get isFirst =>
      isActive && _navigator!._navigation!.committed.first == _entry;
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
  NativePageRoute({required this.builder, super.settings});
  final Widget Function(BuildContext context) builder;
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
  static const String defaultRouteName = '/';
  final String? initialRoute;
  final List<Route<dynamic>> Function(
    NavigatorState navigator,
    String initialRoute,
  )
  onGenerateInitialRoutes;
  final RouterDriver? router;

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

  static NavigatorState of(
    BuildContext context, {
    bool rootNavigator = false,
  }) =>
      maybeOf(context, rootNavigator: rootNavigator) ??
      (throw StateError(
        'Navigator.of() called with a context that has no Navigator ancestor.',
      ));

  static Future<T?> push<T extends Object?>(
    BuildContext context,
    Route<T> route,
  ) => of(context).push(route);

  static void pop<T extends Object?>(BuildContext context, [T? result]) =>
      of(context).pop(result);

  static bool canPop(BuildContext context) =>
      maybeOf(context)?.canPop() ?? false;

  static Future<T?> pushPath<T extends Object?>(
    BuildContext context,
    String path, {
    bool rootNavigator = false,
  }) => of(context, rootNavigator: rootNavigator).pushPath<T>(path);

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

  static Future<void> goPath(
    BuildContext context,
    String path, {
    bool rootNavigator = false,
  }) => of(context, rootNavigator: rootNavigator).goPath(path);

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

  static Future<T?> replacePath<T extends Object?>(
    BuildContext context,
    String path, {
    bool rootNavigator = false,
  }) => of(context, rootNavigator: rootNavigator).replacePath<T>(path);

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

class NavigatorState extends State<Navigator> {
  NavigationTransactions? _navigation;
  Future<bool> Function(List<Future<bool>>)? _retireMountedHost;
  Future<bool>? _retirementCompletion;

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

  NavigatorState? _root;

  int? _pendingPublicPopLifetime;

  final _pendingPublicPushes = <({int source, Route<dynamic> route})>[];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _root = Navigator.maybeOf(context, rootNavigator: true) ?? this;
  }

  void _mounted(NavigationTransactions navigation) {
    _navigation = navigation;
    _pendingPublicPopLifetime = null;
    _pendingPublicPushes.clear();
    _pendingRoutedPushes.clear();

    final routes = widget.onGenerateInitialRoutes(
      this,
      widget.initialRoute ?? Navigator.defaultRouteName,
    );

    if (routes.isEmpty && widget.router != null) {
      final configuration = _resolve(
        RouterIntentKind.go,
        widget.router!.defaultLocation,
      );
      final initial = <NavigationRouteSpec<Object?>>[];
      for (final page in configuration.hierarchy) {
        final route = _registerPage(page, page.key);
        initial.add(route._spec);
      }
      unawaited(_navigation!.reconcile(initial));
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
      // Initial routes have no push caller. Report failures through the ordinary
      // application error channel; successful results need no acknowledgement.
      unawaited(_pushRoute(route, coalesce: false));
    }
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

  Uri? get committedLocation => _snapshot.committedLocation;

  RouterConfiguration _resolve(RouterIntentKind kind, Uri location) {
    _validateUri(location);
    final resolved = _driver.resolve(RouterIntent(kind, location), _snapshot);
    if (resolved is Future<RouterConfiguration>) {
      throw UnsupportedError(
        'Asynchronous RouterDriver resolution is not admitted in Phase 14C.',
      );
    }
    final configuration = resolved;
    _validateUri(configuration.location);
    if (configuration.location != configuration.hierarchy.last.location) {
      throw ArgumentError('Router hierarchy must end at its location.');
    }
    final keys = <Key>{};
    for (final page in configuration.hierarchy) {
      _validateUri(page.location);
      if (!keys.add(page.key)) {
        throw ArgumentError('Router hierarchy has duplicate page keys.');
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

  Future<T?> pushPath<T extends Object?>(String path) =>
      _pushLocation<T>(_parseLocation(path));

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
    final configuration = _resolve(RouterIntentKind.push, location);
    final leaf = configuration.hierarchy.last;
    _checkResultType<T>(leaf);
    final canonical = configuration.location;
    final source = navigation.committed.lastOrNull?.lifetimeId;
    for (final pending in _pendingRoutedPushes) {
      if (pending.revision == navigation.revision &&
          pending.source == source &&
          pending.location == canonical &&
          pending.resultType == T) {
        return pending.result as Future<T?>;
      }
    }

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
    final result = created.last.popped as Future<T?>;
    final pending = (
      revision: navigation.revision,
      source: source,
      location: canonical,
      resultType: T,
      result: result as Future<Object?>,
    );
    _pendingRoutedPushes.add(pending);
    final operation = navigation.reconcile(
      desired,
      routerGeneration: navigation.newRouterIntent(),
    );
    _watchRoutedOperation(
      operation,
      created,
      onDone: () {
        _pendingRoutedPushes.remove(pending);
      },
    );
    return result;
  }

  Future<void> goPath(String path) => _goLocation(_parseLocation(path));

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

  Future<void> _goLocation(Uri location) {
    final navigation = _navigation;
    if (!mounted || navigation == null || navigation.isRetiring) {
      throw StateError('Navigator is not mounted.');
    }
    final configuration = _resolve(RouterIntentKind.go, location);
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
      routerGeneration: navigation.newRouterIntent(),
    );
    _watchRoutedOperation(operation, created);
    return operation;
  }

  Future<T?> replacePath<T extends Object?>(String path) =>
      _replaceLocation<T>(_parseLocation(path));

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
    final configuration = _resolve(RouterIntentKind.replace, location);
    final pages = configuration.hierarchy;
    final current = navigation.committed;
    final leaf = pages.last;
    _checkResultType<T>(leaf);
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
    final operation = navigation.replaceTail(
      current.last.lifetimeId,
      route._spec,
    );
    _watchRoutedOperation(operation.committed, [route]);
    unawaited(operation.result.then<void>((_) {}, onError: (Object _) {}));
    return route.popped as Future<T?>;
  }

  void _checkResultType<T extends Object?>(NavigationPage<dynamic> page) {
    if (T != _resultTypeOf<Object?>() && T != page._resultType) {
      throw ArgumentError(
        'Requested result type does not match route definition.',
      );
    }
  }

  void _watchRoutedOperation(
    Future<void> operation,
    List<_PageRoute<dynamic>> created, {
    void Function()? onDone,
  }) {
    unawaited(
      operation.then<void>(
        (_) {
          onDone?.call();
        },
        onError: (Object error, StackTrace stack) {
          onDone?.call();
          for (final route in created) {
            final retained =
                _navigation?.active?.desired.any(
                  (entry) => entry.spec.key == route._spec.key,
                ) ??
                false;
            if (!retained) _routes.remove(route._spec.key)?.dispose();
            if (!route._result.isCompleted) {
              route._result.completeError(error, stack);
            }
          }
        },
      ),
    );
  }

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
          if (!retained) _routes.remove(route._spec.key)?.dispose();
          route._result.completeError(error, stack);
        },
      ),
    );
    return route.popped;
  }

  bool canPop() =>
      !(_navigation?.isRetiring ?? true) && (_navigation?.canPop ?? false);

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
              callerZone.handleUncaughtError(error, stack);
            },
          ),
    );
  }

  void _committed(NavigationTransaction transaction) {
    final before = transaction.before;
    final after = transaction.desired;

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
                route._result.completeError(error, stack);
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
  }

  @override
  void deactivate() {
    _retireRemovedTree();
    super.deactivate();
  }

  Future<bool> _retireRemovedTree() {
    final existing = _retirementCompletion;
    if (existing != null) return existing;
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
    return _retirementCompletion =
        _retireMountedHost?.call(releaseProofs) ?? Future.value(false);
  }

  @override
  Widget build(BuildContext context) => _NavigatorScope(
    state: this,
    root: _root ?? this,
    child: NavigationMountedHost(
      onRetirementReady: (retire) => _retireMountedHost = retire,
      onMounted: _mounted,
      onCommitted: _committed,

      onReleased: (entry) {
        _boundPageResults.remove(entry.spec.key);
        final route = _routes.remove(entry.spec.key);
        route?.dispose();
      },
      onSessionReset: () {
        for (final route in _routes.values.toList()) {
          route.dispose();
        }
        _routes.clear();
        _boundPageResults.clear();
      },

      diagnostic: (message) => Zone.current.handleUncaughtError(
        StateError(message),
        StackTrace.current,
      ),

      content: (entry) => _RouteContent(route: _routes[entry.spec.key]!),
    ),
  );
}

Type _resultTypeOf<T>() => T;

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

class _RouteContent extends StatelessWidget {
  const _RouteContent({required this.route});

  final Route<dynamic> route;

  @override
  Widget build(BuildContext context) {
    final current = route;
    if (current is NativePageRoute<dynamic>) return current.builder(context);
    return (current as _PageRoute<dynamic>).build(context);
  }
}
