part of 'navigator.dart';

List<Uri> validatePairedSidebarLocations(
  Router router,
  List<String> locations,
) {
  final initial = router._matchCandidate(router.defaultLocation);
  final root = initial.matches.single.pattern;
  if (root.definition.builder == null) {
    throw ArgumentError('The sidebar default must declare a page.');
  }
  final paths = <Uri>[];
  for (final (index, location) in locations.indexed) {
    final path = _parseLocation(location, allowFragment: false);
    final candidate = router._matchCandidate(path);
    final matches = candidate.matches;
    final leaf = matches.last.pattern;
    if (path.hasQuery ||
        (index == 0
            ? candidate.destination.location != initial.destination.location
            : matches.length != 2 ||
                  matches.first.pattern != root ||
                  leaf.parameters.isNotEmpty ||
                  leaf.definition.builder == null ||
                  leaf.definition.presentation !=
                      NavigationPresentation.page)) {
      throw ArgumentError.value(
        location,
        'location',
        'Use the branch default page followed by its concrete child pages.',
      );
    }
    paths.add(candidate.destination.location);
  }
  if (paths.toSet().length != paths.length) {
    throw ArgumentError('Sidebar section locations must be distinct.');
  }
  return List.unmodifiable(paths);
}

/// An application location operation. Resolution does not mutate Navigator.
enum RouterIntentKind {
  /// Add a route occurrence to the committed stack.
  push,

  /// Reconcile the committed stack to the desired hierarchy.
  go,

  /// Replace the current routed occurrence.
  replace,
}

/// A pre-presentation route policy. Null allows the candidate; a path redirects.
typedef RouteGuard = FutureOr<String?> Function(NativeRouteState state);

/// Reasons a guard redirect cannot produce a valid final route configuration.
///
/// Unexpected exceptions thrown by a guard retain their original error and
/// stack instead of being converted to one of these reasons.
enum RouterPolicyFailureReason {
  /// The redirect string does not describe a valid location.
  invalidRedirect,

  /// The redirect location does not match a declared route.
  unmatchedRedirect,

  /// Policy revisited the same candidate during one resolution.
  redirectCycle,

  /// Resolution would exceed 16 redirects.
  redirectLimit,

  /// The final match has no page builder and policy supplied no redirect.
  missingRedirect,
}

/// A failed route-policy redirect, with its [reason] and associated [location].
///
/// Once policy evaluation begins, failures complete the navigation operation's
/// Future with an error, including failures from synchronous guards. Malformed
/// input rejected before policy evaluation can still throw synchronously.
final class RouterPolicyException implements Exception {
  const RouterPolicyException(this.reason, this.location);

  /// The policy failure category, including a missing redirect for a route
  /// that has no page builder.
  final RouterPolicyFailureReason reason;

  /// The attempted target for [RouterPolicyFailureReason.unmatchedRedirect].
  /// For other reasons, this is the candidate being evaluated when policy failed.
  final Uri location;

  @override
  String toString() => 'RouterPolicyException(${reason.name}: $location)';
}

/// Supplies immutable page configuration to an owning [Navigator].
abstract interface class RouterDriver {
  /// Location resolved when the owning Navigator initializes.
  Uri get defaultLocation;

  /// Resolves application intent against a committed snapshot.
  ///
  /// Returns desired page configuration, synchronously or asynchronously;
  /// resolution itself must not mutate the Navigator or present native UI.
  /// The Navigator owns reconciliation, route lifetimes and presentation.
  FutureOr<RouterConfiguration> resolve(
    RouterIntent intent,
    RouterSnapshot snapshot,
  );

  /// Builds a location for a route name and decoded parameter values.
  ///
  /// Query values are lists so repeated query parameters remain expressible.
  Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters = const <String, List<String>>{},
  });

  /// Observes a configuration committed by the owning Navigator.
  ///
  /// A resolved candidate alone is not a commit notification.
  void didCommit(RouterSnapshot snapshot);
}

