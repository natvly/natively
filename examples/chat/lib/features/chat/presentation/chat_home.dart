import 'package:natively/natively.dart';

import 'chat_controller.dart';
import 'chat_screen.dart';

class ChatHome extends StatelessWidget {
  const ChatHome({super.key, required this.createConversation});

  final ChatController Function() createConversation;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Local chat lab'),

        actions: [
          IconButton.filledTonal(
            onPressed: () {},
            ios: const IOSBarItemStyle.prominent(fill: Color(0xFF00AF5A)),

            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.plus,
              material: Icons.add,
            ),
          ),
        ],
      ),

      body: SafeArea(
        child: Padding(
          padding: const .all(20),

          child: Column(
            crossAxisAlignment: .start,

            children: [
              const Text('Garden plans', style: TextStyle(fontSize: 28)),

              const SizedBox(height: 12),

              const Text(
                'Fictional messages and a local sample photo. Everything stays in memory. '
                'Calls and attachments are unavailable. Open Development tools from the header menu to '
                'receive messages, update delivery and try layout checks.',
              ),

              const SizedBox(height: 20),

              TextButton(
                onPressed: () {
                  final controller = createConversation();

                  Navigator.of(context).push(
                    NativePageRoute<void>(
                      builder: (_) => ChatScreen(controller: controller),
                    ),
                  );
                },

                child: const Text('Open garden chat'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
