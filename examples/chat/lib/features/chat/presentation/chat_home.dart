import 'package:natively/natively.dart';

import 'chat_controller.dart';
import 'tabs/tabs.dart';

class ChatHome extends StatefulWidget {
  const ChatHome({super.key, required this.createConversation});

  static const routeName = '/';

  final ChatController Function() createConversation;

  @override
  State<ChatHome> createState() => _ChatHomeState();
}

class _ChatHomeState extends State<ChatHome> {
  int tabIndex = 3;

  late final AppBarSearchController searchController;

  @override
  void initState() {
    super.initState();

    searchController = AppBarSearchController();
  }

  @override
  void dispose() {
    searchController.dispose();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // appBar: Platform.isAndroid && tabIndex == 3
      //   ? const ChatTabAppBar()
      //   : null,

      // appBar: const ChatTabAppBar(),
      body: IndexedStack(
        index: tabIndex,
        children: [
          const Center(
            child: Text(
              'Updates',
              style: TextStyle(fontSize: 20, fontWeight: .bold),
            ),
          ),

          const CallTab(),

          const CommunitiesTab(),

          const ChatsTab(),

          const ProfileTab(),
        ],
      ),

      bottomNavigationBar: NavigationBar(
        onDestinationSelected: (value) => setState(() => tabIndex = value),
        labelBehavior: .alwaysShow,
        selectedIndex: tabIndex,

        /*  ios: .new(
          minimizeBehavior: .onScrollDown,

          bottomAccessory: (context, placement) {
            print('Accessory Placement: $placement');

            return MiniPlayer(placement);
          },
        ), */
        destinations: [
          const NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.chat_bubble_outline,
              sfSymbol: SFSymbols.circleDashed,
            ),
            selectedIcon: Icon.adaptive(
              sfSymbol: SFSymbols.circleDashedInsetFill,
              material: Icons.chat_bubble,
            ),
            label: 'Updates',
            badge: '2',
          ),

          const NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.phone_outlined,
              sfSymbol: SFSymbols.phone,
            ),
            selectedIcon: Icon.adaptive(
              sfSymbol: SFSymbols.phoneFill,
              material: Icons.phone,
            ),
            label: 'Calls',
          ),

          const NavigationDestination(
            icon: Icon.adaptive(
              material: Icons.person_3_outlined,
              sfSymbol: SFSymbols.person3,
            ),
            selectedIcon: Icon.adaptive(
              sfSymbol: SFSymbols.person3Fill,
              material: Icons.person_3,
            ),
            label: 'Communities',
          ),

          const NavigationDestination(
            icon: Icon.adaptive(
              sfSymbol: SFSymbols.bubbleLeftAndBubbleRight,
              material: Icons.chat_bubble_outline,
            ),
            selectedIcon: Icon.adaptive(
              sfSymbol: SFSymbols.bubbleLeftAndBubbleRightFill,
              material: Icons.chat_bubble,
            ),
            label: 'Chats',
          ),

          NavigationDestination(
            icon: Stack(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    shape: .circle,
                    image: DecorationImage(
                      image: NetworkImage(
                        'https://randomuser.me/api/portraits/men/27.jpg',
                      ),
                      fit: .cover,
                    ),
                  ),
                ),

                Positioned(
                  child: Container(
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFF00AF5A),
                      shape: .circle,
                    ),
                  ),
                ),
              ],
            ),

            label: 'You',
          ),
        ],
      ),
    );
  }
}