/// A reusable route definition. It does not own a route lifetime or result.
final class NativeRoute<T extends Object?> {
  NativeRoute({
    required this.path,
    this.builder,
    this.name,
    this.presentation = NavigationPresentation.page,
    this.guard,
    List<NativeRoute<dynamic>> routes = const <NativeRoute<dynamic>>[],
  }) : routes = List.unmodifiable(routes) {
    if (builder == null) {
      if (guard == null) {
        throw ArgumentError('NativeRoute $path requires a builder or guard.');
      }
      if (presentation != NavigationPresentation.page) {
        throw ArgumentError(
          'NativeRoute $path requires a builder to present an overlay.',
        );
      }
    }
  }

  /// Route template. A root starts with `/`. A segment such as `:id` captures
  /// a decoded parameter for [NativeRouteState.pathParameters].
  final String path;

  /// Optional globally unique name for location generation within the router.
  final String? name;

  /// Shared native presentation configuration. `const .sheet()` retains
  /// native defaults; configured sheet options are initial-only and cannot
  /// change while retaining the same logical sheet route.
  final NavigationPresentation presentation;

  /// Optional policy evaluated before content is presented, after [Router.guard]
  /// and any ancestor route guards. Return null to continue or a path to redirect.
  /// On a builderless route this receives the full matched destination, including
  /// child path parameters. If that route is the terminal match, it must redirect
  /// unless an earlier guard already redirected. With a builder, the guard sees
  /// this route's matched prefix and parameters.
  final RouteGuard? guard;

  /// Builds the mounted page with the decoded state for this route's match.
  /// May be omitted when [guard] is supplied. A builderless route participates
  /// in matching and policy without contributing a page or Back entry.
  final Widget Function(BuildContext context, NativeRouteState state)? builder;

  /// Child route templates below this route. The constructor copies the list.
  final List<NativeRoute<dynamic>> routes;

  NavigationPage<T> _page(
    String template,
    NativeRouteState state,
  ) => NavigationPage<T>(
    key: ValueKey(
      '$template|${Uri(queryParameters: {for (final key in state.pathParameters.keys.toList()..sort()) key: state.pathParameters[key]!}).query}',
    ),
    location: state.location,
    configuration: state,
    presentation: presentation,
    builder: (context) => builder!(context, state),
  );
}

/// Immutable decoded location data delivered to a page builder.
final class NativeRouteState {
  NativeRouteState({
    required this.location,
    required Map<String, String> pathParameters,
    required Map<String, List<String>> queryParameters,
  }) : pathParameters = Map.unmodifiable(pathParameters),
       queryParameters = Map.unmodifiable({
         for (final entry in queryParameters.entries)
           entry.key: List<String>.unmodifiable(entry.value),
       });

  /// Application location, including its query and any fragment on the leaf.
  /// For an unmatched location this is the requested URI after app-link mapping.
  final Uri location;

  /// Read-only decoded template captures, keyed by segment name.
  final Map<String, String> pathParameters;

  /// Read-only decoded query values. Repeated names retain their value lists.
  final Map<String, List<String>> queryParameters;

  @override
  bool operator ==(Object other) =>
      other is NativeRouteState &&
      location == other.location &&
      _sameMap(pathParameters, other.pathParameters) &&
      _sameQuery(queryParameters, other.queryParameters);

  @override
  int get hashCode => Object.hash(
    location,
    _mapHash(pathParameters),
    _queryHash(queryParameters),
  );
}

/// Desired page data; the Navigator assigns its actual lifetime and presentation.
final class NavigationPage<T extends Object?> {
  NavigationPage({
    required this.key,
    required this.location,
    required this.configuration,
    required this.builder,
    this.presentation = NavigationPresentation.page,
  });

  /// Logical page identity used when matching a desired hierarchy.
  final Key key;

  /// Resolved location of this page within the desired hierarchy.
  final Uri location;

  /// Driver-supplied page data available to the reconciliation contract.
  final Object configuration;

  /// Shared native presentation configuration. `const .sheet()` retains
  /// native defaults; configured sheet options are initial-only and cannot
  /// change while retaining the same logical sheet route.
  final NavigationPresentation presentation;

  /// Builds this page when the Navigator prepares its content.
  final Widget Function(BuildContext context) builder;

  Type get _resultType => T;
  bool get _hasBroadResultType =>
      T == _resultTypeOf<dynamic>() || T == _resultTypeOf<Object?>();
  NavigationRouteSpec<T> _spec(Key occurrenceKey) =>
      _RoutedSpec<T>(this, occurrenceKey);

