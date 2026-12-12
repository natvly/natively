import 'package:chat/features/chat/presentation/fixtures/communities.dart';
import 'package:natively/natively.dart';

class CommunityGroupTile(final CommunityGroup group) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const .symmetric(vertical: 10),

      child: Row(
        spacing: 10,
        children: [
          Container(
            padding: const .all(10),

            decoration: const BoxDecoration(
              color: Color(0x3341F523),
              shape: .circle,
            ),

            child: group.leading,
            alignment: .center,
          ),

          Expanded(
            child: Column(
              crossAxisAlignment: .start,
              spacing: 2,
              children: [
                Text(group.name),

                const Text(
                  'Subtitle',
                  style: TextStyle(fontWeight: .w300, fontSize: 12),
                ),
              ],
            ),
          ),

          if (group.pined)
            Transform.rotate(
              angle: 20,
              child: const Icon.adaptive(
                sfSymbol: SFSymbols.pinFill,
                material: Icons.pin,
                size: 14,
              ),
            ),
        ],
      ),
    );
  }
}
