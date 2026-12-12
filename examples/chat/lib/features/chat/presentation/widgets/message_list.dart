import 'package:natively/natively.dart';

import '../message_rows.dart';
import '../theme/chat_colors.dart';
import 'day_separator.dart';
import 'message_bubble.dart';

class MessageList extends StatelessWidget {
  const MessageList({
    super.key,
    required this.controller,
    required this.prepared,
  });

  final ScrollController controller;
  final MessageRows prepared;

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    final colors = ChatColors.of(context);

    return DecoratedBox(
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

      child: Scrollbar(
        child: ListView.builder(
          padding: .only(
            right: padding.right + 16,
            left: padding.left + 16,
            top: padding.top,
            bottom: 10,
          ),
          keyboardDismissBehavior: .interactive,
          key: const ValueKey('chat-history'),
          itemCount: prepared.rows.length,
          controller: controller,
          primary: false,

          // Opens at the newest message and keeps it above the composer when
          // the keyboard opens or a message arrives (ADR-0049).
          keepsEndVisible: true,

          findChildIndexCallback: (key) => switch (key) {
            ValueKey<String>(:final value) => prepared.indices[value],
            ValueKey<(String, String)>(:final value) => prepared.indices[value],
            _ => null,
          },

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

      // A short conversation reads top to bottom: the reversed list sizes to its
      // messages and sits at the top. Longer history fills the space, scrolls,
      // and keeps the newest message at the bottom.
      /* child: Align(
        alignment: Alignment.topCenter,

        child: Scrollbar(
          child: ListView.builder(
            // shrinkWrap: true,
            padding: .only(
              right: padding.right + 16,
              left: padding.left + 16,
              top: padding.top,
              bottom: 6,
            ),
            keyboardDismissBehavior: .interactive,
            key: const ValueKey('chat-history'),
            itemCount: prepared.rows.length,
            controller: controller,
            primary: false,
            reverse: true,

            findChildIndexCallback: (key) => switch (key) {
              ValueKey<String>(:final value) => prepared.indices[value],
              ValueKey<(String, String)>(:final value) =>
                prepared.indices[value],
              _ => null,
            },

            itemBuilder: (context, index) {
              final row = prepared.rows[index];

              if (row.separator) {
                return DaySeparator(
                  key: ValueKey(('day', row.message.id)),
                  day: row.message.day,
                );
              }

              // Index 0 is the newest row; index - 1 is the row visually below.
              final endsRun =
                  index == 0 ||
                  prepared.rows[index - 1].separator ||
                  prepared.rows[index - 1].message.outgoing !=
                      row.message.outgoing;

              return ChatMessageRow(
                key: ValueKey(row.message.id),
                message: row.message,
                hasTail: endsRun,
                spacingBelow: endsRun && index != 0 ? 12 : 4,
              );
            },
          ),
        ),
      ), */
    );
  }
}
