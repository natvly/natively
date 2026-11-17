import 'package:natively/natively.dart';

import 'features/chat/data/in_memory_conversation.dart';
import 'features/chat/presentation/chat_controller.dart';
import 'features/chat/presentation/chat_home.dart';
import 'features/chat/presentation/chat_screen.dart';
import 'features/chat/presentation/new_chat_sheet.dart';

final chatController = ChatController(InMemoryConversation());

final router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(
      path: '/',
      builder: (context, state) => ChatHome(
        createConversation: () => ChatController(InMemoryConversation()),
      ),
    ),

    NativeRoute(
      path: '/new-chat',
      presentation: .sheet,
      builder: (context, state) => const NewChatSheet(),
    ),

    NativeRoute(
      path: '/chat',
      builder: (context, state) => ChatScreen(controller: chatController),
    ),
  ],
);

void main() => runApp(NativeApp.router(router: router));
