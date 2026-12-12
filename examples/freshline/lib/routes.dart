import 'package:natively/natively.dart';

import 'onboarding.dart';
import 'overview.dart';
import 'session.dart';
import 'shipment.dart';
import 'supplier.dart';
import 'ui.dart';

Router createFreshLineRouter(
  WorkspaceAccess access, {
  String defaultLocation = '/',
}) {
  return Router(
    defaultLocation: defaultLocation,
    routes: [
      NativeRoute(
        path: '/',
        guard: (_) => access.session == null ? null : '/workspace',
        builder: (context, state) => const FreshLineLaunch(),
        routes: [
          _signInRoute(access),
          NativeRoute(
            path: 'move',
            builder: (context, state) => const Introduction(Intro.move),
            routes: [
              _signInRoute(access),
              NativeRoute(
                path: 'pay',
                builder: (context, state) => const Introduction(Intro.pay),
                routes: [_signInRoute(access)],
              ),
            ],
          ),
        ],
      ),
      _workspaceRoute(
        access,
        path: '/workspace',
        guard: (_) => access.session == null ? '/sign-in' : null,
        builder: (context, session) => Overview(
          session: session,
          onSignOut: () => access.signOut(context),
        ),
        routes: [
          _workspaceRoute(
            access,
            path: 'supplier',
            builder: (context, session) => SupplierDetail(
              alreadyBooked: session.shipment != null,
            ),
            routes: [
              _workspaceRoute(
                access,
                path: 'review',
                guard: (_) => access.session?.shipment == null
                    ? null
                    : '/workspace/confirmation',
                builder: (context, session) => BookingReview(
                  onConfirm: () {
                    if (session.book()) {
                      Navigator.goPath(context, '/workspace/confirmation');
                    }
                  },
                ),
              ),
              _workspaceRoute(
                access,
                path: 'about',
                builder: (context, session) => const PageFrame(
                  title: supplierName,

                  child: Panel(
                    child: Text(
                      'FreshLine verified producer in Ilaro, Ogun State.\n\n'
                      '128 lots supplied · 4.8 average rating',
                    ),
                  ),
                ),
              ),
            ],
          ),
          _workspaceRoute(
            access,
            path: 'confirmation',
            guard: (_) =>
                access.session?.shipment == null ? '/workspace/supplier' : null,
            builder: (context, session) =>
                ShipmentConfirmation(session: session),
            routes: [
              _workspaceRoute(
                access,
                path: 'tracking',
                builder: (context, session) =>
                    ShipmentTracking(session: session),
              ),
            ],
          ),
          _workspaceRoute(
            access,
            path: 'tracking',
            guard: (_) =>
                access.session?.shipment == null ? '/workspace' : null,
            builder: (context, session) => ShipmentTracking(session: session),
          ),
          _workspaceRoute(
            access,
            path: 'notifications',
            builder: (context, session) =>
                WorkspaceNotifications(session: session),
          ),
          _workspaceRoute<bool>(
            access,
            path: 'payouts',
            builder: (context, session) => WorkspacePayouts(session: session),
          ),
          _workspaceRoute<bool>(
            access,
            path: 'producers',
            builder: (context, session) => const WorkspaceProducers(),
          ),
        ],
      ),
    ],
  );
}

NativeRoute<void> _signInRoute(WorkspaceAccess access) {
  return NativeRoute<void>(
    path: 'sign-in',
    builder: (context, state) => SignIn(
      state.queryParameters['method']?.firstOrNull ?? 'Sign in',
      onChoose: (workspace) => access.signIn(context, workspace),
    ),
  );
}

NativeRoute<T> _workspaceRoute<T extends Object?>(
  WorkspaceAccess access, {
  required String path,
  required Widget Function(BuildContext context, DemoSession session) builder,
  RouteGuard? guard,
  List<NativeRoute<dynamic>> routes = const [],
}) {
  return NativeRoute<T>(
    path: path,
    guard: guard,
    routes: routes,
    builder: (context, state) => WorkspacePage(
      access,
      builder: (session) => builder(context, session),
    ),
  );
}
