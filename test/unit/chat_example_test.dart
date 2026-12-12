import 'package:test/test.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/data/in_memory_conversation.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/data/local_fixtures.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/domain/chat_message.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/presentation/chat_controller.dart';

void main() {
  test('empty send preserves messages and selected reply', () {
    final chat = ChatController(InMemoryConversation())
      ..selectReply(initialMessages.first);
    final before = chat.messages;

    expect(chat.send(' \n\t '), isFalse);
    expect(chat.messages, orderedEquals(before));
    expect(chat.reply, same(initialMessages.first));
  });

  test('multiline send inserts once, retains text and consumes reply', () {
    final chat = ChatController(InMemoryConversation())
      ..selectReply(initialMessages.first);

    expect(chat.send('First line\nSecond line 🌱\nمرحبا'), isTrue);
    expect(chat.messages, hasLength(8));
    expect(chat.messages.last.text, 'First line\nSecond line 🌱\nمرحبا');
    expect(chat.messages.last.quote, same(initialMessages.first));
    expect(chat.messages.last.delivery, Delivery.sent);
    expect(chat.reply, isNull);
  });

  test('cancel reply leaves next message unquoted', () {
    final chat = ChatController(InMemoryConversation())
      ..selectReply(initialMessages[2]);
    chat.cancelReply();

    chat.send('No quotation');
    expect(chat.messages.last.quote, isNull);
  });

  test(
    'delivery update preserves unrelated message identity and stable id',
    () {
      final chat = ChatController(InMemoryConversation())..send('Local draft');
      final before = chat.messages;

      expect(chat.advanceDelivery(), isTrue);
      expect(chat.messages.last.delivery, Delivery.delivered);
      expect(chat.messages.last.id, before.last.id);
      for (var index = 0; index < before.length - 1; index++) {
        expect(chat.messages[index], same(before[index]));
      }
      expect(chat.advanceDelivery(), isTrue);
      expect(chat.messages.last.delivery, Delivery.read);
      expect(chat.advanceDelivery(), isFalse);
    },
  );

  test('older batch loads once and keeps existing objects and ordering', () {
    final chat = ChatController(InMemoryConversation());
    final before = chat.messages;

    chat.loadOlder();
    expect(chat.messages, hasLength(15));
    expect(chat.messages.take(8).map((message) => message.id), [
      'older-0',
      'older-1',
      'older-2',
      'older-3',
      'older-4',
      'older-5',
      'older-6',
      'older-7',
    ]);
    for (var index = 0; index < before.length; index++) {
      expect(chat.messages[index + 8], same(before[index]));
    }
    chat.loadOlder();
    expect(chat.messages, hasLength(15));
    expect(chat.canLoadOlder, isFalse);
  });

  test('incoming and outgoing identities are unique and deterministic', () {
    final chat = ChatController(InMemoryConversation())
      ..receive()
      ..send('Hello')
      ..receive();
    expect(chat.messages.skip(7).map((message) => message.id), [
      'local-1',
      'local-2',
      'local-3',
    ]);
    expect(chat.messages[7].outgoing, isFalse);
    expect(chat.messages[8].outgoing, isTrue);
    expect(
      chat.messages[9].text,
      'Local incoming 3 🌿\nThe garden notebook is ready.',
    );
    expect(() => chat.messages.clear(), throwsUnsupportedError);
  });
}
