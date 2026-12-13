import 'dart:io';

import 'package:natively/natively.dart';

import 'chat_controller.dart';
import 'development_screen.dart';
import 'feature_notice.dart';
import 'local_details.dart';
import 'theme/chat_colors.dart';
import 'widgets/chat_options.dart';
import 'widgets/contact_header.dart';
import 'widgets/message_composer.dart';
import 'widgets/message_list.dart';

class ChatScreen extends StatefulWidget {
  const ChatScreen({super.key, required this.controller});

  static const routeName = '/chat/message';

  final ChatController controller;

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ScrollController _history = ScrollController();

  ChatController get _conversation => widget.controller;

  @override
  void dispose() {
    _history.dispose();
    super.dispose();
  }

  void _act(void Function() action) => setState(action);

  bool _send(String text) {
    var sent = false;
    _act(() => sent = _conversation.send(text));
    return sent;
  }

  void _explain(String feature) {
    Navigator.of(
      context,
    ).push(NativePageRoute(builder: (_) => FeatureNotice(feature: feature)));
  }

  void _development() {
    Navigator.of(context).push(
      NativePageRoute(
        builder: (_) => DevelopmentScreen(
          controller: _conversation,
          onChanged: () => _act(() {}),
          onReply: (message) => _act(() => _conversation.selectReply(message)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);

    final media = MediaQuery.of(context);

    return Directionality(
      textDirection: _conversation.rtl ? .rtl : .ltr,

      child: MediaQuery(
        data: media.copyWith(
          textScaleFactor: _conversation.large ? 1.6 : media.textScaleFactor,
        ),

        child: Scaffold(
          backgroundColor: colors.surface,

          appBar: AppBar(
            centerTitle: false,
            ios: const IOSAppBarStyle(backIndicatorText: '3'),

            title: const ContactHeader(),

            actions: [
              ChatOptions(
                showOptionsLabel: Platform.isIOS,
                onOpen: _conversation.openMenu,
                onCall: () => _explain('Voice calls'),
                onDetails: () => Navigator.of(
                  context,
                ).push(NativePageRoute(builder: (_) => const LocalDetails())),
                onDevelopment: _development,
              ),
            ],
          ),

          body: SafeArea(
            top: false,

            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: _conversation.narrow ? 280 : .infinity,
              ),

              child: Column(
                crossAxisAlignment: .stretch,

                children: [
                  Expanded(
                    child: MessageList(
                      controller: _history,
                      prepared: _conversation.messageRows,
                    ),
                  ),

                  MessageComposer(
                    key: const ValueKey('chat-composer'),
                    reply: _conversation.reply,
                    onCancelReply: () => _act(_conversation.cancelReply),
                    onSend: _send,
                    onUnavailable: _explain,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
