import 'package:natively/natively.dart';

import 'chat_call_icon.dart';

class ChatOptions extends StatelessWidget {
  const ChatOptions({
    super.key,
    required this.showOptionsLabel,
    required this.onOpen,
    required this.onCall,
    required this.onDetails,
    required this.onDevelopment,
  });

  final bool showOptionsLabel;

  final void Function() onOpen;
  final void Function() onCall;
  final void Function() onDetails;
  final void Function() onDevelopment;

  @override
  Widget build(BuildContext context) {
    const phone = Icon.adaptive(
      material: Icons.call_outlined,
      sfSymbol: SFSymbols.phone,
    );

    return MenuAnchor(
      onOpen: onOpen,
      menuChildren: [
        MenuItemButton(onPressed: onCall, child: const Text('Voice call')),

        MenuItemButton(onPressed: onDetails, child: const Text('Chat details')),

        MenuItemButton(
          onPressed: onDevelopment,

          child: const Text('Development tools'),
        ),
      ],
      builder: (context, controller, _) {
        if (showOptionsLabel) {
          return TextButton.icon(
            onPressed: controller.open,

            icon: phone,

            label: const Text('Options'),
          );
        }

        return IconButton(
          tooltip: 'Call and chat options',
          onPressed: controller.open,

          icon: IconButton.supportsComposedIconDefaults(context)
              ? const ChatCallIcon()
              : phone,
        );
      },
    );
  }
}
