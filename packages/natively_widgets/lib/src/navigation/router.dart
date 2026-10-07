part of 'navigator.dart';

/// An application location operation. Resolution does not mutate Navigator.
enum RouterIntentKind { push, go, replace }

/// A pre-presentation route policy. Null allows the candidate; a path redirects.
typedef RouteGuard = FutureOr<String?> Function(NativeRouteState state);

enum RouterPolicyFailureReason {
  invalidRedirect,
  unmatchedRedirect,
  redirectCycle,
  redirectLimit,
}

final class RouterPolicyException implements Exception {
  const RouterPolicyException(this.reason, this.location);

  final RouterPolicyFailureReason reason;
  final Uri location;

  @override
  String toString() => 'RouterPolicyException(${reason.name}: $location)';
}

/// Supplies immutable page configuration to an owning [Navigator].
abstract interface class RouterDriver {
  Uri get defaultLocation;

  FutureOr<RouterConfiguration> resolve(
    RouterIntent intent,
    RouterSnapshot snapshot,
  );

  Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const <String, String>{},
    Map<String, List<String>> queryParameters = const <String, List<String>>{},
  });

  void didCommit(RouterSnapshot snapshot);
}

/// A reusable route definition. It does not own a route lifetime or result.
final class NativeRoute<T extends Object?> {
  NativeRoute({
    required this.path,
    required this.builder,
    this.name,
    this.presentation = NavigationPresentation.page,
    this.guard,
    List<NativeRoute<dynamic>> routes = const <NativeRoute<dynamic>>[],
  }) : routes = List.unmodifiable(routes);

  final String path;
  final String? name;
  final NavigationPresentation presentation;
  final RouteGuard? guard;
  final Widget Function(BuildContext context, NativeRouteState state) builder;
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
    builder: (context) => builder(context, state),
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

  final Uri location;
  final Map<String, String> pathParameters;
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

  final Key key;
  final Uri location;
  final Object configuration;
  final NavigationPresentation presentation;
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

final class RouterIntent {
  const RouterIntent(this.kind, this.location);

  final RouterIntentKind kind;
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

final class RouterEntry {
  const RouterEntry(this.key, this.page, this.location);

  final Key key;
  final NavigationPage<dynamic>? page;
  final Uri? location;
}

final class RouterSnapshot {
  RouterSnapshot({
    required this.revision,
    required List<RouterEntry> entries,
    required this.committedLocation,
  }) : entries = List.unmodifiable(entries);

  final int revision;
  final List<RouterEntry> entries;
  final Uri? committedLocation;
}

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

  final Uri location;
  final List<NavigationPage<dynamic>> hierarchy;
  final RouterIntent? redirectedFrom;
}

/// Synchronous built-in path matcher and named-location generator.
final class Router implements RouterDriver {
  Router({
    required List<NativeRoute<dynamic>> routes,
    required String defaultLocation,
    this.refreshListenable,
  }) : routes = List.unmodifiable(routes),
       defaultLocation = _parseLocation(defaultLocation) {
    if (routes.isEmpty) throw ArgumentError('Router requires routes.');
    _compile(routes, null, const []);
    // A default must resolve at construction, before an app is mounted.
    final initial = _match(this.defaultLocation);
    if (initial.hierarchy.first.presentation != NavigationPresentation.page) {
      throw ArgumentError('Default location requires a base page.');
    }
  }

  final List<NativeRoute<dynamic>> routes;
  final Listenable? refreshListenable;

  @override
  final Uri defaultLocation;

  final _roots = <_RoutePattern>[];
  final _names = <String, _RoutePattern>{};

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
    final initial = _matchCandidate(intent.location);
    if (initial.patterns.every((pattern) => pattern.definition.guard == null)) {
      return initial.configuration;
    }
    return _resolvePolicy(intent, initial);
  }

