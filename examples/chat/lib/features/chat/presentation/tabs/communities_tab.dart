import 'package:chat/features/chat/presentation/fixtures/communities.dart';
import 'package:natively/natively.dart';

import '../widgets/community_tile.dart';

class CommunitiesTab extends StatelessWidget {
  const CommunitiesTab({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.brightnessOf(context) == .dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Communities'),
        titleSize: .large,

        actions: [
          IconButton.filledTonal(
            onPressed: () {},

            ios: IOSBarItemStyle.prominent(
              foregroundColor: dark ? Colors.black : Colors.white,
            ),

            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.plus,
              material: Icons.add,
            ),
          ),
        ],
      ),

      body: ListView.separated(
        itemCount: communities.length,
        padding: const .all(20),

        itemBuilder: (context, index) {
          final community = communities[index];

          return SafeArea(
            bottom: false,
            top: false,
            child: CommunityTile(community, onSeeAllPressed: () {}),
          );
        },
        separatorBuilder: (context, index) => const SizedBox(height: 20),
      ),
    );
  }
}
