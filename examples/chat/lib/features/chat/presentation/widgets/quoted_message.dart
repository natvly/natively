import 'package:natively/natively.dart';

import '../../domain/chat_message.dart';
import '../theme/chat_colors.dart';

class QuotedMessage extends StatelessWidget {
  const QuotedMessage({
    super.key,
    required this.message,
    this.outgoing = false,
  });

  final ChatMessage message;
  final bool outgoing;

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);
    final accent = message.outgoing
        ? colors.ownQuoteAccent
        : colors.quoteAccent;

    return Padding(
      padding: const .only(bottom: 6),

      child: ClipRRect(
        borderRadius: const .all(.circular(14)),

        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.quoteFill(outgoing: outgoing),
            borderRadius: const .all(.circular(14)),
          ),

          child: Stack(
            children: [
              PositionedDirectional(
                start: 0,
                top: 0,
                bottom: 0,
                width: 4,

                child: DecoratedBox(decoration: BoxDecoration(color: accent)),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(15, 12, 10, 12),

                child: Column(
                  crossAxisAlignment: .start,
                  mainAxisSize: .min,

                  children: [
                    Text(
                      message.outgoing ? 'You' : 'Robin Oak',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: .w600,
                        color: accent,
                      ),
                    ),

                    const SizedBox(height: 3),

                    Text(
                      message.text,
                      textAlign: .start,
                      style: TextStyle(fontSize: 14, color: colors.quoteText),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
