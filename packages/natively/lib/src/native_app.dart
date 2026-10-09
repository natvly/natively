import 'package:natively_framework/natively_framework.dart';
import 'package:natively_widgets/natively_widgets.dart';

/// Application composition for one native-backed Navigator.
final class NativeApp extends StatelessWidget {
  const NativeApp({super.key, required Widget home})
    // The public constructor requires a non-null home; the shared field is
    // nullable because the router constructor has no home.
    // ignore: prefer_initializing_formals
    : home = home,
      router = null;

  NativeApp.router({super.key, required RouterDriver router})
    : home = null,
      // ignore: prefer_initializing_formals
      router = router;

  final Widget? home;
  final RouterDriver? router;

  @override
  Widget build(BuildContext context) => Navigator(
    router: router,
    onGenerateInitialRoutes: (_, _) => [
      if (home case final content?)
        NativePageRoute<Object?>(builder: (_) => content),
    ],
  );
}
