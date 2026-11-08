import 'chat_message.dart';

/// Synchronous local history boundary. Native editing and scrolling stay outside it.
abstract interface class ConversationRepository {
  List<ChatMessage> get messages;

  /// Changes whenever message content, order or membership changes.
  /// Reading messages and unsuccessful actions must not change this revision.
  int get messageRevision;

  bool get canLoadOlder;

  bool send(String draft, {ChatMessage? quote});
  void receive();
  bool advanceDelivery();
  void loadOlder();
}
