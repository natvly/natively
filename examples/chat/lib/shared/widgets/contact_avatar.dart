import 'package:natively/natively.dart';

import 'initials_avatar.dart';

/// A local sample photograph; the adjacent name supplies spoken identity.
class ContactAvatar extends StatelessWidget {
  const ContactAvatar({super.key, this.ringColor = const Color(0xFFBBC1C2)});

  final Color ringColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 40,

      child: DecoratedBox(
        decoration: BoxDecoration(
          border: .all(color: ringColor, width: 2),
          shape: .circle,
        ),

        child: Padding(
          padding: const .all(4),

          child: ClipOval(
            child: Image.asset(
              'assets/robin-sunflower.jpg',
              excludeFromSemantics: true,
              fit: .cover,

              frameBuilder: (context, child, frame, synchronous) {
                return frame == null
                    ? const InitialsAvatar(initials: 'RO')
                    : child;
              },
              
              errorBuilder: (context, error, stack) {
                return const InitialsAvatar(initials: 'RO');
              },
            ),
          ),
        ),
      ),
    );
  }
}
