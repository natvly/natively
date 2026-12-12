import 'package:natively/natively.dart';

import 'routes.dart';
import 'session.dart';
import 'theme.dart';

void main() {
  final router = createFreshLineRouter(
    WorkspaceAccess(),
    defaultLocation: const String.fromEnvironment(
      'FRESHLINE_START',
      defaultValue: '/',
    ),
  );
  runApp(
    NativeApp.router(
      router: router,
      theme: FreshPalette.light.theme,
      darkTheme: FreshPalette.dark.theme,
    ),
  );
}
