import 'dart:io';

import 'package:natively/natively.dart';

import '../theme/chat_colors.dart';

/// Passive native symbols inside the call button's single interaction allocation.
class ChatCallIcon extends StatelessWidget {
  const ChatCallIcon({super.key});

  @override
  Widget build(BuildContext context) {
    final color = ChatColors.of(context).text;

    return SizedBox(
      width: 34,
      height: 26,

      child: Stack(
        children: [
          Positioned(
            top: 1,

            child: Icon.adaptive(
              material: Icons.call_outlined,
              sfSymbol: SFSymbols.phone,
              semanticLabel: '',
              color: color,
              size: 24,
            ),
          ),

          Positioned(
            bottom: 8,
            right: -1,

            child: Icon.adaptive(
              fontWeight: Platform.isIOS ? FontWeight.bold : FontWeight.normal,
              sfSymbol: SFSymbols.chevronDown,
              material: Icons.expand_more,
              semanticLabel: '',
              color: color,
              size: 10,
            ),
          ),
        ],
      ),
    );
  }
}
