import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

void main() {
  final definitions = <NativeRoute<dynamic>>[
    NativeRoute<Object?>(
      path: '/',
      name: 'home',
      builder: (context, state) => const Text('Home'),
    ),
    NativeRoute<Object?>(
      path: '/store/:storeId',
      name: 'store',
      builder: (context, state) => Text(state.pathParameters['storeId']!),
      routes: [
        NativeRoute<String>(
          path: 'product/:productId',
          name: 'product',
          builder: (context, state) => Text(state.pathParameters['productId']!),
        ),
      ],
    ),
  ];

  Router makeRouter([String start = '/']) =>
      Router(routes: definitions, defaultLocation: start);

  RouterConfiguration resolve(Router router, String path) =>
      router.resolve(
            RouterIntent(RouterIntentKind.go, Uri.parse(path)),
            RouterSnapshot(revision: 0, entries: [], committedLocation: null),
          )
          as RouterConfiguration;

  test('explicit root and nested hierarchy have no implicit prefix', () {
    final router = makeRouter();
    expect(resolve(router, '/').hierarchy.length, 1);

    final nested = resolve(router, '/store/42/product/100');
    expect(nested.hierarchy.length, 2);
    expect(nested.hierarchy.first.location.path, '/store/42');
    expect(nested.hierarchy.last.location.path, '/store/42/product/100');
    expect(
      (nested.hierarchy.last.configuration as NativeRouteState).pathParameters,
      {'storeId': '42', 'productId': '100'},
    );
    expect(nested.hierarchy.last, isA<NavigationPage<String>>());
  });

  test('unmatched requests resolve to one page with the requested URI', () {
    final router = makeRouter();
    const path = '/store/42/caf%C3%A9?z=a%20b&b=2&z=c%2Bd#chap%2Fitre';
    final fallback = resolve(router, path);
    final page = fallback.hierarchy.single;
    final state = page.configuration as NativeRouteState;

    expect(fallback.location.toString(), path);
    expect(state.location, fallback.location);
    expect(state.pathParameters, isEmpty);
    expect(state.queryParameters, {
      'z': ['a b', 'c+d'],
      'b': ['2'],
    });
    expect(page.presentation, NavigationPresentation.page);
    expect(
      page.key,
      resolve(router, '/store/42/caf%C3%A9#another').hierarchy.single.key,
    );
    expect(
      () => resolve(router, 'https://example.test/missing'),
      throwsArgumentError,
    );
  });

  test('matched locations keep fragments only on the leaf', () {
    final matched = resolve(
      makeRouter(),
      '/store/42/product/3?z=1&a=2#chap%2Fitre',
    );
    expect(matched.hierarchy.map((page) => page.location.toString()), [
      '/store/42?a=2&z=1',
      '/store/42/product/3?a=2&z=1#chap%2Fitre',
    ]);
  });

  test('nested leading slash retains ancestry and canonical identity', () {
    Router nestedRouter(String childPath) => Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/premium/:tier',
          builder: (_, _) => const Text('Premium'),
          routes: [
            NativeRoute<void>(
              path: childPath,
              name: 'buy',
              presentation: const NavigationPresentation.sheet(),
              builder: (_, _) => const Text('Buy'),
            ),
          ],
        ),
      ],
    );

    final relative = nestedRouter('buy');
    final slashed = nestedRouter('/buy');
    final relativeHierarchy = resolve(relative, '/premium/gold/buy').hierarchy;
    final slashedHierarchy = resolve(slashed, '/premium/gold/buy').hierarchy;

    expect(
      slashedHierarchy.map((page) => page.location),
      relativeHierarchy.map((page) => page.location),
    );
    expect(
      slashedHierarchy.map((page) => page.key),
      relativeHierarchy.map((page) => page.key),
    );
    expect(
      slashed.locationForName('buy', pathParameters: {'tier': 'gold'}),
      Uri.parse('/premium/gold/buy'),
    );
    expect(
      (slashedHierarchy.last.configuration as NativeRouteState).pathParameters,
      {'tier': 'gold'},
    );

    expect(
      () => Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(
            path: '/',
            builder: (_, _) => const Text('Home'),
            routes: [
              NativeRoute<void>(
                path: 'buy',
                builder: (_, _) => const Text('A'),
              ),
              NativeRoute<void>(
                path: '/buy',
                builder: (_, _) => const Text('B'),
              ),
            ],
          ),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('route presentation defaults to page and uses the existing model', () {
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(
          path: '/',
          builder: (_, _) => const Text('Home'),
          routes: [
            NativeRoute<void>(
              path: 'page',
              presentation: NavigationPresentation.page,
              builder: (_, _) => const Text('Page'),
            ),
            NativeRoute<void>(
              path: 'modal',
              presentation: NavigationPresentation.modal,
              builder: (_, _) => const Text('Modal'),
            ),
            NativeRoute<void>(
              path: 'sheet',
              presentation: const NavigationPresentation.sheet(),
              builder: (_, _) => const Text('Sheet'),
            ),
          ],
        ),
      ],
    );

    expect(
      resolve(router, '/').hierarchy.single.presentation,
      NavigationPresentation.page,
    );
    expect(
      resolve(router, '/page').hierarchy.last.presentation,
      NavigationPresentation.page,
    );
    expect(
      resolve(router, '/modal').hierarchy.last.presentation,
      NavigationPresentation.modal,
    );
    expect(
      resolve(router, '/sheet').hierarchy.last.presentation,
      const NavigationPresentation.sheet(),
    );
    expect(
      resolve(router, '/sheet').hierarchy.first.presentation,
      NavigationPresentation.page,
    );
  });

  test('overlay cannot be a default base or a parent presenter', () {
    expect(
      () => Router(
        defaultLocation: '/login',
        routes: [
          NativeRoute<void>(
            path: '/login',
            presentation: NavigationPresentation.modal,
            builder: (_, _) => const Text('Login'),
          ),
        ],
      ),
      throwsArgumentError,
    );

    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/login',
          presentation: NavigationPresentation.modal,
          builder: (_, _) => const Text('Login'),
          routes: [
            NativeRoute<void>(
              path: 'help',
              builder: (_, _) => const Text('Help'),
            ),
          ],
        ),
      ],
    );
    expect(() => resolve(router, '/login/help'), throwsArgumentError);
  });

  test('repeated and encoded values survive matching and named generation', () {
    final router = makeRouter();
    final location = router.locationForName(
      'product',
      pathParameters: {'storeId': '42', 'productId': 'a/b'},
      queryParameters: {
        'tag': ['sale', 'new'],
        'empty': [''],
      },
    );
    expect(location.pathSegments, ['store', '42', 'product', 'a/b']);
    expect(location.toString(), contains('a%2Fb'));
    final state =
        resolve(router, location.toString()).hierarchy.last.configuration
            as NativeRouteState;
    expect(state.queryParameters['tag'], ['sale', 'new']);
    expect(state.queryParameters['empty'], ['']);
    expect(state.queryParameters.containsKey('missing'), false);
  });

  test('query-only change preserves keys but changes immutable match', () {
    final router = makeRouter();
    final first = resolve(router, '/store/42/product/100?tag=a').hierarchy;
    final second = resolve(router, '/store/42/product/100?tag=b').hierarchy;
    expect(first.map((page) => page.key), second.map((page) => page.key));
    expect(first.last.configuration, isNot(second.last.configuration));
    expect(first.first.location.queryParameters['tag'], 'a');
    expect(second.first.location.queryParameters['tag'], 'b');
  });

  test('definition and location errors fail before a transaction', () {
    expect(() => makeRouter('/missing'), throwsArgumentError);
    expect(() => makeRouter('/store/%Q0'), throwsArgumentError);
    expect(() => makeRouter('store/42'), throwsArgumentError);
    expect(() => makeRouter('/store/42#fragment'), throwsArgumentError);
    final router = makeRouter();
    expect(
      () =>
          router.locationForName('product', pathParameters: {'storeId': '42'}),
      throwsArgumentError,
    );
    expect(
      () => router.locationForName(
        'product',
        pathParameters: {'storeId': '42', 'productId': '1', 'extra': '2'},
      ),
      throwsArgumentError,
    );
    expect(
      () => Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<Object?>(
            path: '/',
            builder: (context, state) => const Text('A'),
            routes: [
              NativeRoute<Object?>(
                path: 'x/:id',
                builder: (context, state) => const Text('B'),
                routes: [
                  NativeRoute<Object?>(
                    path: ':id',
                    builder: (context, state) => const Text('C'),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      throwsArgumentError,
    );
  });

  test(
    'static route wins over dynamic route regardless of declaration order',
    () {
      final router = Router(
        defaultLocation: '/store/new',
        routes: [
          NativeRoute<Object?>(
            path: '/store/:storeId',
            builder: (context, state) => const Text('dynamic'),
          ),
          NativeRoute<Object?>(
            path: '/store/new',
            builder: (context, state) => const Text('static'),
          ),
        ],
      );

      expect(
        resolve(router, '/store/new').hierarchy.single.key,
        isNot(resolve(router, '/store/42').hierarchy.single.key),
      );
      expect(
        (resolve(router, '/store/new').hierarchy.single.configuration
                as NativeRouteState)
            .pathParameters,
        isEmpty,
      );
    },
  );
}