  _PageRoute<T> _route(Key occurrenceKey) => _PageRoute<T>(this, occurrenceKey);
}

final class _RoutedSpec<T extends Object?> extends NavigationRouteSpec<T> {
  _RoutedSpec(this.page, Key key)
    : super(
        key: key,
        compatibility: NavigationPage<T>,
        presentation: page.presentation,
      );

  final NavigationPage<T> page;

  @override
  Object get routeConfiguration => (page.location, page.configuration);
}

/// An immutable location request supplied to [RouterDriver.resolve].
///
/// This describes application intent; it does not own a route lifetime or
/// indicate that native presentation has completed.
final class RouterIntent {
  const RouterIntent(this.kind, this.location);

  /// How the caller wants to change the committed stack.
  final RouterIntentKind kind;

  /// The requested location supplied to the driver before it evaluates policy.
  final Uri location;
}

/// Navigator-owned provenance for a committed intermediate redirect target.
/// It does not own a route or a pending native presentation.
final class _RedirectedIntent {
  _RedirectedIntent(
    this.originalIntent,
    this._owner,
    this._navigation,
    this._epoch,
    this._revision,
    List<int> anchorLifetimes,
    List<int> suffixLifetimes,
    this.resultRequest,
  ) : _anchorLifetimes = List.unmodifiable(anchorLifetimes),
      _suffixLifetimes = List.unmodifiable(suffixLifetimes);

  final RouterIntent originalIntent;

  Uri get location => originalIntent.location;
  RouterIntentKind get kind => originalIntent.kind;

  final NavigatorState _owner;
  final NavigationTransactions _navigation;
  final int _epoch;
  final int _revision;
  final List<int> _anchorLifetimes;
  final List<int> _suffixLifetimes;
  final _RoutedResultRequest<dynamic>? resultRequest;
}

/// One entry in the Navigator's committed stack snapshot.
///
/// [key] identifies the committed occurrence. [page] and [location] can be null
/// for imperative routes that have no routed page configuration.
final class RouterEntry {
  const RouterEntry(this.key, this.page, this.location);

  /// The key of this committed occurrence. Repeated pushes of a page can have
  /// different occurrence keys even when they share a [NavigationPage.key].
  final Key key;

  /// The routed declaration, or null for an imperative route without one.
  final NavigationPage<dynamic>? page;

  /// This entry's routed location, or null for an unaddressed imperative route.
  final Uri? location;
}

/// Immutable view of a Navigator's committed revision and stack entries.
///
/// The entries list is copied and made unmodifiable. A driver reads this value
/// to resolve intent; it does not use it as a second mutable navigation stack.
final class RouterSnapshot {
  RouterSnapshot({
    required this.revision,
    required List<RouterEntry> entries,
    required this.committedLocation,
  }) : entries = List.unmodifiable(entries);

  /// Revision of the owning Navigator's committed stack. Resolution alone
  /// does not advance it.
  final int revision;

  /// Committed entries in stack order, from the bottom route to the top.
  /// Includes both routed and imperative entries.
  final List<RouterEntry> entries;

  /// The top entry's location, or null when the stack is empty or its top is
  /// an unaddressed imperative route.
  final Uri? committedLocation;
}

/// Desired root-to-leaf page hierarchy returned by a [RouterDriver].
///
/// [hierarchy] is copied and made unmodifiable. It must be nonempty and end at
/// [location]; only the terminal page may use an overlay presentation. Invalid
/// configurations throw [ArgumentError] during construction.
///
/// [redirectedFrom] records the original intent when policy actually redirected,
/// not merely when URI spelling was canonicalized. Navigator owns committing
/// this configuration and any subsequent native transition.
final class RouterConfiguration {
  RouterConfiguration({
    required this.location,
    required List<NavigationPage<dynamic>> hierarchy,
    this.redirectedFrom,
  }) : hierarchy = List.unmodifiable(hierarchy) {
    if (this.hierarchy.isEmpty || this.hierarchy.last.location != location) {
      throw ArgumentError('Router hierarchy must end at its location.');
    }
    for (var i = 0; i < this.hierarchy.length - 1; i++) {
      if (this.hierarchy[i].presentation != NavigationPresentation.page) {
        throw ArgumentError('Only a terminal route may be an overlay.');
      }
    }
  }

