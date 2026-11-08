import 'package:natively/natively.dart';

import '../../domain/chat_message.dart';
import '../theme/chat_colors.dart';
import 'message_status.dart';

class MessageParagraph extends StatelessWidget {
  const MessageParagraph({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);

    return Padding(
      padding: EdgeInsets.fromLTRB(8, message.quote == null ? 3 : 0, 8, 0),

      child: TextWithTrailing(
        gap: 6,
        text: Text(
          message.text,
          textAlign: .start,
          style: TextStyle(fontSize: 16, color: colors.text),
        ),

        trailing: MessageStatus(message: message),
      ),
    );
  }
}
