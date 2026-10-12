// ignore_for_file: avoid_print

import 'dart:async';

import 'package:natively/natively.dart';
import 'package:natively/testing.dart';
import 'package:natively_ffi/natively_ffi.dart';

int _zoneErrors = 0;

final router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(
      path: '/',
      builder: (_, _) => const Text('C05 unexpected Home'),
    ),
    NativeRoute(
      path: '/protected',
      guard: (_) async {
        await Future<void>.delayed(Duration.zero);
        throw StateError('C05 asynchronous policy failure');
      },
      builder: (_, _) => const Text('C05 unexpected protected route'),
    ),
  ],
);

void main() {
  runZonedGuarded(() => runApp(NativeApp.router(router: router)), (error, _) {
    _zoneErrors++;
    print('C05_ASYNC_ZONE_ERROR count=$_zoneErrors error=$error');
    final session = activeSessionForTesting;
    final pending = session == null
        ? 'session-unavailable'
        : FfiIngressBridge.fromPlatform(
            session.rootElement.navigationSessionEpoch!,
          ).readInitial();
    print('C05_NATIVE_INITIAL_PENDING $pending');
  });
}