  /// Final desired location after resolution. Equals the last page's location
  /// in [hierarchy].
  final Uri location;

  /// Unmodifiable desired page list, ordered from root to leaf. Only the last
  /// page can request an overlay presentation.
  final List<NavigationPage<dynamic>> hierarchy;

  /// The initial intent when policy redirected. Null for a direct resolution,
  /// including one that only normalizes the URI.
  final RouterIntent? redirectedFrom;
}

/// Built-in path matcher, named-location generator and route policy evaluator.
///
/// Resolution can be asynchronous when this router or a matched route declares
/// a guard.
final class Router implements RouterDriver {
  Router({
    required List<NativeRoute<dynamic>> routes,
    required String defaultLocation,
    this.guard,
    this.refreshListenable,
    this.debugLogDiagnostics = false,
    this.errorBuilder,
  }) : routes = List.unmodifiable(routes),
       defaultLocation = _parseLocation(defaultLocation, allowFragment: false) {
    if (routes.isEmpty) throw ArgumentError('Router requires routes.');
    _compile(routes, null, const []);
    // Validate the default match before the app is mounted.
    final initial = _matchCandidate(this.defaultLocation);
    final leaf = initial.matches.last.pattern.definition;
    if (leaf.builder != null &&
        initial.matches
                .firstWhere((match) => match.pattern.definition.builder != null)
                .pattern
                .definition
                .presentation !=
            NavigationPresentation.page) {
      throw ArgumentError('Default location requires a base page.');
    }
    _debugLogConfiguration();
  }

  /// Nonempty immutable list of root declarations. Defaults and names are
  /// checked against this route tree when the router is created.
  final List<NativeRoute<dynamic>> routes;

  /// Policy evaluated first for every destination, including an unmatched
  /// incoming location and any matched redirect.
  ///
  /// Receives the destination's complete [NativeRouteState]. Return null to
  /// continue with the matched [NativeRoute.guard] callbacks from root to leaf,
  /// or return a path to start policy evaluation for another destination.
  final RouteGuard? guard;

  /// Builds the page for an unmatched application location after [guard] allows it.
  ///
  /// The state contains the requested application URI and has no path captures.
  /// If omitted, Router uses its built-in “Page not found” page and shows the
  /// requested application URI. Invalid locations, invalid redirect targets
  /// and exceptions keep their error paths.
  final Widget Function(BuildContext context, NativeRouteState state)?
  errorBuilder;

  /// Optional caller-owned source for policy refresh. The Navigator subscribes
  /// while attached and can reevaluate a committed redirect when it changes.
  final Listenable? refreshListenable;

  /// Prints route templates and resolution/commit summaries in debug builds.
  ///
  /// Defaults to false. Profile/release builds are quiet. Values from locations,
  /// queries and results are omitted. Route-first shell branches inherit enabled
  /// diagnostics when mounted; arbitrary nested Routers opt in independently.
  /// Builders and guards are never executed to discover routes.
  final bool debugLogDiagnostics;

  @override
  final Uri defaultLocation;

  final _roots = <_RoutePattern>[];
  final _names = <String, _RoutePattern>{};

  static int _nextDiagnosticId = 1;
  int? _diagnosticId;
  bool _inheritedDiagnostics = false;
  String? _diagnosticScope;

  bool get _diagnosticsEnabled => debugLogDiagnostics || _inheritedDiagnostics;

