import 'package:natively/natively.dart';

void main() {
  final signedIn = ValueNotifier(false);
  final router = Router(
    defaultLocation: '/',
    refreshListenable: signedIn,
    guard: (state) {
      if (state.location.path == '/account' && !signedIn.value) {
        return '/sign-in';
      }
      return null;
    },
    routes: [
      NativeRoute<void>(
        path: '/',
        builder: (context, state) => const AccountHome(),
      ),

      NativeRoute<void>(
        path: '/account',
        builder: (context, state) =>
            AccountDetails(onSignOut: () => signedIn.value = false),
      ),

      NativeRoute<void>(
        path: '/sign-in',
        builder: (context, state) =>
            SignInPage(onSignIn: () => signedIn.value = true),
      ),
    ],
  );

  runApp(NativeApp.router(router: router));
}

class AccountHome extends StatelessWidget {
  const AccountHome({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Home')),

      body: Center(
        child: TextButton(
          onPressed: () async {
            await Navigator.pushPath<void>(context, '/account');
          },

          child: const Text('Open account'),
        ),
      ),
    );
  }
}

class SignInPage extends StatelessWidget {
  const SignInPage({super.key, required this.onSignIn});

  final void Function() onSignIn;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Sign in')),

      body: Center(
        child: TextButton(
          onPressed: onSignIn,

          child: const Text('Sign in for this demo'),
        ),
      ),
    );
  }
}

class AccountDetails extends StatelessWidget {
  const AccountDetails({super.key, required this.onSignOut});

  final void Function() onSignOut;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('Account')),

      body: Center(
        child: TextButton(onPressed: onSignOut, child: const Text('Sign out')),
      ),
    );
  }
}
