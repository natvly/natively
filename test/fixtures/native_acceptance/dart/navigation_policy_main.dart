import 'dart:async';

import 'package:natively/natively.dart';

final auth = _AuthNotifier();
final premiumDecision = Completer<String?>();

final router = Router(
  refreshListenable: auth,
  defaultLocation: '/',

  routes: [
    NativeRoute(path: '/', builder: (context, state) => const _HomePage()),

    NativeRoute(
      path: '/account',
      guard: (state) => auth.signedIn ? null : '/login',
      builder: (context, state) => const _AccountPage(),
    ),

    NativeRoute(
      path: '/login',
      builder: (context, state) => const _LoginPage(),
    ),

    NativeRoute(
      path: '/premium',
      guard: (state) => premiumDecision.future,
      builder: (context, state) => const _PremiumPage(),

      routes: [
        NativeRoute(
          path: '/buy',
          presentation: const .sheet(),
          builder: (context, state) => Center(
            child: Column(
              mainAxisSize: .min,
              children: [
                const Text('You Need to Pay for Premium'),
                SizedBox(
                  width: 240,
                  height: 60,
                  child: TextButton(
                    child: const Text('Dismiss buy'),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  ],
);

void main() => runApp(NativeApp.router(router: router));

class _AuthNotifier extends ChangeNotifier {
  bool signedIn = false;

  void signIn() {
    signedIn = true;
    notifyListeners();
  }

  void signOut() {
    signedIn = false;
    notifyListeners();
  }
}

enum _AccountResult { approved }

class _HomePage extends StatefulWidget {
  const _HomePage();

  @override
  State<_HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<_HomePage> {
  String _accountResult = 'none';

  Future<void> _openAccount() async {
    final result = await Navigator.of(
      context,
    ).pushPath<_AccountResult>('/account');
    if (mounted) {
      setState(() => _accountResult = result?.name ?? 'none');
    }
  }

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Policy home',
    actions: [
      Text('Account result: $_accountResult', textAlign: .center),
      TextButton(
        child: const Text('Open protected account'),
        onPressed: _openAccount,
      ),
      TextButton(
        child: const Text('Open async premium'),
        onPressed: () => Navigator.of(context).pushPath('/premium/buy'),
      ),
      TextButton(
        child: const Text('Approve async premium'),
        onPressed: () {
          if (!premiumDecision.isCompleted) premiumDecision.complete(null);
        },
      ),
    ],
  );
}

class _LoginPage extends StatelessWidget {
  const _LoginPage();

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Policy login',
    actions: [TextButton(child: const Text('Sign in'), onPressed: auth.signIn)],
  );
}

class _AccountPage extends StatelessWidget {
  const _AccountPage();

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Policy account',
    actions: [
      TextButton(child: const Text('Sign out'), onPressed: auth.signOut),
      TextButton(
        child: const Text('Complete account'),
        onPressed: () => Navigator.of(context).pop(_AccountResult.approved),
      ),
    ],
  );
}

class _PremiumPage extends StatelessWidget {
  const _PremiumPage();

  @override
  Widget build(BuildContext context) => _Page(
    title: 'Policy premium',
    actions: [
      TextButton(
        child: const Text('Open buy from premium'),
        onPressed: () => Navigator.of(context).pushPath('/premium/buy'),
      ),
      TextButton(
        child: const Text('Pop premium'),
        onPressed: () => Navigator.of(context).pop(),
      ),
    ],
  );
}

class _Page extends StatelessWidget {
  const _Page({required this.title, required this.actions});

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Container(
    color: Colors.blue,
    alignment: .center,

    child: Column(
      mainAxisSize: .min,

      children: [
        Text(title),

        for (final action in actions)
          SizedBox(width: 240, height: 60, child: action),
      ],
    ),
  );
}
