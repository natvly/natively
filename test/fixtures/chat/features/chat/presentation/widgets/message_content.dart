import 'package:natively/natively.dart';

import '../../domain/chat_message.dart';
import 'message_paragraph.dart';
import 'quoted_content_layout.dart';
import 'quoted_message.dart';

/// A quote establishes a minimum natural width without widening every bubble.
class MessageContent extends StatelessWidget {
  const MessageContent({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final quote = message.quote;
    if (quote == null) {
      return MessageParagraph(message: message);
    }

    return QuotedContentLayout(
      children: [
        QuotedMessage(message: quote, outgoing: message.outgoing),

        MessageParagraph(message: message),
      ],
    );
  }
}
