import 'dart:io';

import 'package:natively/natively.dart';
import 'package:test/test.dart';

class _Session extends ChangeNotifier {
  bool signedIn = false;

  void signIn() {
    signedIn = true;
    notifyListeners();
  }
}

void main() {
  test('public Router.guard uses RouteGuard', () {
    final session = _Session();
    addTearDown(session.dispose);
    var notifications = 0;
    session.addListener(() => notifications++);

    String? guard(NativeRouteState _) => null;
    final router = Router(
      defaultLocation: '/',
      guard: guard,
      refreshListenable: session,
      routes: [
        NativeRoute<void>(path: '/', builder: (_, _) => const SizedBox()),
      ],
    );

    session.signIn();
    final RouteGuard? configuredGuard = router.guard;
    expect(configuredGuard, same(guard));
    expect(router.refreshListenable, same(session));
    expect(session.signedIn, isTrue);
    expect(notifications, 1);
  });

  test(
    'canonical import does not expose manual redirect continuation',
    () async {
      var directory = Directory.current;
      File packageConfig;
      while (true) {
        packageConfig = File(
          '${directory.path}/.dart_tool/package_config.json',
        );
        if (packageConfig.existsSync()) break;
        if (directory.parent.path == directory.path) {
          fail('Cannot locate the workspace package configuration.');
        }
        directory = directory.parent;
      }

      final temporary = Directory.systemTemp.createTempSync(
        'natively-navigation-api-',
      );
      addTearDown(() => temporary.deleteSync(recursive: true));

      final probe = File('${temporary.path}/probe.dart')
        ..writeAsStringSync('''
import 'package:natively/natively.dart';

void probe(NavigatorState navigator) {
  RouterContinuation? continuation;
  continuation = navigator.redirectContinuation;
  navigator.resumeContinuation(continuation!);
}

void main() {}
''');

      final result = await Process.run(Platform.resolvedExecutable, [
        'compile',
        'kernel',
        '--packages=${packageConfig.path}',
        probe.path,
        '-o',
        '${temporary.path}/probe.dill',
      ]);
      final diagnostics = '${result.stdout}\n${result.stderr}';

      expect(result.exitCode, isNot(0));
      expect(diagnostics, contains('RouterContinuation'));
      expect(diagnostics, contains('redirectContinuation'));
      expect(diagnostics, contains('resumeContinuation'));
    },
  );
}
