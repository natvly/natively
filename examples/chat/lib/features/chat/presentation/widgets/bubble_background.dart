import 'package:natively/natively.dart';

import '../theme/chat_colors.dart';

/// Original local artwork supplies the curved corner and tail; the native
/// decoration stretches only its interior. Message layout remains structural.
class BubbleBackground extends StatelessWidget {
  const BubbleBackground({
    super.key,
    required this.outgoing,
    required this.hasTail,
    required this.child,
  });

  final bool outgoing;
  final bool hasTail;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final tailOnLeft = outgoing == rtl;
    final side = tailOnLeft ? 'left' : 'right';
    final sender = outgoing ? 'outgoing' : 'incoming';
    final brightness = colors.dark ? 'dark' : 'light';

    return ConstrainedBox(
      constraints: hasTail
          ? const BoxConstraints(minWidth: 38, minHeight: 32)
          : const BoxConstraints(),

      child: DecoratedBox(
        decoration: BoxDecoration(
          color: hasTail
              ? null
              : (outgoing ? colors.outgoing : colors.incoming),
          borderRadius: hasTail ? null : BorderRadius.circular(16),

          image: hasTail
              ? DecorationImage(
                  image: AssetImage(
                    'assets/bubble_${sender}_${brightness}_$side.png',
                    scale: 3,
                  ),
                  centerSlice: tailOnLeft
                      ? const Rect.fromLTRB(22, 16, 32, 20)
                      : const Rect.fromLTRB(16, 16, 26, 20),
                  fit: BoxFit.fill,
                )
              : null,
        ),

        child: Padding(
          padding: EdgeInsets.fromLTRB(
            4 + (hasTail && tailOnLeft ? 6 : 0),
            4,
            4 + (hasTail && !tailOnLeft ? 6 : 0),
            5,
          ),

          child: child,
        ),
      ),
    );
  }
}