  Future<RouterConfiguration> _resolvePolicy(
    RouterIntent intent,
    ({RouterConfiguration configuration, List<_RoutePattern> patterns}) initial,
  ) async {
    var candidate = initial;
    var redirects = 0;
    final visited = <String>{};

    while (true) {
      final key = [
        candidate.configuration.location.toString(),
        intent.kind.name,
        ...candidate.patterns.map((pattern) => pattern.templateId),
      ].map(Uri.encodeComponent).join('|');
      if (!visited.add(key)) {
        throw RouterPolicyException(
          RouterPolicyFailureReason.redirectCycle,
          candidate.configuration.location,
        );
      }

      String? redirect;
      for (var i = 0; i < candidate.patterns.length; i++) {
        final guard = candidate.patterns[i].definition.guard;
        if (guard == null) continue;
        final state =
            candidate.configuration.hierarchy[i].configuration
                as NativeRouteState;
        redirect = await guard(state);
        if (redirect != null) break;
      }

      if (redirect == null) {
        if (redirects == 0) return candidate.configuration;
        return RouterConfiguration(
          location: candidate.configuration.location,
          hierarchy: candidate.configuration.hierarchy,
          redirectedFrom: RouterIntent(
            intent.kind,
            initial.configuration.location,
          ),
        );
      }

      if (redirects == 16) {
        throw RouterPolicyException(
          RouterPolicyFailureReason.redirectLimit,
          candidate.configuration.location,
        );
      }
      redirects++;

      Uri target;
      try {
        target = _parseLocation(redirect);
      } on ArgumentError {
        throw RouterPolicyException(
          RouterPolicyFailureReason.invalidRedirect,
          candidate.configuration.location,
        );
      } on FormatException {
        throw RouterPolicyException(
          RouterPolicyFailureReason.invalidRedirect,
          candidate.configuration.location,
        );
      }
      try {
        candidate = _matchCandidate(target);
      } on ArgumentError {
        throw RouterPolicyException(
          RouterPolicyFailureReason.unmatchedRedirect,
          target,
        );
      }
    }
  }

  RouterConfiguration _match(Uri location) =>
      _matchCandidate(location).configuration;

  ({RouterConfiguration configuration, List<_RoutePattern> patterns})
  _matchCandidate(Uri location) {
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

    if (!descend(_roots, 0)) {
      throw ArgumentError.value(location, 'location', 'Unmatched route');
    }
    final query = _immutableQuery(location.queryParametersAll);
    final hierarchy = <NavigationPage<dynamic>>[];
    for (final pattern in chain) {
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
      );
      final state = NativeRouteState(
        location: prefix,
        pathParameters: matched,
        queryParameters: query,
      );
      hierarchy.add(_pageFor(pattern, state));
    }
    return (
      configuration: RouterConfiguration(
        location: hierarchy.last.location,
        hierarchy: hierarchy,
      ),
      patterns: List<_RoutePattern>.unmodifiable(chain),
    );
  }

  NavigationPage<dynamic> _pageFor(
    _RoutePattern pattern,
    NativeRouteState state,
  ) => pattern.definition._page(pattern.templateId, state);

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
    _match(location);
    return location;
  }

  @override
  void didCommit(RouterSnapshot snapshot) {}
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

final class _RoutePattern {
  _RoutePattern(this.definition, this.segments, this.parameters);

  final NativeRoute<dynamic> definition;
  final List<String> segments;
  final List<String> parameters;
  final children = <_RoutePattern>[];
  String get templateId => '/${segments.join('/')}';
}

Uri _parseLocation(String raw) {
  if (raw.isEmpty ||
      !raw.startsWith('/') ||
      raw.startsWith('//') ||
      RegExp(r'%(?![0-9A-Fa-f]{2})').hasMatch(raw)) {
    throw ArgumentError.value(raw, 'path', 'Expected an absolute path');
  }
  final uri = Uri.parse(raw);
  _validateUri(uri);
  return uri;
}

void _validateUri(Uri uri) {
  if (uri.hasScheme ||
      uri.hasAuthority ||
      uri.hasFragment ||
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

Uri _location(Iterable<String> segments, Map<String, List<String>> query) {
  final sorted = {
    for (final key in query.keys.toList()..sort())
      key: List<String>.of(query[key]!),
  };
  final parts = segments.toList();
  return Uri(
    pathSegments: parts.isEmpty ? null : ['', ...parts],
    path: parts.isEmpty ? '/' : null,
    queryParameters: sorted.isEmpty ? null : sorted,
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