  void _debugLogConfiguration() {
    assert(() {
      if (!_diagnosticsEnabled || _diagnosticId != null) return true;
      _diagnosticId = _nextDiagnosticId++;
      final text = StringBuffer('configuration\n')
        ..writeln(
          'Default location: ${_diagnosticLocation(defaultLocation)}'
          ' (template; values omitted)',
        )
        ..writeln('Full paths for routes:');

      void writeTree(List<_RoutePattern> patterns, String indent) {
        for (var i = 0; i < patterns.length; i++) {
          final pattern = patterns[i];
          final last = i == patterns.length - 1;
          final definition = pattern.definition;
          final kind = definition.builder == null
              ? 'redirect'
              : definition.presentation.kind.name;
          text.writeln(
            '$indent${last ? '└── ' : '├── '}'
            '${_diagnosticText(pattern.templateId)} '
            '[$kind]',
          );
          writeTree(pattern.children, '$indent${last ? '    ' : '│   '}');
        }
      }

      writeTree(_roots, '');
      if (_names.isNotEmpty) {
        text.writeln('Names → full paths:');
        for (final entry in _names.entries) {
          text.writeln(
            '  ${_diagnosticText(entry.key)} → '
            '${_diagnosticText(entry.value.templateId)}',
          );
        }
      }
      _writeDiagnostic(text.toString().trimRight());
      return true;
    }());
  }

  void _debugAttachDiagnostics(
    Router? parent, {
    required bool nested,
    required bool shellBranch,
  }) {
    assert(() {
      _inheritedDiagnostics =
          shellBranch && parent?._diagnosticsEnabled == true;
      if (!_diagnosticsEnabled) return true;
      _debugLogConfiguration();
      final parentId = parent?._diagnosticId;
      final scope = !nested
          ? 'root Navigator'
          : '${shellBranch ? 'shell branch' : 'nested Navigator'}'
                '${parentId == null ? '' : ' of Router #$parentId'}';
      if (_diagnosticScope != scope) {
        _diagnosticScope = scope;
        _writeDiagnostic('scope: $scope');
      }
      return true;
    }());
  }

  void _debugLog(String Function() message) {
    assert(() {
      if (_diagnosticsEnabled) _writeDiagnostic(message());
      return true;
    }());
  }

  void _writeDiagnostic(String message) {
    // stdout is the existing Natively runner/IDE console diagnostic path.
    // A custom sink must not change navigation results or error ownership.
    try {
      Zone.current.print('[Natively.Router] Router #$_diagnosticId $message');
    } catch (_) {
      // Optional diagnostics cannot fail an otherwise valid navigation.
    }
  }

  String _diagnosticLocation(Uri? location) {
    if (location == null) return '(no routed location)';
    try {
      final candidate = _tryMatchCandidate(location);
      return candidate == null
          ? '(unmatched location; values omitted)'
          : _diagnosticText(candidate.matches.last.pattern.templateId);
    } on ArgumentError {
      return '(unmatched location; values omitted)';
    } on FormatException {
      return '(invalid location; values omitted)';
    }
  }

  String _diagnosticText(String text) =>
      text.replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ');

  void _compile(
    List<NativeRoute<dynamic>> definitions,
    _RoutePattern? parent,
    List<String> parentParameters,
  ) {
    final siblingPatterns = <String>{};
    for (final definition in definitions) {
      final top = parent == null;
      final path = definition.path;
      if (top && !path.startsWith('/')) {
        throw ArgumentError('Invalid route path: $path');
      }
      if (path.contains('?') ||
          path.contains('#') ||
          path.contains('%') ||
          path.contains('//') ||
          (path.endsWith('/') && path != '/') ||
          (!top && (path.isEmpty || path == '/'))) {
        throw ArgumentError('Invalid route path: $path');
      }
      final parts = path == '/'
          ? <String>[]
          : (path.startsWith('/') ? path.substring(1) : path).split('/');
      if (parts.any((part) => part.isEmpty || part == '.' || part == '..')) {
        throw ArgumentError('Invalid route segment: $path');
      }
      final signature = parts
          .map((part) => part.startsWith(':') ? ':' : part)
          .join('/');
      if (!siblingPatterns.add(signature)) {
        throw ArgumentError('Ambiguous sibling route: $path');
      }
      final parameters = [...parentParameters];
      for (final part in parts.where((part) => part.startsWith(':'))) {
        final name = part.substring(1);
        if (!RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(name) ||
            parameters.contains(name)) {
          throw ArgumentError('Invalid or repeated route parameter: $name');
        }
        parameters.add(name);
      }
      final pattern = _RoutePattern(definition, [
        ...?parent?.segments,
        ...parts,
      ], parameters);
      if (definition.name case final name?) {
        if (name.isEmpty || _names.containsKey(name)) {
          throw ArgumentError('Duplicate or empty route name: $name');
        }
        _names[name] = pattern;
      }
      if (parent == null) {
        _roots.add(pattern);
      } else {
        parent.children.add(pattern);
      }
      _compile(definition.routes, pattern, parameters);
    }
  }

