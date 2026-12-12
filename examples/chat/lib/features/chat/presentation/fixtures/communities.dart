import 'package:natively/natively.dart';

class const Community({
  required final String title,
  final List<CommunityGroup> groups = const [],
});

class const CommunityGroup({
  required final String name,
  required final Widget leading,
  final bool pined = false,
});

const communities = [
  Community(
    title: 'Bee-dApp Official',
    groups: [
      CommunityGroup(
        name: 'Announcements',
        leading: Icon.adaptive(
          sfSymbol: SFSymbols.megaphoneFill,
          material: Icons.announcement,
          size: 15,
        ),
        pined: true,
      ),

      CommunityGroup(
        name: 'Bee dApp Technical Team',
        leading: Icon.adaptive(
          sfSymbol: SFSymbols.megaphoneFill,
          material: Icons.announcement,
          size: 15,
        ),
      ),

      CommunityGroup(
        name: 'Bee dApp Media Team',
        leading: Icon.adaptive(
          sfSymbol: SFSymbols.megaphoneFill,
          material: Icons.announcement,
          size: 15,
        ),
      ),
    ],
  ),

  Community(
    title: 'Saint Community',
    groups: [
      CommunityGroup(
        name: 'Announcements',
        leading: Icon.adaptive(
          sfSymbol: SFSymbols.megaphoneFill,
          material: Icons.announcement,
          size: 15,
        ),
        pined: true,
      ),

      CommunityGroup(
        name: 'Sainte Community (ANN)',
        leading: Icon.adaptive(
          sfSymbol: SFSymbols.megaphoneFill,
          material: Icons.announcement,
          size: 15,
        ),
      ),
    ],
  ),

  Community(
    title: 'Gadget Savers NG',
    groups: [
      CommunityGroup(
        name: 'Announcements',
        leading: Icon.adaptive(
          sfSymbol: SFSymbols.megaphoneFill,
          material: Icons.announcement,
          size: 15,
        ),
        pined: true,
      ),
    ],
  ),
];
