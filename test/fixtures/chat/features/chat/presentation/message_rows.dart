import '../domain/chat_message.dart';

typedef MessageRow = ({ChatMessage message, bool separator});

/// Immutable presentation data, independent of widgets, theme and text scale.
class MessageRows {
  MessageRows._(this.rows, this.indices);

  factory MessageRows.fromMessages(List<ChatMessage> messages) {
    final rows = <MessageRow>[];
    final indices = <Object, int>{};

    // Chronological rows for a top-to-bottom list: each day's separator
    // precedes that day's first (oldest) message.
    for (var index = 0; index < messages.length; index++) {
      final message = messages[index];

      if (index == 0 || messages[index - 1].day != message.day) {
        indices[('day', message.id)] = rows.length;
        rows.add((message: message, separator: true));
      }

      indices[message.id] = rows.length;
      rows.add((message: message, separator: false));
    }

    return MessageRows._(List.unmodifiable(rows), Map.unmodifiable(indices));
  }

  final List<MessageRow> rows;
  final Map<Object, int> indices;
}
