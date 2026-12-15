import 'dart:async';

import 'package:natively_widgets/natively_widgets.dart';
import 'package:test/test.dart';

RouterSnapshot get _empty =>
    RouterSnapshot(revision: 0, entries: [], committedLocation: null);

Future<RouterConfiguration> _resolve(Router router, String location) async =>
    router.resolve(
      RouterIntent(RouterIntentKind.go, Uri.parse(location)),
      _empty,
    );

void main() {
  test(
    'builderless auth redirects and its children provide one page',
    () async {
      final visited = <Uri>[];
      final router = Router(
        defaultLocation: '/auth',
        routes: [
          NativeRoute<void>(
            path: '/auth',
            name: 'auth',
            guard: (state) {
              visited.add(state.location);
              return state.location.path == '/auth' ? '/auth/signin' : null;
            },
            routes: [
              NativeRoute<void>(
                path: '/signin',
                builder: (_, _) => const Text('Sign in'),
              ),

              NativeRoute<void>(
                path: '/google/signin',
                builder: (_, _) => const Text('Google sign in'),
              ),
            ],
          ),
        ],
      );

      expect(router.locationForName('auth'), Uri.parse('/auth'));
      expect(visited, isEmpty);

      final redirected = await _resolve(router, '/auth');
      expect(redirected.location.path, '/auth/signin');
      expect(redirected.hierarchy.single.location, redirected.location);
      expect(redirected.redirectedFrom?.location.path, '/auth');
      expect(visited.map((uri) => uri.path), ['/auth', '/auth/signin']);

      for (final path in ['/auth/signin', '/auth/google/signin']) {
        visited.clear();
        final direct = await _resolve(router, path);
        expect(direct.location.path, path);
        expect(direct.hierarchy.single.location, direct.location);
        expect(direct.redirectedFrom, isNull);
        expect(visited, [Uri.parse(path)]);
      }
    },
  );

  test('builderless guard receives captures and the complete URI', () async {
    const path = '/teams/green/members/a%2Fb?tag=local&tag=fresh#details';
    final seen = <NativeRouteState>[];
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),

        NativeRoute<void>(
          path: '/teams/:team',
          guard: (state) async {
            seen.add(state);
            return null;
          },
          routes: [
            NativeRoute<void>(
              path: 'members/:member',
              builder: (_, _) => const Text('Member'),
            ),
          ],
        ),
      ],
    );

    final resolution = await _resolve(router, path);
    final state = seen.single;
    expect(state.location, Uri.parse(path));
    expect(state.pathParameters, {'team': 'green', 'member': 'a/b'});
    expect(state.queryParameters, {
      'tag': ['local', 'fresh'],
    });
    expect(resolution.hierarchy.single.configuration, state);
  });

  test(
    'a builderless declaration requires a guard and default presentation',
    () {
      expect(() => NativeRoute<void>(path: '/auth'), throwsArgumentError);
      expect(
        () => NativeRoute<void>(
          path: '/auth',
          guard: (_) => '/signin',
          presentation: const NavigationPresentation.sheet(),
        ),
        throwsArgumentError,
      );
    },
  );

  test('a terminal builderless match must redirect', () async {
    final router = Router(
      defaultLocation: '/auth',
      routes: [NativeRoute<void>(path: '/auth', guard: (_) => null)],
    );

    await expectLater(
      _resolve(router, '/auth'),
      throwsA(
        isA<RouterPolicyException>()
            .having(
              (error) => error.reason,
              'reason',
              RouterPolicyFailureReason.missingRedirect,
            )
            .having((error) => error.location.path, 'path', '/auth'),
      ),
    );
  });

  test('an unmatched request passes only the Router-wide guard', () async {
    const path = '/account/unknown?z=a%20b&a=2&z=c%2Bd#chap%2Fitre';
    final seen = <NativeRouteState>[];
    var signedIn = false;
    final router = Router(
      defaultLocation: '/',
      guard: (state) async {
        seen.add(state);
        return !signedIn && state.location.path.startsWith('/account/')
            ? '/login'
            : null;
      },
      errorBuilder: (_, _) => throw StateError('Only mount calls the builder'),
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/account',
          guard: (_) => throw StateError('Partly matched guard ran'),
          builder: (_, _) => const Text('Account'),
        ),

        NativeRoute<void>(
          path: '/login',
          builder: (_, _) => const Text('Login'),
        ),
      ],
    );

    final redirected = await _resolve(router, path);
    expect(redirected.location.path, '/login');
    expect(redirected.redirectedFrom!.location.toString(), path);
    expect(seen.first.location.toString(), path);
    expect(seen.first.pathParameters, isEmpty);
    expect(seen.first.queryParameters['z'], ['a b', 'c+d']);

    signedIn = true;
    final fallback = await _resolve(router, path);
    expect(fallback.location.toString(), path);
    expect(fallback.hierarchy, hasLength(1));
    expect(seen, hasLength(3));
  });

  test('unguarded route resolves synchronously', () {
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
      ],
    );

    expect(
      router.resolve(RouterIntent(RouterIntentKind.go, Uri.parse('/')), _empty),
      isA<RouterConfiguration>(),
    );
  });

  test('router policy sees the full match before each route chain', () async {
    final visited = <String>[];
    final states = <NativeRouteState>[];
    final router = Router(
      defaultLocation: '/orders/featured',
      guard: (state) async {
        visited.add('router ${state.location.path}');
        states.add(state);
        return switch (state.location.path) {
          '/orders/featured' => '/shops/first/orders/42?tag=one&tag=two',
          '/renew' => '/sign-in',
          _ => null,
        };
      },
      routes: [
        NativeRoute<void>(
          path: '/orders/featured',
          guard: (_) => throw StateError('A redirect skips route guards'),
          builder: (_, _) => const Text('Featured'),
        ),
        NativeRoute<void>(
          path: '/shops/:shop',
          guard: (state) {
            visited.add('parent ${state.location.path}');
            return null;
          },
          builder: (_, _) => const Text('Shop'),
          routes: [
            NativeRoute<void>(
              path: 'orders/:order',
              name: 'order',
              guard: (state) {
                visited.add('leaf ${state.location.path}');
                return '/renew';
              },
              builder: (_, _) => const Text('Order'),
            ),
          ],
        ),
        NativeRoute<void>(
          path: '/renew',
          guard: (_) => throw StateError('A redirect skips route guards'),
          builder: (_, _) => const Text('Renew'),
        ),
        NativeRoute<void>(
          path: '/sign-in',
          guard: (state) {
            visited.add('leaf ${state.location.path}');
            return null;
          },
          builder: (_, _) => const Text('Sign in'),
        ),
      ],
    );

    expect(
      router.locationForName(
        'order',
        pathParameters: {'shop': 'first', 'order': '42'},
      ),
      Uri.parse('/shops/first/orders/42'),
    );
    expect(visited, isEmpty);

    final result = await _resolve(router, '/orders/featured');
    expect(visited, [
      'router /orders/featured',
      'router /shops/first/orders/42',
      'parent /shops/first',
      'leaf /shops/first/orders/42',
      'router /renew',
      'router /sign-in',
      'leaf /sign-in',
    ]);
    expect(states[1].pathParameters, {'shop': 'first', 'order': '42'});
    expect(states[1].queryParameters, {
      'tag': ['one', 'two'],
    });
    expect(result.location, Uri.parse('/sign-in'));
    expect(result.redirectedFrom?.location, Uri.parse('/orders/featured'));
  });

  test('sync and async null guards allow the same candidate', () async {
    final visited = <String>[];
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/account',
          guard: (_) {
            visited.add('parent');
            return null;
          },
          builder: (_, _) => const Text('Account'),
          routes: [
            NativeRoute<void>(
              path: 'details',
              guard: (_) async {
                visited.add('child');
                return null;
              },
              builder: (_, _) => const Text('Details'),
            ),
          ],
        ),
      ],
    );

    final resolved = await _resolve(router, '/account/details');
    expect(visited, ['parent', 'child']);
    expect(resolved.location.path, '/account/details');
    expect(resolved.redirectedFrom, isNull);
  });

  test(
    'policy admits page, modal and sheet under a valid page presenter',
    () async {
      for (final presentation in [
        NavigationPresentation.page,
        NavigationPresentation.modal,
        const NavigationPresentation.sheet(),
      ]) {
        final visited = <String>[];
        final router = Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            NativeRoute<void>(
              path: '/base',
              builder: (_, _) => const Text('Base'),
              routes: [
                NativeRoute<void>(
                  path: 'detail',
                  presentation: presentation,
                  guard: (state) {
                    visited.add(state.location.path);
                    return null;
                  },
                  builder: (_, _) => const Text('Detail'),
                ),
              ],
            ),
          ],
        );

        final resolved = await _resolve(router, '/base/detail');
        expect(visited, ['/base/detail']);
        expect(
          resolved.hierarchy.first.presentation,
          NavigationPresentation.page,
        );
        expect(resolved.hierarchy.last.presentation, presentation);
      }
    },
  );

  test('child-only guard does not require a parent guard', () async {
    final visited = <String>[];
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/account',
          builder: (_, _) => const Text('Account'),
          routes: [
            NativeRoute<void>(
              path: 'details',
              guard: (_) {
                visited.add('child');
                return '/login';
              },
              builder: (_, _) => const Text('Details'),
            ),
          ],
        ),
        NativeRoute<void>(
          path: '/login',
          builder: (_, _) => const Text('Login'),
        ),
      ],
    );

    final resolved = await _resolve(router, '/account/details');
    expect(visited, ['child']);
    expect(resolved.location.path, '/login');
  });

  test(
    'nested sheet waits for its parent guard and retains its hierarchy',
    () async {
      final decision = Completer<String?>();
      final router = Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
          NativeRoute<void>(
            path: '/premium',
            guard: (_) => decision.future,
            builder: (_, _) => const Text('Premium'),
            routes: [
              NativeRoute<void>(
                path: '/buy',
                presentation: const NavigationPresentation.sheet(),
                builder: (_, _) => const Text('Buy'),
              ),
            ],
          ),
        ],
      );

      var completed = false;
      final result = _resolve(router, '/premium/buy');
      unawaited(result.then((_) => completed = true));
      await Future<void>.delayed(Duration.zero);
      expect(completed, isFalse);

      decision.complete(null);
      final configuration = await result;
      expect(configuration.hierarchy.map((page) => page.location.path), [
        '/premium',
        '/premium/buy',
      ]);
      expect(configuration.hierarchy.map((page) => page.presentation), [
        NavigationPresentation.page,
        const NavigationPresentation.sheet(),
      ]);
    },
  );

  test('parent redirect excludes its nested sheet', () async {
    final decision = Completer<String?>();
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/premium',
          guard: (_) => decision.future,
          builder: (_, _) => const Text('Premium'),
          routes: [
            NativeRoute<void>(
              path: '/buy',
              presentation: const NavigationPresentation.sheet(),
              builder: (_, _) => const Text('Buy'),
            ),
          ],
        ),
        NativeRoute<void>(
          path: '/login',
          builder: (_, _) => const Text('Login'),
        ),
      ],
    );

    final result = _resolve(router, '/premium/buy');
    decision.complete('/login');
    final configuration = await result;
    expect(configuration.location.path, '/login');
    expect(configuration.hierarchy.map((page) => page.location.path), [
      '/login',
    ]);
  });

  test(
    'parent and child guards run root to leaf, redirect rematches root',
    () async {
      final visited = <String>[];
      final router = Router(
        defaultLocation: '/',
        routes: [
          NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
          NativeRoute<void>(
            path: '/account',
            guard: (state) {
              visited.add('account');
              return null;
            },
            builder: (_, _) => const Text('Account'),
            routes: [
              NativeRoute<void>(
                path: 'settings',
                guard: (state) async {
                  visited.add('settings');
                  return '/auth/login';
                },
                builder: (_, _) => const Text('Settings'),
              ),
            ],
          ),
          NativeRoute<void>(
            path: '/auth',
            guard: (state) {
              visited.add('auth');
              return null;
            },
            builder: (_, _) => const Text('Auth'),
            routes: [
              NativeRoute<void>(
                path: 'login',
                guard: (state) {
                  visited.add('login');
                  return null;
                },
                builder: (_, _) => const Text('Login'),
              ),
            ],
          ),
        ],
      );

      final result = await _resolve(router, '/account/settings');
      expect(visited, ['account', 'settings', 'auth', 'login']);
      expect(result.location.path, '/auth/login');
      expect(result.hierarchy.map((page) => page.location.path), [
        '/auth',
        '/auth/login',
      ]);
      expect(result.redirectedFrom?.location.path, '/account/settings');
      expect(result.redirectedFrom?.kind, RouterIntentKind.go);
    },
  );

  test('parent redirect skips child and unrelated sibling guards', () async {
    final visited = <String>[];
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/private',
          guard: (_) {
            visited.add('parent');
            return '/login';
          },
          builder: (_, _) => const Text('Private'),
          routes: [
            NativeRoute<void>(
              path: 'detail',
              guard: (_) {
                visited.add('child');
                return null;
              },
              builder: (_, _) => const Text('Detail'),
            ),
          ],
        ),
        NativeRoute<void>(
          path: '/sibling',
          guard: (_) {
            visited.add('sibling');
            return null;
          },
          builder: (_, _) => const Text('Sibling'),
        ),
        NativeRoute<void>(
          path: '/login',
          guard: (_) {
            visited.add('login');
            return null;
          },
          builder: (_, _) => const Text('Login'),
        ),
      ],
    );

    final resolved = await _resolve(router, '/private/detail');
    expect(visited, ['parent', 'login']);
    expect(resolved.location.path, '/login');
    expect(resolved.redirectedFrom?.location.path, '/private/detail');
  });

  test('async redirects retain repeated query values in their order', () async {
    final visited = <String>[];
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/start',
          guard: (_) async => '/middle?tag=one&tag=two',
          builder: (_, _) => const Text('Start'),
        ),
        NativeRoute<void>(
          path: '/middle',
          guard: (state) {
            visited.add(state.queryParameters['tag']!.join(','));
            return '/end?tag=one&tag=two';
          },
          builder: (_, _) => const Text('Middle'),
        ),
        NativeRoute<void>(
          path: '/end',
          guard: (state) {
            visited.add(state.queryParameters['tag']!.join(','));
            return null;
          },
          builder: (_, _) => const Text('End'),
        ),
      ],
    );

    final resolved = await _resolve(router, '/start');
    expect(visited, ['one,two', 'one,two']);
    expect(resolved.location.queryParametersAll['tag'], ['one', 'two']);
    expect(resolved.redirectedFrom?.location.path, '/start');
  });

  test('guard failures preserve their original error and stack', () async {
    final failure = StateError('policy failed');
    final origin = StackTrace.current;
    final router = Router(
      defaultLocation: '/',
      guard: (_) => Error.throwWithStackTrace(failure, origin),
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/protected',
          builder: (_, _) => const Text('Protected'),
        ),
      ],
    );

    final result = router.resolve(
      RouterIntent(RouterIntentKind.go, Uri.parse('/protected')),
      _empty,
    );
    expect(result, isA<Future<RouterConfiguration>>());
    try {
      await result;
      fail('Policy unexpectedly allowed the request.');
    } catch (error, stack) {
      expect(error, same(failure));
      expect(stack.toString(), origin.toString());
    }
  });

  test('canonical query permutations detect a redirect cycle', () async {
    final router = Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/loop',
          guard: (state) => '/loop?b=2&a=1',
          builder: (_, _) => const Text('Loop'),
        ),
      ],
    );

    await expectLater(
      _resolve(router, '/loop?a=1&b=2'),
      throwsA(
        isA<RouterPolicyException>().having(
          (error) => error.reason,
          'reason',
          RouterPolicyFailureReason.redirectCycle,
        ),
      ),
    );
  });

  test(
    'self, two-route, and longer redirect cycles fail independently',
    () async {
      for (final chain in <List<String>>[
        ['/a', '/a'],
        ['/a', '/b', '/a'],
        ['/a', '/b', '/c', '/a'],
      ]) {
        final redirects = <String, String>{
          for (var i = 0; i < chain.length - 1; i++) chain[i]: chain[i + 1],
        };
        final router = Router(
          defaultLocation: '/',
          routes: [
            NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
            for (final path in redirects.keys)
              NativeRoute<void>(
                path: path,
                guard: (_) => redirects[path],
                builder: (_, _) => const Text('Redirecting'),
              ),
          ],
        );

        await expectLater(
          _resolve(router, '/a'),
          throwsA(
            isA<RouterPolicyException>().having(
              (error) => error.reason,
              'reason',
              RouterPolicyFailureReason.redirectCycle,
            ),
          ),
          reason: chain.join(' -> '),
        );
      }
    },
  );

  test('router and route redirects share the redirect limit', () async {
    final router = Router(
      defaultLocation: '/',
      guard: (state) {
        final step = int.parse(state.queryParameters['n']!.single);
        return step.isEven ? '/loop?n=${step + 1}' : null;
      },
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/loop',
          guard: (state) {
            final next = int.parse(state.queryParameters['n']!.single) + 1;
            return '/loop?n=$next';
          },
          builder: (_, _) => const Text('Loop'),
        ),
      ],
    );

    await expectLater(
      _resolve(router, '/loop?n=0'),
      throwsA(
        isA<RouterPolicyException>().having(
          (error) => error.reason,
          'reason',
          RouterPolicyFailureReason.redirectLimit,
        ),
      ),
    );
  });

  test('malformed and unmatched redirect have distinct reasons', () async {
    Router withRedirect(String target) => Router(
      defaultLocation: '/',
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const Text('Home')),
        NativeRoute<void>(
          path: '/protected',
          guard: (_) => target,
          builder: (_, _) => const Text('Protected'),
        ),
      ],
    );

    await expectLater(
      _resolve(withRedirect('relative'), '/protected'),
      throwsA(
        isA<RouterPolicyException>().having(
          (error) => error.reason,
          'reason',
          RouterPolicyFailureReason.invalidRedirect,
        ),
      ),
    );
    await expectLater(
      _resolve(withRedirect('/missing'), '/protected'),
      throwsA(
        isA<RouterPolicyException>().having(
          (error) => error.reason,
          'reason',
          RouterPolicyFailureReason.unmatchedRedirect,
        ),
      ),
    );
  });
}
