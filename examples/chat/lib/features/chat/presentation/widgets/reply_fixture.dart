import 'package:natively/natively.dart';

import '../../domain/chat_message.dart';

/// Separates multiline fixture content from the native single-line button title.
class ReplyFixture extends StatelessWidget {
  const ReplyFixture({super.key, required this.message, required this.onReply});

  final ChatMessage message;
  final void Function() onReply;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,

      children: [
        Text(message.text),

        TextButton(onPressed: onReply, child: Text('Reply to ${message.id}')),

        const SizedBox(height: 12),
      ],
    );
  }
}
