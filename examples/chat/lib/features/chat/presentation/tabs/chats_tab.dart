import 'dart:async';

import 'package:chat/features/chat/data/remote_user_repository.dart';
import 'package:chat/features/chat/domain/user.dart';
import 'package:chat/features/chat/domain/user_repository.dart';
import 'package:chat/features/chat/presentation/chat_search_screen.dart';
import 'package:chat/shared/widgets/user_list_item.dart';
import 'package:natively/natively.dart';

import '../chat_screen.dart';
import '../new_chat_sheet.dart';

class ChatsTab extends StatefulWidget {
  const ChatsTab({super.key});

  @override
  State<ChatsTab> createState() => _ChatsTabState();
}

class _ChatsTabState extends State<ChatsTab> {
  List<User> users = [];

  bool isLoading = false;

  @override
  void initState() {
    super.initState();

    loadUsers();
  }

  Future<void> loadUsers() async {
    isLoading = true;
    try {
      users = await userRepository.fetchUsers(count: 200);
      setState(() {});
    } on UserFetchException catch (error) {
      print(error.message);
    } finally {
      isLoading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // appBar: Platform.isIOS ? const ChatTabAppBar() : null,
      appBar: const ChatTabAppBar(),

      body: isLoading
          ? const SafeArea(
              child: Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF9E9E9E),
                  androidVariant: .wavy,
                ),
              ),
            )
          : Scrollbar(
              child: ListView.builder(
                padding: const .only(bottom: 20),
                itemCount: users.length,

                itemBuilder: (context, index) {
                  final user = users[index];

                  return UserListItem(user);
                },
              ),
            ),
    );
  }
}

class ChatTabAppBar extends StatefulWidget {
  const ChatTabAppBar({super.key});

  @override
  State<ChatTabAppBar> createState() => _ChatTabAppBarState();
}

class _ChatTabAppBarState extends State<ChatTabAppBar> {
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
    final dark = Theme.brightnessOf(context) == .dark;

    return AppBar(
      // title: const Text('Local chat lab'),
      android: const .new(endPadding: 12, startPadding: 12),
      leading: const _Menu(key: ValueKey('menu')),
      title: const Text('Chats'),
      titleSize: .large,

      search: AppBarSearch(
        resultsBuilder: (context, query) => ChatSearchScreen(query),
        hidesSearchBarWhenScrolling: true,
        controller: searchController,
        hintText: 'Search chats',
        entry: .field,
      ),

      actions: [
        IconButton.filledTonal(
          onPressed: () async {
            final signin = await Navigator.of(
              context,
              rootNavigator: true,
            ).pushPath<bool>(NewChatSheet.routeName);

            if (signin != true) return;

            unawaited(Navigator.pushPath(context, ChatScreen.routeName));
          },

          ios: IOSBarItemStyle.prominent(
            foregroundColor: dark ? Colors.black : Colors.white,
          ),

          icon: const Icon.adaptive(
            sfSymbol: SFSymbols.plus,
            material: Icons.add,
          ),
        ),
      ],
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.brightnessOf(context) == .dark;

    return MenuAnchor.toolbar(
      menuChildren: [
        MenuItemButton(
          onPressed: () {},
          leadingIcon: const Icon.adaptive(
            material: Icons.check_circle_outline,
            sfSymbol: SFSymbols.checkmarkCircle,
          ),
          child: const Text('Read all'),
        ),

        MenuItemButton(
          onPressed: () {},
          leadingIcon: const Icon.adaptive(
            sfSymbol: SFSymbols.checkmarkBubble,
            material: Icons.message_outlined,
          ),
          child: const Text('Select all'),
        ),
      ],

      builder: (context, onPressed) => IconButton.filledTonal(
        onPressed: onPressed,
        tooltip: 'Options',

        ios: IOSBarItemStyle.standalone(
          foregroundColor: dark ? Colors.white : Colors.black,
        ),

        icon: const Icon.adaptive(
          sfSymbol: SFSymbols.ellipsis,
          material: Icons.more_horiz,
        ),
      ),
    );
  }
}
