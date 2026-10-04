import 'dart:async';

import 'package:natively_framework/natively_framework.dart';

import 'mounted_host.dart';
import 'transaction.dart';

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
  late final _spec = NavigationRouteSpec<T>(
    key: ValueKey(this),
    compatibility: runtimeType,
    presentation: NavigationPresentation.page,
  );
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

/// Experimental imperative native navigation. Supply the initial hierarchy
/// explicitly; no implicit path-prefix expansion or route-name matcher runs.
class Navigator extends StatefulWidget {
  const Navigator({
    super.key,
    this.initialRoute,
    required this.onGenerateInitialRoutes,
  });
  static const String defaultRouteName = '/';
  final String? initialRoute;
  final List<Route<dynamic>> Function(
    NavigatorState navigator,
    String initialRoute,
  )
  onGenerateInitialRoutes;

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

  @override
  NavigatorState createState() => NavigatorState();
}

class NavigatorState extends State<Navigator> {
  NavigationTransactions? _navigation;
  Future<bool> Function(List<Future<bool>>)? _retireMountedHost;
  Future<bool>? _retirementCompletion;

  final _routes = <Key, Route<dynamic>>{};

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

    final routes = widget.onGenerateInitialRoutes(
      this,
      widget.initialRoute ?? Navigator.defaultRouteName,
    );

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

    if (route is! NativePageRoute<dynamic>) {
      throw UnsupportedError(
        'Only NativePageRoute has an admitted native mapping.',
      );
    }

    if (route._used) {
      throw StateError('A Route instance can only be pushed once.');
    }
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
        final route = _routes.remove(entry.spec.key);
        route?.dispose();
      },
      onSessionReset: () {
        for (final route in _routes.values.toList()) {
          route.dispose();
        }
        _routes.clear();
      },

      diagnostic: (message) => Zone.current.handleUncaughtError(
        StateError(message),
        StackTrace.current,
      ),

      content: (entry) => _RouteContent(
        route: _routes[entry.spec.key]! as NativePageRoute<dynamic>,
      ),
    ),
  );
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

class _RouteContent extends StatelessWidget {
  const _RouteContent({required this.route});

  final NativePageRoute<dynamic> route;

  @override
  Widget build(BuildContext context) => route.builder(context);
}
