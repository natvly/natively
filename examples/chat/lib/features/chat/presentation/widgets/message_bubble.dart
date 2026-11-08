import 'package:natively/natively.dart';

import '../../domain/chat_message.dart';
import 'bubble_background.dart';
import 'message_content.dart';

class ChatMessageRow extends StatelessWidget {
  const ChatMessageRow({
    super.key,
    required this.message,
    this.hasTail = true,
    this.spacingBelow = 4,
  });

  final ChatMessage message;
  final bool hasTail;

  /// Gap to the next (newer) row: tight within one sender's run, wider where
  /// the sender changes, as in the reference conversation.
  final double spacingBelow;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: message.outgoing ? 40 : 0,
        end: message.outgoing ? 0 : 40,
        bottom: spacingBelow,
      ),

      child: Align(
        alignment: message.outgoing
            ? AlignmentDirectional.centerEnd
            : AlignmentDirectional.centerStart,

        child: BubbleBackground(
          outgoing: message.outgoing,
          hasTail: hasTail,

          child: MessageContent(message: message),
        ),
      ),
    );
  }
}
