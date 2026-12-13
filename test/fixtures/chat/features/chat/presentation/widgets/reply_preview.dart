import 'package:natively/natively.dart';

import '../../domain/chat_message.dart';
import 'quoted_message.dart';

class ReplyPreview extends StatelessWidget {
  const ReplyPreview({
    super.key,
    required this.message,
    required this.onCancel,
  });

  final ChatMessage message;
  final void Function() onCancel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: QuotedMessage(message: message)),

        IconButton(
          tooltip: 'Cancel reply',
          onPressed: onCancel,
          icon: const Icon.adaptive(
            material: Icons.close,
            sfSymbol: SFSymbols.xmark,
          ),
        ),
      ],
    );
  }
}
