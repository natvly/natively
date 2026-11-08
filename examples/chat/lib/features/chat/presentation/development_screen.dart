import 'package:natively/natively.dart';

import '../domain/chat_message.dart';
import 'chat_controller.dart';
import 'widgets/reply_fixture.dart';

/// Validation actions live on their own route, outside the conversation UI.
class DevelopmentScreen extends StatefulWidget {
  const DevelopmentScreen({
    super.key,
    required this.controller,
    required this.onChanged,
    required this.onReply,
  });

  final ChatController controller;
  final void Function() onChanged;
  final void Function(ChatMessage) onReply;

  @override
  State<DevelopmentScreen> createState() => _DevelopmentScreenState();
}

class _DevelopmentScreenState extends State<DevelopmentScreen> {
  void _act(void Function() action) {
    setState(action);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final conversation = widget.controller;

    return Scaffold(
      appBar: const AppBar(title: Text('Development tools')),

      body: SafeArea(
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(16),

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,

              children: [
                const Text('In-memory fixtures and layout checks'),

                Text(conversation.notice),

                TextButton(
                  onPressed: () => _act(conversation.receive),

                  child: const Text('Simulate incoming'),
                ),

                TextButton(
                  onPressed: conversation.canLoadOlder
                      ? () => _act(conversation.loadOlder)
                      : null,

                  child: const Text('Load older messages'),
                ),

                TextButton(
                  onPressed: () => _act(conversation.advanceDelivery),

                  child: const Text('Advance delivery locally'),
                ),

                TextButton(
                  onPressed: () =>
                      _act(() => conversation.rtl = !conversation.rtl),

                  child: Text('RTL layout: ${conversation.rtl}'),
                ),

                TextButton(
                  onPressed: () =>
                      _act(() => conversation.large = !conversation.large),

                  child: Text('Larger text (1.6×): ${conversation.large}'),
                ),

                TextButton(
                  onPressed: () =>
                      _act(() => conversation.narrow = !conversation.narrow),

                  child: Text('Narrow body (280): ${conversation.narrow}'),
                ),

                const SizedBox(height: 12),

                const Text(
                  'Reply selection fixture: message-bubble contextual menus '
                  'are not admitted by the current SDK.',
                ),

                for (final message in conversation.messages.reversed)
                  ReplyFixture(
                    key: ValueKey('reply-fixture-${message.id}'),
                    message: message,
                    onReply: () {
                      widget.onReply(message);
                      Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
