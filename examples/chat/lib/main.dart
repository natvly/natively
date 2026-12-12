import 'package:natively/natively.dart';

import 'core/theme.dart';
import 'features/chat/data/in_memory_conversation.dart';
import 'features/chat/presentation/chat_controller.dart';
import 'features/chat/presentation/chat_home.dart';
import 'features/chat/presentation/chat_screen.dart';
import 'features/chat/presentation/new_chat_sheet.dart';

final chatController = ChatController(InMemoryConversation());

final router = Router(
  defaultLocation: ChatHome.routeName,
  debugLogDiagnostics: true,
  routes: [
    NativeRoute(
      path: ChatHome.routeName,
      builder: (context, state) => ChatHome(
        createConversation: () => chatController,
      ),
    ),

    NativeRoute(
      path: ChatScreen.routeName,
      builder: (context, state) => ChatScreen(
        controller: chatController,
      ),
    ),

    NativeRoute(
      path: NewChatSheet.routeName,
      presentation: .sheet(
        ios: .new(detents: [.content]),

        android: .new(stops: [.content]),
      ),
      builder: (context, state) => const NewChatSheet(),
    ),
  ],
);

void main() {
  runApp(
    NativeApp.router(
      router: router,
      theme: chatTheme(.light),
      darkTheme: chatTheme(.dark),
      themeMode: .system,
    ),
  );
}
