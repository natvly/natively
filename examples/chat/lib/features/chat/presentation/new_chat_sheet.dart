import 'package:natively/natively.dart';

class NewChatSheet extends StatelessWidget {
  const NewChatSheet({super.key});

  static const routeName = '/new-chat';

  @override
  Widget build(BuildContext context) {
    /* if (Platform.isAndroid) {
      return Padding(
        padding: const .all(20),
        child: SignupSheetActions(context: context),
      );
    } */

    final dark = Theme.brightnessOf(context) == .dark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        actions: [
          IconButton.filledTonal(
            onPressed: Navigator.of(context).pop,

            ios: IOSBarItemStyle.standalone(
              foregroundColor: dark ? Colors.white : Colors.black,
            ),

            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.xmark,
              material: Icons.close,
              fontWeight: .w400,
              size: 22,
            ),
          ),
        ],
      ),

      body: Padding(
        padding: const .all(20),
        child: SignupSheetActions(context: context),
      ),
    );
  }
}

class SignupSheetActions extends StatelessWidget {
  const SignupSheetActions({super.key, required this.context});

  final BuildContext context;

  void openSheet() {
    Navigator.push(
      context,
      NativePageRoute(
        presentation: const .sheet(),
        builder: (context) => const Center(
          child: Text('Native Sheet'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: .stretch,
      mainAxisSize: .min,
      spacing: 10,

      children: [
        /*  if (Platform.isAndroid)
          Align(
            alignment: .centerRight,
            child: IconButton.filledTonal(
              onPressed: Navigator.of(context).pop,

              icon: const Icon.adaptive(
                sfSymbol: SFSymbols.xmark,
                material: Icons.close,
                fontWeight: .w400,
                size: 22,
              ),
            ),
          ), */

        const Text(
          'Sign in or\ncreate an account',
          style: TextStyle(fontSize: 35, fontWeight: .w600),
        ),

        const SizedBox(height: 10),

        FilledButton.icon(
          onPressed: () {
            Navigator.pop(context, true);
          },
          icon: const Icon.adaptive(
            sfSymbol: SFSymbols.appleLogo,
            material: Icons.logo_dev,
          ),

          ios: const IOSButtonStyle(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            controlSize: .large,
          ),

          label: const Text('Continue with Apple'),
        ),
        /*  OutlinedButton.icon(
          onPressed: () {
            Navigator.pop(context, true);
          },

          icon: const Icon.adaptive(
            material: Icons.logo_dev,
            sfSymbol: SFSymbols.appleLogo,
          ),

          label: const Text('Continue with Apple'),
        ), */

        const SizedBox(height: 5),

        TextButton.icon(
          onPressed: () {
            Navigator.pop(context, true);
          },
          icon: const Icon.adaptive(
            material: Icons.logo_dev,
            sfSymbol: SFSymbols.at,
          ),

          label: const Text('Continue with Email'),
        ),

        const SizedBox(height: 8),

        const Text.rich(
          textAlign: .center,
          TextSpan(
            style: TextStyle(fontSize: 12),
            children: [
              TextSpan(text: 'By continuing, you agree to out '),
              TextSpan(
                text: 'Terms of Service',
                style: TextStyle(color: Color(0xFF007AFF)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
