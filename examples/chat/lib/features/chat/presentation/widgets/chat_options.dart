import 'package:natively/natively.dart';

import 'chat_call_icon.dart';

class ChatOptions extends StatelessWidget {
  const ChatOptions({
    super.key,
    required this.onOpen,
    required this.onCall,
    required this.onDetails,
    required this.onDevelopment,
  });

  final void Function() onOpen;
  final void Function() onCall;
  final void Function() onDetails;
  final void Function() onDevelopment;

  @override
  Widget build(BuildContext context) {
    final inheritsIconDefaults = IconButton.supportsComposedIconDefaults(
      context,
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
      builder: (_, controller, _) => IconButton(
        tooltip: 'Call and chat options',
        onPressed: controller.open,

        icon: inheritsIconDefaults
            ? const ChatCallIcon()
            : const Icon.adaptive(
                material: Icons.call_outlined,
                sfSymbol: SFSymbols.phone,
              ),
      ),
    );
  }
}
