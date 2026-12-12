import 'package:chat/features/chat/data/remote_user_repository.dart';
import 'package:chat/features/chat/domain/user.dart';
import 'package:chat/features/chat/domain/user_repository.dart';
import 'package:chat/shared/widgets/user_list_item.dart';
import 'package:natively/natively.dart';

class const Chats({super.key, final String? query}) extends StatefulWidget {
  @override
  State<Chats> createState() => _ChatsState();
}

class _ChatsState extends State<Chats> {
  List<User> users = [];

  bool isLoading = false;

  String? get _query => widget.query;

  @override
  void initState() {
    super.initState();

    loadUsers();
  }

  Future<void> loadUsers() async {
    isLoading = true;
    try {
      users = await userRepository.fetchUsers(count: 100);
      setState(() {});
    } on UserFetchException catch (error) {
      print(error.message);
    } finally {
      isLoading = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const SafeArea(
        child: Center(
          child: CircularProgressIndicator(
            color: Color(0xFF9E9E9E),
            strokeWidth: 1,
          ),
        ),
      );
    }

    final filteredUsers = users.where((user) {
      if (_query == null) return true;
      return user.fullName.toLowerCase().contains(_query!) ||
          user.phoneNumber.toLowerCase().contains(_query!);
    });

    if (filteredUsers.isEmpty) return const _UserNotFound();

    return Scrollbar(
      child: ListView.builder(
        itemCount: filteredUsers.length,

        itemBuilder: (context, index) {
          final user = filteredUsers.elementAt(index);

          return SafeArea(bottom: false, top: false, child: UserListItem(user));
        },
      ),
    );
  }
}

class _UserNotFound extends StatelessWidget {
  const _UserNotFound({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: .all(24),
        child: Column(
          mainAxisSize: .min,
          children: [
            Icon.adaptive(
              sfSymbol: SFSymbols.personCropCircleBadgeQuestionmark,
              material: Icons.person_search_outlined,
              color: Color(0xFF9E9E9E),
              size: 80,
            ),

            SizedBox(height: 20),

            Text(
              'No users found',
              style: TextStyle(fontWeight: .w600, fontSize: 30),
            ),

            SizedBox(height: 8),

            Text(
              'We couldn’t find anyone matching your search.\n'
              'Try a different name or phone number.',
              textAlign: .center,
              style: TextStyle(
                fontSize: 20,
                color: Color(0xFF9E9E9E),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
