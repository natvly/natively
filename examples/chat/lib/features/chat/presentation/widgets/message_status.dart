import 'package:natively/natively.dart';

import '../../domain/chat_message.dart';
import '../theme/chat_colors.dart';
import 'delivery_indicator.dart';

class MessageStatus extends StatelessWidget {
  const MessageStatus({super.key, required this.message});

  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);
    final delivery = message.outgoing ? ', ${message.delivery.name}' : '';

    return Directionality(
      textDirection: .ltr,

      child: Row(
        mainAxisSize: .min,
        crossAxisAlignment: .center,

        children: [
          Text(
            message.time,
            style: TextStyle(fontSize: 11, color: colors.muted),
            semanticsLabel: '${message.time}$delivery',
          ),

          if (message.outgoing) ...[
            const SizedBox(width: 3),

            DeliveryIndicator(delivery: message.delivery),
          ],
        ],
      ),
    );
  }
}
