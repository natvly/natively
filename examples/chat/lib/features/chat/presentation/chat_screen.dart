import 'package:natively/natively.dart';

import 'chat_controller.dart';
import 'development_screen.dart';
import 'feature_notice.dart';
import 'local_details.dart';
import 'theme/chat_colors.dart';
import 'widgets/chat_options.dart';
import 'widgets/contact_header.dart';
import 'widgets/day_separator.dart';
import 'widgets/message_bubble.dart';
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
    Navigator.of(context).push(
      NativePageRoute(builder: (_) => FeatureNotice(feature: feature)),
    );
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

    final prepared = _conversation.messageRows;

    return Scaffold(
      appBar: AppBar(
        ios: const IOSAppBarStyle(backIndicatorText: '3'),
        title: const ContactHeader(),
        centerTitle: false,

        actions: [
          ChatOptions(
            onOpen: _conversation.openMenu,
            onCall: () => _explain('Voice calls'),
            onDetails: () => Navigator.of(context).push(
              NativePageRoute(builder: (_) => const LocalDetails()),
            ),
            onDevelopment: _development,
          ),
        ],
      ),

      body: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: colors.canvas,

            image: DecorationImage(
              image: AssetImage(colors.wallpaper, scale: 2.4),
              opacity: colors.wallpaperOpacity,
              alignment: .topLeft,
              repeat: .repeat,
              fit: .none,
            ),
          ),

          child: Column(
            children: [
              Expanded(
                child: Scrollbar(
                  child: ListView.builder(
                    keyboardDismissBehavior: .interactive,
                    itemCount: prepared.rows.length,
                    padding: const .all(16),
                    keepsEndVisible: true,

                    itemBuilder: (context, index) {
                      final row = prepared.rows[index];

                      if (row.separator) {
                        return DaySeparator(
                          key: ValueKey(('day', row.message.id)),
                          day: row.message.day,
                        );
                      }

                      // Rows are chronological; index + 1 is the row visually below.
                      final isNewest = index == prepared.rows.length - 1;
                      final below = isNewest ? null : prepared.rows[index + 1];
                      final endsRun =
                          below == null ||
                          below.separator ||
                          below.message.outgoing != row.message.outgoing;

                      return ChatMessageRow(
                        key: ValueKey(row.message.id),
                        message: row.message,
                        hasTail: endsRun,
                        spacingBelow: endsRun && !isNewest ? 12 : 4,
                      );
                    },
                  ),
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
    );

    /* return Directionality(
      textDirection: _conversation.rtl ? .rtl : .ltr,

      child: MediaQuery(
        data: media.copyWith(
          textScaleFactor: _conversation.large ? 1.6 : media.textScaleFactor,
        ),

        child: Scaffold(
          backgroundColor: colors.surface,
          extendBodyBehindAppBar: true,

          appBar: AppBar(
            ios: const IOSAppBarStyle(backIndicatorText: '3'),

            title: const ContactHeader(),
            centerTitle: false,

            actions: [
              ChatOptions(
                onOpen: _conversation.openMenu,
                onCall: () => _explain('Voice calls'),
                onDetails: () => Navigator.of(context).push(
                  NativePageRoute(builder: (_) => const LocalDetails()),
                ),
                onDevelopment: _development,
              ),
            ],
          ),

          body: ConstrainedBox(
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
    ); */
  }
}
