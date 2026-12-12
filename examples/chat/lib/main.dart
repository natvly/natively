import 'package:natively/natively.dart';

import 'features/chat/data/in_memory_conversation.dart';
import 'features/chat/presentation/chat_controller.dart';
import 'features/chat/presentation/chat_home.dart';
import 'features/chat/presentation/chat_screen.dart';
import 'features/chat/presentation/new_chat_sheet.dart';

final chatController = ChatController(InMemoryConversation());

const chatGreen = Color(0xFF00AF5A);

ThemeData chatTheme(Brightness brightness) {
  final dark = brightness == .dark;

  return .new(
    brightness: brightness,
    useSystemColors: true,
    // Keep the brand accent explicit and use the seeded scheme as fallback.

    textButtonTheme: .new(style: TextButton.styleFrom()),

    navigationBarTheme: const .new(
      badgeAppearance: .new(
        backgroundColor: Colors.green,
        foregroundColor: Colors.black,
      ),
    ),

    accentColor: chatGreen,
    colorScheme: .fromSeed(
      seedColor: chatGreen,
      brightness: brightness,
      surface: dark ? const Color(0xFF101010) : const Color(0xFFF5F1EA),
      // Keep the exact brand fill paired with a readable semantic foreground.
      // UIKit prominent/glass controls still own their native contrast treatment.
      primary: chatGreen,
      onPrimary: Colors.black,
    ),
  );
}

final router = Router(
  defaultLocation: '/',
  routes: [
    NativeRoute(
      path: '/',
      builder: (context, state) => ChatHome(
        createConversation: () => chatController,
      ),
    ),

    NativeRoute(
      path: '/new-chat',
      presentation: .sheet(),
      builder: (context, state) => const NewChatSheet(),
    ),

    NativeRoute(
      path: '/chat',
      builder: (context, state) => ChatScreen(controller: chatController),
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
