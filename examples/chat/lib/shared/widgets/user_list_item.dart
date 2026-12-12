import 'dart:math';

import 'package:chat/features/chat/domain/user.dart';
import 'package:chat/features/chat/presentation/chat_screen.dart';
import 'package:natively/natively.dart';

class UserListItem extends StatelessWidget {
  const UserListItem(this.user, {super.key});

  final User user;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => Navigator.pushPath(context, ChatScreen.routeName),
      leading: _Avatar(user.imageAvatar),
      title: Text(
        user.fullName,
        style: const TextStyle(fontSize: 17, fontWeight: .w500),
      ),

      subtitle: Text(
        user.phoneNumber,
        style: const TextStyle(color: Color(0xFF9E9E9E), fontSize: 13),
      ),

      trailing: Text(user.lastMessagedOn),
    );

    
    return Padding(
      padding: const .symmetric(horizontal: 20, vertical: 12),

      child: Row(
        spacing: 15,
        children: [
          _Avatar(user.imageAvatar),

          Column(
            crossAxisAlignment: .start,
            spacing: 4,
            children: [
              Text(
                user.fullName,
                style: const TextStyle(fontSize: 20, fontWeight: .w500),
              ),

              Text(
                user.phoneNumber,
                style: const TextStyle(
                  color: Color(0xFF9E9E9E),
                  fontSize: 15,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.uri, {super.key});

  final Uri uri;

  double get _size => 53;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _size,
      width: _size,

      decoration: BoxDecoration(
        shape: .circle,

        image: DecorationImage(
          image: NetworkImage(uri.toString()),
          fit: .cover,
        ),
      ),
    );
  }
}
