import 'dart:async';

import 'package:natively/natively.dart';

/// Application-owned driver used to verify the public RouterDriver boundary.
final class ExternalRouterDriver implements RouterDriver {
  ExternalRouterDriver()
    : _router = Router(
        defaultLocation: '/store/0',
        routes: [
          NativeRoute<void>(
            path: '/store/:storeId',
            builder: (_, state) => Text(
              'External driver Store ${state.pathParameters['storeId']}',
            ),
          ),
        ],
      );

  final Router _router;

  @override
  Uri get defaultLocation => Uri.parse('/external/0');

  @override
  FutureOr<RouterConfiguration> resolve(
    RouterIntent intent,
    RouterSnapshot snapshot,
  ) {
    if (intent.kind != RouterIntentKind.go) {
      throw StateError('External ingress must use RouterIntentKind.go.');
    }
    final location = intent.location;
    if (!location.path.startsWith('/external/')) {
      throw StateError('Expected a canonical external fixture location.');
    }
    final rewritten = location.replace(
      path: location.path.replaceFirst('/external/', '/store/'),
    );
    return _router.resolve(RouterIntent(intent.kind, rewritten), snapshot);
  }

  @override
  Uri locationForName(
    String name, {
    Map<String, String> pathParameters = const {},
    Map<String, List<String>> queryParameters = const {},
  }) => _router.locationForName(
    name,
    pathParameters: pathParameters,
    queryParameters: queryParameters,
  );

  @override
  void didCommit(RouterSnapshot snapshot) => _router.didCommit(snapshot);
}
