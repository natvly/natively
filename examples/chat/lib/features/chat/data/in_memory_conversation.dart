import '../domain/chat_message.dart';
import '../domain/conversation_repository.dart';
import 'local_fixtures.dart';

/// Deterministic application data; no network, clocks or native interaction state.
class InMemoryConversation implements ConversationRepository {
  InMemoryConversation() : _messages = List.of(initialMessages);

  final List<ChatMessage> _messages;
  int _messageRevision = 0;
  int _sequence = 0;
  bool _olderLoaded = false;

  @override
  List<ChatMessage> get messages => List.unmodifiable(_messages);

  @override
  int get messageRevision => _messageRevision;

  @override
  bool get canLoadOlder => !_olderLoaded;

  @override
  bool send(String draft, {ChatMessage? quote}) {
    if (draft.trim().isEmpty) return false;

    _sequence += 1;
    _messages.add(
      ChatMessage(
        id: 'local-$_sequence',
        text: draft,
        outgoing: true,
        day: 'Today',
        time: '12:${_sequence.toString().padLeft(2, '0')}',
        quote: quote,
      ),
    );
    _messageRevision++;
    return true;
  }

  @override
  void receive() {
    _sequence += 1;
    _messages.add(
      ChatMessage(
        id: 'local-$_sequence',
        text: 'Local incoming $_sequence 🌿\nThe garden notebook is ready.',
        outgoing: false,
        day: 'Today',
        time: '12:${_sequence.toString().padLeft(2, '0')}',
      ),
    );
    _messageRevision++;
  }

  @override
  bool advanceDelivery() {
    final index = _messages.lastIndexWhere((message) => message.outgoing);
    if (index < 0) return false;
    final current = _messages[index];
    if (current.delivery == Delivery.read) return false;

    _messages[index] = current.withDelivery(
      Delivery.values[current.delivery.index + 1],
    );
    _messageRevision++;
    return true;
  }

  @override
  void loadOlder() {
    if (_olderLoaded) return;
    _olderLoaded = true;
    _messages.insertAll(0, [
      for (var index = 0; index < 8; index++)
        ChatMessage(
          id: 'older-$index',
          text: index.isEven
              ? 'Archive note ${index + 1}: bring seeds for the community garden.'
              : 'Archive note ${index + 1}: sounds good! 🌱',
          outgoing: index.isOdd,
          day: 'Thursday',
          time: '09:${index.toString().padLeft(2, '0')}',
          delivery: Delivery.read,
        ),
    ]);
    _messageRevision++;
  }
}
