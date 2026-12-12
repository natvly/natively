import 'dart:io' show Platform;

import 'package:natively/natively.dart';

class ProfileTab extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final secondary = dark ? const Color(0xFFA0A0A0) : const Color(0xFF696969);

    return Scaffold(
      backgroundColor: dark ? const Color(0xFF0A0A0A) : const Color(0xFFF4F4F4),

      appBar: AppBar(
        actions: [
          TextButton.icon(
            onPressed: () {},
            iconAlignment: .end,

            style: TextButton.styleFrom(
              textStyle: const TextStyle(fontSize: 15, fontWeight: .w600),
              iconSize: 14,
            ),

            icon: const Icon.adaptive(
              material: Icons.keyboard_arrow_down,
              sfSymbol: SFSymbols.chevronDown,
            ),

            label: const Text('Account'),
          ),

          IconButton.filledTonal(
            onPressed: () {},

            icon: const Icon.adaptive(
              sfSymbol: SFSymbols.gearshape,
              material: Icons.settings,
            ),
          ),
        ],
      ),
      body: ListView(
        children: [
          const SizedBox(height: 20),

          SafeArea(
            top: false,
            bottom: false,

            child: Padding(
              padding: const .symmetric(horizontal: 20),

              child: Column(
                crossAxisAlignment: .start,

                children: [
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 46),

                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 17,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xFF252525) : Colors.white,
                        borderRadius: BorderRadius.circular(18),
                      ),

                      child: const Text(
                        'Nothing',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                  ),

                  Row(
                    spacing: 14,

                    children: [
                      ClipOval(
                        child: SizedBox.square(
                          dimension: 80,

                          child: Image.network(
                            'https://randomuser.me/api/portraits/men/27.jpg',
                            fit: .cover,
                          ),
                        ),
                      ),

                      const Expanded(
                        child: Column(
                          crossAxisAlignment: .start,
                          spacing: 3,

                          children: [
                            Text(
                              'Bin Emmanuel',
                              style: TextStyle(fontSize: 18, fontWeight: .w600),
                            ),

                            Text(
                              '@ binemmanuel and 1 more',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 40),

          const _ProfileActions(),

          const SizedBox(height: 20),

          Section(
            children: [
              ListTile(
                leading: const Icon.adaptive(
                  sfSymbol: SFSymbols.diamond,
                  material: Icons.diamond_outlined,
                  size: 18,
                ),

                title: const Text(
                  'Subscriptions',
                  style: TextStyle(fontSize: 14),
                ),

                trailing: Icon.adaptive(
                  sfSymbol: SFSymbols.arrowUpRight,
                  material: Icons.north_east,
                  size: 12,
                  color: secondary,
                ),
              ),
            ],
          ),

          if (Platform.isAndroid) const SizedBox(height: 20),

          Section(
            children: [
              ListTile(
                leading: const Icon.adaptive(
                  sfSymbol: SFSymbols.location,
                  material: Icons.location_on_outlined,
                  size: 18,
                ),

                title: const Text(
                  'Live location',
                  style: TextStyle(fontSize: 14),
                ),

                trailing: Row(
                  mainAxisSize: .min,
                  spacing: 8,

                  children: [
                    Text(
                      'None',
                      style: TextStyle(fontSize: 12, color: secondary),
                    ),

                    Icon.adaptive(
                      sfSymbol: SFSymbols.chevronForward,
                      material: Icons.chevron_right,
                      size: 12,
                      color: secondary,
                    ),
                  ],
                ),
              ),

              ListTile(
                leading: const Icon.adaptive(
                  sfSymbol: SFSymbols.laptopcomputer,
                  material: Icons.laptop,
                  size: 18,
                ),

                title: const Text(
                  'Linked devices',
                  style: TextStyle(fontSize: 14),
                ),

                trailing: Row(
                  mainAxisSize: .min,
                  spacing: 8,

                  children: [
                    Text(
                      '1 device',
                      style: TextStyle(fontSize: 12, color: secondary),
                    ),

                    Icon.adaptive(
                      sfSymbol: SFSymbols.chevronForward,
                      material: Icons.chevron_right,
                      size: 12,
                      color: secondary,
                    ),
                  ],
                ),
              ),
            ],
          ),

          if (Platform.isAndroid) const SizedBox(height: 20),

          Section(
            children: [
              ListTile(
                leading: const Icon.adaptive(
                  sfSymbol: SFSymbols.star,
                  material: Icons.star_outline,
                  size: 18,
                ),

                title: const Text('Starred', style: TextStyle(fontSize: 14)),

                trailing: Icon.adaptive(
                  sfSymbol: SFSymbols.chevronForward,
                  material: Icons.chevron_right,
                  size: 12,
                  color: secondary,
                ),
              ),

              ListTile(
                leading: const Icon.adaptive(
                  sfSymbol: SFSymbols.calendar,
                  material: Icons.calendar_month,
                  size: 18,
                ),

                title: const Text('Events', style: TextStyle(fontSize: 14)),

                trailing: Icon.adaptive(
                  sfSymbol: SFSymbols.chevronForward,
                  material: Icons.chevron_right,
                  size: 12,
                  color: secondary,
                ),
              ),
            ],
          ),

          if (Platform.isAndroid) const SizedBox(height: 20),

          Section(
            children: [
              ListTile(
                leading: const Icon.adaptive(
                  sfSymbol: SFSymbols.personCropRectangleStack,
                  material: Icons.list,
                  size: 18,
                ),

                title: const Text('Lists', style: TextStyle(fontSize: 14)),

                trailing: Icon.adaptive(
                  sfSymbol: SFSymbols.chevronForward,
                  material: Icons.chevron_right,
                  size: 12,
                  color: secondary,
                ),
              ),

              ListTile(
                leading: const Icon.adaptive(
                  sfSymbol: SFSymbols.megaphone,
                  material: Icons.campaign_outlined,
                  size: 18,
                ),

                title: const Text('Broadcasts', style: TextStyle(fontSize: 14)),

                trailing: Icon.adaptive(
                  sfSymbol: SFSymbols.chevronForward,
                  material: Icons.chevron_right,
                  size: 12,
                  color: secondary,
                ),
              ),
            ],
          ),

          if (Platform.isAndroid) const SizedBox(height: 20),

          Section(
            children: [
              ListTile(
                leading: const Icon.adaptive(
                  sfSymbol: SFSymbols.newspaper,
                  material: Icons.newspaper,
                  size: 18,
                ),

                title: const Text(
                  'New on WhatsApp',
                  style: TextStyle(fontSize: 14),
                ),

                trailing: Icon.adaptive(
                  sfSymbol: SFSymbols.arrowUpRight,
                  material: Icons.north_east,
                  size: 12,
                  color: secondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

class _ProfileActions extends StatelessWidget {
  const _ProfileActions({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      bottom: false,

      child: Padding(
        padding: const .symmetric(horizontal: 20),

        child: Row(
          spacing: 8,

          children: [
            Expanded(
              child: FilledButton(
                onPressed: () {},
                child: const Text('Edit'),
              ),
            ),

            Expanded(
              child: FilledButton(
                onPressed: () {},
                child: const Text('Share'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
