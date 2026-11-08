import 'package:natively/natively.dart';

import 'features/chat/data/in_memory_conversation.dart';
import 'features/chat/presentation/chat_controller.dart';
import 'features/chat/presentation/chat_home.dart';

void main() => runApp(
  NativeApp(
    home: ChatHome(
      createConversation: () => ChatController(InMemoryConversation()),
    ),
  ),
);