  @override
  FutureOr<RouterConfiguration> resolve(
    RouterIntent intent,
    RouterSnapshot snapshot,
  ) {
    try {
      final initial =
          _tryMatchCandidate(intent.location) ??
          (
            destination: NativeRouteState(
              location: intent.location,
              pathParameters: const {},
              queryParameters: intent.location.queryParametersAll,
            ),
            matches: const <_RouteMatch>[],
          );
      _debugLog(() {
        final pattern = initial.matches.lastOrNull?.pattern;
        return pattern == null
            ? '${intent.kind.name} unmatched location (values omitted)'
            : '${intent.kind.name} matched '
                  '${_diagnosticText(pattern.templateId)} (requested)';
      });
      if (guard == null &&
          initial.matches.every(
            (match) => match.pattern.definition.guard == null,
          )) {
        return _configurationFor(initial);
      }
      return _resolvePolicy(intent, initial);
    } catch (error) {
      _debugLog(() => 'resolution failed (${error.runtimeType})');
      rethrow;
    }
  }

  RouterConfiguration _unmatchedConfiguration(NativeRouteState state) {
    final location = state.location;

    return RouterConfiguration(
      location: location,
      hierarchy: [
        NavigationPage<Object?>(
          key: ValueKey((#unmatchedRoute, location.path)),
          location: location,
          configuration: state,

          builder: (context) {
            return errorBuilder?.call(context, state) ??
                Scaffold(
                  appBar: const AppBar(title: Text('Page not found')),

                  body: SafeArea(
                    minimum: const EdgeInsets.all(16),

                    child: Center(
                      child: SingleChildScrollView(
                        primary: false,

                        child: DefaultTextStyle(
                          style: DefaultTextStyle.of(context).style,

                          child: Text('No page was found for $location.'),
                        ),
                      ),
                    ),
                  ),
                );
          },
        ),
      ],
    );
  }

  Future<RouterConfiguration> _resolvePolicy(
    RouterIntent intent,
    _RouteCandidate initial,
  ) async {
    try {
      final routerGuard = guard;
      var candidate = initial;
      var redirects = 0;
      final visited = <String>{};

      while (true) {
        final location = candidate.destination.location;
        final key = [
          location.toString(),
          intent.kind.name,
          ...candidate.matches.map((match) => match.pattern.templateId),
        ].map(Uri.encodeComponent).join('|');
        if (!visited.add(key)) {
          throw RouterPolicyException(
            RouterPolicyFailureReason.redirectCycle,
            location,
          );
        }

        String? redirect;
        if (routerGuard != null) {
          redirect = await routerGuard(candidate.destination);
        }

        for (final match in candidate.matches) {
          if (redirect != null) break;
          final definition = match.pattern.definition;
          final routeGuard = definition.guard;
          if (routeGuard == null) continue;
          final state = definition.builder == null
              ? candidate.destination
              : match.state;
          redirect = await routeGuard(state);
        }

        if (redirect == null) {
          if (redirects == 0) return _configurationFor(candidate);
          return _configurationFor(candidate, redirectedFrom: intent);
        }

        if (redirects == 16) {
          throw RouterPolicyException(
            RouterPolicyFailureReason.redirectLimit,
            location,
          );
        }
        redirects++;

        Uri target;
        try {
          target = _parseLocation(redirect, allowFragment: false);
        } on ArgumentError {
          throw RouterPolicyException(
            RouterPolicyFailureReason.invalidRedirect,
            location,
          );
        } on FormatException {
          throw RouterPolicyException(
            RouterPolicyFailureReason.invalidRedirect,
            location,
          );
        }
        final next = _tryMatchCandidate(target);
        if (next == null) {
          throw RouterPolicyException(
            RouterPolicyFailureReason.unmatchedRedirect,
            target,
          );
        }
        final previous = candidate.matches.lastOrNull?.pattern;
        _debugLog(
          () =>
              'redirect '
              '${previous == null ? '(unmatched location)' : _diagnosticText(previous.templateId)} → '
              '${_diagnosticText(next.matches.last.pattern.templateId)} (resolved)',
        );
        candidate = next;
      }
    } catch (error) {
      _debugLog(() => 'resolution failed (${error.runtimeType})');
      rethrow;
    }
  }

  _RouteCandidate _matchCandidate(Uri location) =>
      _tryMatchCandidate(location) ??
      (throw ArgumentError.value(location, 'location', 'Unmatched route'));

  // Sidebar reporting inspects retained concrete page locations without policy.
  RouterConfiguration _match(Uri location) {
    final candidate = _matchCandidate(location);
    if (candidate.matches.last.pattern.definition.builder == null) {
      throw ArgumentError.value(location, 'location', 'Route has no page');
    }
    return _configurationFor(candidate);
  }

  _RouteCandidate? _tryMatchCandidate(Uri location) {
    _validateUri(location);
    final segments = location.pathSegments;
    final chain = <_RoutePattern>[];
    final parameters = <String, String>{};

    bool descend(List<_RoutePattern> choices, int offset) {
      final ordered = choices.toList()
        ..sort((a, b) => _compareSpecificity(a, b, offset));
      for (final candidate in ordered) {
        final localCount = candidate.segments.length - offset;
        if (offset + localCount > segments.length) continue;
        final previous = <String, String>{...parameters};
        final found = <String, String>{...previous};
        var matches = true;
        for (var i = 0; i < localCount; i++) {
          final piece = candidate.segments[offset + i];
          final value = segments[offset + i];
          if (piece.startsWith(':')) {
            if (value.isEmpty || value == '.' || value == '..') {
              matches = false;
              break;
            }
            found[piece.substring(1)] = value;
          } else if (piece != value) {
            matches = false;
            break;
          }
        }
        if (!matches) continue;
        chain.add(candidate);
        parameters
          ..clear()
          ..addAll(found);
        if (candidate.segments.length == segments.length ||
            descend(candidate.children, candidate.segments.length)) {
          return true;
        }
        chain.removeLast();
        parameters
          ..clear()
          ..addAll(previous);
      }
      return false;
    }

    if (!descend(_roots, 0)) return null;
    final query = _immutableQuery(location.queryParametersAll);
    final matches = <_RouteMatch>[];
    for (final pattern in chain) {
      if (pattern != chain.last &&
          pattern.definition.presentation != NavigationPresentation.page) {
        throw ArgumentError('Only a terminal route may be an overlay.');
      }
      final matched = <String, String>{
        for (final name in pattern.parameters) name: parameters[name]!,
      };
      final prefix = _location(
        pattern.segments.map(
          (segment) => segment.startsWith(':')
              ? matched[segment.substring(1)]!
              : segment,
        ),
        query,
        fragment: pattern == chain.last && location.hasFragment
            ? location.fragment
            : null,
      );
      final state = NativeRouteState(
        location: prefix,
        pathParameters: matched,
        queryParameters: query,
      );
      matches.add((pattern: pattern, state: state));
    }

    return (destination: matches.last.state, matches: matches);
  }

  RouterConfiguration _configurationFor(
    _RouteCandidate candidate, {
    RouterIntent? redirectedFrom,
  }) {
    final matches = candidate.matches;
    if (matches.isEmpty) return _unmatchedConfiguration(candidate.destination);

    final location = candidate.destination.location;
    if (matches.last.pattern.definition.builder == null) {
      throw RouterPolicyException(
        RouterPolicyFailureReason.missingRedirect,
        location,
      );
    }

    return RouterConfiguration(
      location: location,
      hierarchy: [
        for (final (:pattern, :state) in matches)
          if (pattern.definition.builder != null)
            pattern.definition._page(pattern.templateId, state),
      ],
      redirectedFrom: redirectedFrom,
    );
  }

  @override
  Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters = const <String, List<String>>{},
  }) {
    final pattern = _names[name];
    if (pattern == null) {
      throw ArgumentError.value(name, 'name', 'Unknown route');
    }
    if (pathParameters.length != pattern.parameters.length ||
        !pathParameters.keys.toSet().containsAll(pattern.parameters)) {
      throw ArgumentError.value(
        pathParameters,
        'pathParameters',
        'Supply exactly the route parameters',
      );
    }
    for (final value in pathParameters.values) {
      if (value.isEmpty || value == '.' || value == '..') {
        throw ArgumentError.value(value, 'pathParameters');
      }
    }
    final location = _location(
      pattern.segments.map(
        (segment) => segment.startsWith(':')
            ? pathParameters[segment.substring(1)]!
            : segment,
      ),
      queryParameters,
    );
    _matchCandidate(location);
    return location;
  }

