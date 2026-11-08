import '../domain/chat_message.dart';
import '../domain/conversation_repository.dart';
import 'message_rows.dart';

/// Application actions, independent of widgets and native interaction state.
class ChatController {
  ChatController(this._repository);

  final ConversationRepository _repository;

  ChatMessage? _reply;
  MessageRows? _messageRows;
  int? _preparedRevision;

  String notice = 'Local demo · no calls or attachments';
  int menuOpens = 0;
  bool rtl = false;
  bool large = false;
  bool narrow = false;

  List<ChatMessage> get messages => _repository.messages;
  bool get canLoadOlder => _repository.canLoadOlder;
  ChatMessage? get reply => _reply;

  MessageRows get messageRows {
    final revision = _repository.messageRevision;
    if (_preparedRevision != revision) {
      _messageRows = MessageRows.fromMessages(_repository.messages);
      _preparedRevision = revision;
    }

    return _messageRows!;
  }

  void selectReply(ChatMessage message) => _reply = message;
  void cancelReply() => _reply = null;
  void openMenu() => menuOpens++;
  void callLocally() => notice = 'Local call demo · calling is unavailable';

  bool send(String text) {
    if (!_repository.send(text, quote: _reply)) return false;

    _reply = null;
    notice = 'Sent locally · ${messages.length} messages';
    return true;
  }

  void receive() {
    _repository.receive();
    notice = 'Received locally · ${messages.length} messages';
  }

  void loadOlder() => _repository.loadOlder();

  bool advanceDelivery() {
    final changed = _repository.advanceDelivery();
    notice = changed
        ? 'Latest outgoing delivery advanced locally'
        : 'Already read';
    return changed;
  }
}
