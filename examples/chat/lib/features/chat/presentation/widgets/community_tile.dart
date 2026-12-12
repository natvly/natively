import 'dart:ui' show VoidCallback;

import 'package:chat/features/chat/presentation/fixtures/communities.dart' show Community;
import 'package:natively/natively.dart';

import 'community_group_tile.dart';

class CommunityTile(
  final Community community, {

  final VoidCallback? onSeeAllPressed,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: .start,
      spacing: 10,
      children: [
        Row(
          mainAxisAlignment: .spaceBetween,

          children: [
            Text(
              community.title,
              style: const TextStyle(fontWeight: .w600, fontSize: 18),
            ),

            _CommunitySeeAllButton(onPresses: onSeeAllPressed),
          ],
        ),

        /// TODO: this framework needs to be fixed to support nested scrollable widgets
        Column(
          crossAxisAlignment: .start,
          children: community.groups.map(CommunityGroupTile.new).toList(),
        ),
      ],
    );
  }
}

class _CommunitySeeAllButton extends StatelessWidget {
  const _CommunitySeeAllButton({super.key, this.onPresses});

  final VoidCallback? onPresses;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.brightnessOf(context) == .dark;

    final buttonColor = isDark
        ? const Color(0xFF1F1F1F)
        : const Color(0xFFF7F5F5);

    final textColor = isDark
        ? const Color(0xFFFFFFFF)
        : const Color(0xFF000000);

    return TextButton(
      onPressed: onPresses,

      ios: IOSButtonStyle(
        backgroundColor: buttonColor,
        foregroundColor: textColor,
        appearance: .filled,
      ),

      child: const Text('See all'),
    );
  }
}