  @override
  void didCommit(RouterSnapshot snapshot) {
    _debugLog(
      () =>
          'committed ${_diagnosticLocation(snapshot.committedLocation)} '
          '(revision ${snapshot.revision})',
    );
  }
}

int _compareSpecificity(_RoutePattern a, _RoutePattern b, int offset) {
  final length = a.segments.length < b.segments.length
      ? a.segments.length
      : b.segments.length;
  for (var i = offset; i < length; i++) {
    final aDynamic = a.segments[i].startsWith(':');
    final bDynamic = b.segments[i].startsWith(':');
    if (aDynamic != bDynamic) return aDynamic ? 1 : -1;
  }
  return b.segments.length.compareTo(a.segments.length);
}

typedef _RouteMatch = ({_RoutePattern pattern, NativeRouteState state});
typedef _RouteCandidate = ({
  NativeRouteState destination,
  List<_RouteMatch> matches,
});

final class _RoutePattern {
  _RoutePattern(this.definition, this.segments, this.parameters);

  final NativeRoute<dynamic> definition;
  final List<String> segments;
  final List<String> parameters;
  final children = <_RoutePattern>[];
  String get templateId => '/${segments.join('/')}';
}

Uri _parseLocation(String raw, {bool allowFragment = true}) {
  if (raw.isEmpty ||
      !raw.startsWith('/') ||
      raw.startsWith('//') ||
      RegExp(r'%(?![0-9A-Fa-f]{2})').hasMatch(raw)) {
    throw ArgumentError.value(raw, 'path', 'Expected an absolute path');
  }
  final uri = Uri.parse(raw);
  _validateUri(uri, allowFragment: allowFragment);
  return uri;
}

