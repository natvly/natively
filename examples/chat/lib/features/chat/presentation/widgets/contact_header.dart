import 'package:natively/natively.dart';

import '../../../../shared/widgets/contact_avatar.dart';
import '../theme/chat_colors.dart';

class ContactHeader extends StatelessWidget {
  const ContactHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);

    return Row(
      mainAxisSize: .min,

      children: [
        ContactAvatar(ringColor: colors.avatarRing),

        const SizedBox(width: 8),

        Flexible(
          child: Column(
            crossAxisAlignment: .start,
            mainAxisSize: .min,

            children: [
              Text(
                'Robin Oak',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: .w600,
                  color: colors.text,
                ),
              ),

              Text(
                'Online',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, color: colors.muted),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
