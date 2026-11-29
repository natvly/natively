import 'dart:async';

import 'package:natively_framework/natively_framework.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/src/navigation/activity.dart';
import 'package:test/test.dart';

final _empty = RouterSnapshot(
  revision: 0,
  entries: [],
  committedLocation: null,
);

void main() {
  test('a throwing console sink cannot change resolution', () async {
    await runZoned(
      () async {
        final router = Router(
          debugLogDiagnostics: true,
          defaultLocation: '/',
          routes: [
            NativeRoute(
              path: '/',
              guard: (_) async => null,
              builder: (_, _) => const Text('Home'),
            ),
          ],
        );
        final configuration = await router.resolve(
          RouterIntent(.replace, Uri.parse('/')),
          _empty,
        );
        expect(configuration.location.path, '/');
        router.didCommit(_empty);
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, _) => throw StateError('sink failed'),
      ),
    );
  });

  test('guard exception is unchanged and summarized exactly once', () async {
    final output = <String>[];
    final failure = StateError('sensitive application data');
    await runZoned(
      () async {
        final router = Router(
          debugLogDiagnostics: true,
          defaultLocation: '/',
          routes: [
            NativeRoute(
              path: '/',
              guard: (_) async => throw failure,
              builder: (_, _) => const Text('Home'),
            ),
          ],
        );
        await expectLater(
          router.resolve(RouterIntent(.go, Uri.parse('/')), _empty),
          throwsA(same(failure)),
        );
        expect(
          output.where((line) => line.contains('resolution failed')),
          hasLength(1),
        );
        expect(output.join(), isNot(contains('sensitive application data')));
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => output.add(line),
      ),
    );
  });

  test('mount scopes, shell inheritance and retained rebuild stay distinct', () {
    final output = <String>[];
    runZoned(
      () {
        final routes = [
          NativeRoute(path: '/', builder: (_, _) => const Text('Home')),
        ];
        final parent = Router(
          routes: routes,
          defaultLocation: '/',
          debugLogDiagnostics: true,
        );
        final root = NativeControlRoot(
          navigationSessionEpoch: 1,

          child: Navigator(
            router: parent,
            onGenerateInitialRoutes: (_, _) => [],
          ),
        ).createElement()..mount(null, null);
        late Element scope;
        void findScope(Element element) {
          if (element.widget.runtimeType.toString() == '_NavigatorScope') {
            scope = element;
            return;
          }
          element.visitChildren(findScope);
        }

        findScope(root);
        final configurations = output
            .where((line) => line.contains('configuration\n'))
            .length;
        expect(output, contains(contains('scope: root Navigator')));

        final childRouter = Router(routes: routes, defaultLocation: '/');
        const branchKey = ValueKey('branch');
        final branch = NavigationBranchActivity(
          navigatorKey: branchKey,
          onReady: () {},
          onFailure: () => false,

          child: Navigator(
            key: branchKey,
            router: childRouter,
            onGenerateInitialRoutes: (_, _) => [],
          ),
        ).createElement()..mount(scope, null);
        expect(output, contains(contains('scope: shell branch of Router #')));
        expect(
          output.where((line) => line.contains('configuration\n')).length,
          configurations + 1,
        );
        final ids = output
            .where((line) => line.contains('configuration\n'))
            .map((line) => RegExp(r'Router #(\d+)').firstMatch(line)!.group(1))
            .toList();
        expect(ids.toSet(), hasLength(2));
        expect(
          output,
          contains(
            '[Natively.Router] Router #${ids.last} scope: shell branch of Router #${ids.first}',
          ),
        );
        final count = output.length;
        branch.update(branch.widget as NavigationBranchActivity);
        expect(output.length, count);

        final ordinary = Navigator(
          router: Router(routes: routes, defaultLocation: '/'),
          onGenerateInitialRoutes: (_, _) => [],
        ).createElement()..mount(scope, null);
        expect(output.length, count);
        ordinary.update(
          Navigator(
            router: Router(
              routes: routes,
              defaultLocation: '/',
              debugLogDiagnostics: true,
            ),
            onGenerateInitialRoutes: (_, _) => [],
          ),
        );
        expect(
          output,
          contains(contains('scope: nested Navigator of Router #')),
        );
        ordinary.deactivate();
        ordinary.unmount();
        branch.deactivate();
        branch.unmount();
        root.deactivate();
        root.unmount();
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => output.add(line),
      ),
    );
  });

  test('compiled tree preserves declarations, parentage, types and names', () {
    final output = <String>[];
    var builds = 0;
    var guards = 0;
    runZoned(
      () {
        Router(
          debugLogDiagnostics: true,
          defaultLocation: '/team/private?token=secret',
          routes: [
            NativeRoute(
              path: '/team/:teamId',
              name: 'team',
              builder: (_, _) {
                builds++;
                return const Text('Team');
              },
              guard: (_) {
                guards++;
                return null;
              },
              routes: [
                NativeRoute(
                  path: '/member/:memberId',
                  name: 'member',
                  builder: (_, _) => const Text('Member'),
                ),
                NativeRoute(
                  path: 'invite',
                  presentation: const .sheet(),
                  builder: (_, _) => const Text('Invite'),
                ),
              ],
            ),
            NativeRoute(
              path: '/team/new',
              presentation: .modal,
              builder: (_, _) => const Text('New'),
            ),
          ],
        );
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => output.add(line),
      ),
    );
    expect(builds, 0);
    expect(guards, 0);
    expect(output, hasLength(1));
    expect(
      output.single.replaceFirst(RegExp(r'Router #\d+'), 'Router #N'),
      '''[Natively.Router] Router #N configuration
Default location: /team/:teamId (template; values omitted)
Full paths for routes:
├── /team/:teamId [page]
│   ├── /team/:teamId/member/:memberId [page]
│   └── /team/:teamId/invite [sheet]
└── /team/new [modal]
Names → full paths:
  team → /team/:teamId
  member → /team/:teamId/member/:memberId''',
    );
    expect(output.single, isNot(contains('secret')));
    expect(output.single, isNot(contains('private')));
  });

  test('disabled router stays quiet beside enabled router', () {
    final output = <String>[];
    runZoned(
      () {
        final routes = [
          NativeRoute(path: '/', builder: (_, _) => const Text('Home')),
        ];
        final enabled = Router(
          routes: routes,
          defaultLocation: '/',
          debugLogDiagnostics: true,
        );
        final disabled = Router(routes: routes, defaultLocation: '/');
        expect(disabled.debugLogDiagnostics, isFalse);
        disabled.resolve(RouterIntent(.go, Uri.parse('/')), _empty);
        disabled.didCommit(_empty);
        expect(output, hasLength(1));
        enabled.resolve(
          RouterIntent(.push, Uri.parse('/?secret=value')),
          _empty,
        );
        expect(output, hasLength(2));
        expect(output.last, contains('push matched /'));
        expect(output.last, isNot(contains('committed')));
        expect(output.join(), isNot(contains('secret')));
        enabled.didCommit(
          RouterSnapshot(
            revision: 1,
            entries: [],
            committedLocation: Uri.parse('/?secret=value'),
          ),
        );
        expect(output.last, contains('committed / (revision 1)'));
      },
      zoneSpecification: ZoneSpecification(
        print: (_, _, _, line) => output.add(line),
      ),
    );
  });

  test(
    'redirect and failure summaries preserve policy results and privacy',
    () async {
      final output = <String>[];
      await runZoned(
        () async {
          final router = Router(
            debugLogDiagnostics: true,
            defaultLocation: '/',
            routes: [
              NativeRoute(path: '/', builder: (_, _) => const Text('Home')),
              NativeRoute(
                path: '/private/:id',
                guard: (_) => '/?token=hidden',
                builder: (_, _) => const Text('Private'),
              ),
            ],
          );
          final result = await router.resolve(
            RouterIntent(.go, Uri.parse('/private/secret')),
            _empty,
          );
          expect(result.location, Uri.parse('/?token=hidden'));
          expect(result.redirectedFrom?.location, Uri.parse('/private/secret'));
          expect(output.join('\n'), contains('redirect /private/:id → /'));
          final fallback = await router.resolve(
            RouterIntent(.go, Uri.parse('/missing?token=secret#hidden')),
            _empty,
          );
          expect(fallback.location.path, '/missing');
          expect(output.last, contains('unmatched location (values omitted)'));
          expect(output.join(), isNot(contains('hidden')));
          expect(output.join(), isNot(contains('secret')));
          expect(output.join(), isNot(contains('committed')));
        },
        zoneSpecification: ZoneSpecification(
          print: (_, _, _, line) => output.add(line),
        ),
      );
    },
  );
}