void _validateUri(Uri uri, {bool allowFragment = true}) {
  if (uri.hasScheme ||
      uri.hasAuthority ||
      (!allowFragment && uri.hasFragment) ||
      !uri.path.startsWith('/') ||
      uri.path.startsWith('//') ||
      RegExp(r'%(?![0-9A-Fa-f]{2})').hasMatch(uri.toString())) {
    throw ArgumentError.value(uri, 'location', 'Unsupported URI');
  }
}

Map<String, List<String>> _immutableQuery(Map<String, List<String>> query) =>
    Map.unmodifiable({
      for (final entry in query.entries)
        entry.key: List<String>.unmodifiable(entry.value),
    });

Uri _location(
  Iterable<String> segments,
  Map<String, List<String>> query, {
  String? fragment,
}) {
  final sorted = {
    for (final key in query.keys.toList()..sort())
      key: List<String>.of(query[key]!),
  };
  final parts = segments.toList();
  return Uri(
    pathSegments: parts.isEmpty ? null : ['', ...parts],
    path: parts.isEmpty ? '/' : null,
    queryParameters: sorted.isEmpty ? null : sorted,
    fragment: fragment,
  );
}

bool _sameMap(Map<String, String> a, Map<String, String> b) =>
    a.length == b.length && a.keys.every((key) => a[key] == b[key]);

bool _sameQuery(Map<String, List<String>> a, Map<String, List<String>> b) =>
    a.length == b.length &&
    a.keys.every((key) {
      final left = a[key]!;
      final right = b[key];
      return right != null &&
          left.length == right.length &&
          List.generate(
            left.length,
            (i) => i,
          ).every((i) => left[i] == right[i]);
    });

int _mapHash(Map<String, String> values) => Object.hashAll([
  for (final key in values.keys.toList()..sort()) Object.hash(key, values[key]),
]);

int _queryHash(Map<String, List<String>> values) => Object.hashAll([
  for (final key in values.keys.toList()..sort())
    Object.hash(key, Object.hashAll(values[key]!)),
]);
