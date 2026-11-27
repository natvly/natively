import 'package:natively/natively.dart';

void main() {
  var signedIn = false;
  final router = Router(
    defaultLocation: '/',
    routes: [
      NativeRoute<void>(
        path: '/',
        builder: (context, state) => const AccountHome(),
      ),

      NativeRoute<void>(
        path: '/account',
        guard: (state) => signedIn ? null : '/sign-in',
        builder: (context, state) => const AccountDetails(),
      ),

      NativeRoute<void>(
        path: '/sign-in',
        builder: (context, state) =>
            SignInPage(onSignIn: () => signedIn = true),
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
          onPressed: () async {
            onSignIn();
            await Navigator.goPath(context, '/account');
          },

          child: const Text('Sign in for this demo'),
        ),
      ),
    );
  }
}

class AccountDetails extends StatelessWidget {
  const AccountDetails({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: AppBar(title: Text('Account')),

      body: Center(child: Text('You are signed in.')),
    );
  }
}
