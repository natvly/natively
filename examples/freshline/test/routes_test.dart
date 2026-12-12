import 'package:freshline/routes.dart';
import 'package:freshline/session.dart';
import 'package:natively/natively.dart';
import 'package:test/test.dart';

const privatePaths = [
  '/workspace',
  '/workspace/supplier',
  '/workspace/supplier/review',
  '/workspace/supplier/about',
  '/workspace/confirmation',
  '/workspace/confirmation/tracking',
  '/workspace/tracking',
  '/workspace/notifications',
  '/workspace/payouts',
  '/workspace/producers',
];

Future<RouterConfiguration> open(Router router, String path) async {
  return router.resolve(
    RouterIntent(RouterIntentKind.go, Uri.parse(path)),
    RouterSnapshot(revision: 0, entries: [], committedLocation: null),
  );
}

List<String> stack(RouterConfiguration result) =>
    result.hierarchy.map((page) => page.location.path).toList();

void main() {
  test('every direct private open is resolved to public sign-in', () async {
    final router = createFreshLineRouter(WorkspaceAccess());

    for (final path in privatePaths) {
      expect(stack(await open(router, path)), ['/', '/sign-in'], reason: path);
    }
  });

  test('authenticated stacks contain only workspace routes', () async {
    final session = DemoSession(Workspace.activeBusiness);
    final router = createFreshLineRouter(WorkspaceAccess(session));
    addTearDown(session.dispose);

    expect(stack(await open(router, '/workspace')), ['/workspace']);
    expect(
      stack(await open(router, '/move/pay/sign-in')),
      ['/workspace'],
    );
    expect(stack(await open(router, '/workspace/supplier/review')), [
      '/workspace',
      '/workspace/supplier',
      '/workspace/supplier/review',
    ]);
  });

  test('confirmation and tracking require a booked shipment', () async {
    final session = DemoSession(Workspace.newBusiness);
    final router = createFreshLineRouter(WorkspaceAccess(session));
    addTearDown(session.dispose);

    expect(stack(await open(router, '/workspace/confirmation/tracking')), [
      '/workspace',
      '/workspace/supplier',
    ]);
    expect(stack(await open(router, '/workspace/tracking')), ['/workspace']);

    expect(session.book(), isTrue);
    expect(session.book(), isFalse);
    expect(stack(await open(router, '/workspace/confirmation/tracking')), [
      '/workspace',
      '/workspace/confirmation',
      '/workspace/confirmation/tracking',
    ]);
    expect(stack(await open(router, '/workspace/supplier/review')), [
      '/workspace',
      '/workspace/confirmation',
    ]);
  });
}
