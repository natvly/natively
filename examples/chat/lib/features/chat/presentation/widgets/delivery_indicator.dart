import 'dart:io';

import 'package:natively/natively.dart';

import '../../domain/chat_message.dart';
import '../theme/chat_colors.dart';

/// Android retains done_all; iOS uses that licensed glyph as a managed image.
class DeliveryIndicator extends StatelessWidget {
  const DeliveryIndicator({super.key, required this.delivery});

  final Delivery delivery;

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);
    final color = delivery == .read ? colors.read : colors.muted;

    if (!Platform.isIOS) {
      return Icon(
        delivery == .sent ? Icons.done : Icons.done_all,
        size: 14,
        color: color,
      );
    }

    if (delivery == .sent) {
      return Icon.adaptive(
        material: Icons.done,
        sfSymbol: SFSymbols.checkmark,
        size: 10,
        color: color,
      );
    }

    final variant =
        '${delivery == .read ? 'read-' : ''}'
        '${colors.dark ? 'dark' : 'light'}';

    return Image.asset(
      'assets/icons/done-all-$variant.png',
      scale: 3,
      width: 14,
      height: 14,
      fit: .contain,
      excludeFromSemantics: true,
    );
  }
}
