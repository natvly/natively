// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/domain/chat_message.dart';
// ignore: avoid_relative_lib_imports
import '../../examples/chat/lib/features/chat/domain/conversation_repository.dart';

/// Large, deterministic test data; never installed in the normal chat UI.
class HistoryConversation implements ConversationRepository {
  HistoryConversation({int count = 1000}) {
    for (var index = 0; index < count; index++) {
      _history.add(
        ChatMessage(
          id: 'history-$index',
          text: [
            'Garden note $index 🌱',
            for (var line = 0; line < index % 7; line++)
              'Line $line: seeds, water and a community garden.',
          ].join('\n'),
          outgoing: index.isOdd,
          day: 'Day ${index ~/ 20}',
          time: '10:${(index % 60).toString().padLeft(2, '0')}',
          quote: index > 0 && index % 5 == 0 ? _history.last : null,
        ),
      );
    }
  }

  final List<ChatMessage> _history = [];
  int _messageRevision = 0;

  int messageReads = 0;

  List<ChatMessage> get history => List.unmodifiable(_history);

  @override
  List<ChatMessage> get messages {
    messageReads++;
    return List.unmodifiable(_history);
  }

  @override
  int get messageRevision => _messageRevision;

  @override
  bool get canLoadOlder => false;

  void edit(void Function(List<ChatMessage>) change) {
    change(_history);
    _messageRevision++;
  }

  @override
  bool send(String draft, {ChatMessage? quote}) =>
      throw UnsupportedError('Use edit to change fixture history.');

  @override
  void receive() =>
      throw UnsupportedError('Use edit to change fixture history.');

  @override
  bool advanceDelivery() =>
      throw UnsupportedError('Use edit to change fixture history.');

  @override
  void loadOlder() =>
      throw UnsupportedError('Use edit to change fixture history.');
}
