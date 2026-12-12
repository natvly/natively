import 'package:chat/features/chat/data/users.dart';
import 'package:chat/shared/widgets/user_list_item.dart';
import 'package:natively/natively.dart';

class ChatSearchScreen extends StatelessWidget {
  const ChatSearchScreen(this.query, {super.key});

  final String query;

  @override
  Widget build(BuildContext context) {
    final filteredUsers = users.where((user) {
      final q = query.toLowerCase();
      return user.fullName.toLowerCase().contains(q) ||
          user.phoneNumber.toLowerCase().contains(q);
    });

    if (filteredUsers.isEmpty) return const _UserNotFound();

    return Scaffold(
      body: Scrollbar(
        child: ListView.builder(
          keyboardDismissBehavior: .onDrag,
          itemCount: filteredUsers.length,

          itemBuilder: (context, index) {
            final user = filteredUsers.elementAt(index);

            return SafeArea(child: UserListItem(user));
          },
        ),
      ),
    );
  }
}

class _UserNotFound extends StatelessWidget {
  const _UserNotFound({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: .all(24),
          child: Column(
            mainAxisSize: .min,
            children: [
              Icon.adaptive(
                sfSymbol: SFSymbols.personCropCircleBadgeQuestionmark,
                material: Icons.person_search_outlined,
                color: Color(0xFF9E9E9E),
                size: 50,
              ),

              SizedBox(height: 20),

              Text(
                'No users found',
                style: TextStyle(fontWeight: .w600, fontSize: 20),
              ),

              SizedBox(height: 8),

              Text(
                'We couldn’t find anyone matching your search.\n'
                'Try a different name or phone number.',
                textAlign: .center,
                style: TextStyle(color: Color(0xFF9E9E9E)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
