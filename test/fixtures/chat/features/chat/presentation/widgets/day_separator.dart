import 'package:natively/natively.dart';

import '../theme/chat_colors.dart';

class DaySeparator extends StatelessWidget {
  const DaySeparator({super.key, required this.day});

  final String day;

  @override
  Widget build(BuildContext context) {
    final colors = ChatColors.of(context);

    return Padding(
      padding: const .symmetric(vertical: 10),

      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: .circular(10),
            color: colors.incoming,
          ),

          child: Padding(
            padding: const .symmetric(horizontal: 32, vertical: 3),

            child: Text(
              day,
              style: TextStyle(
                fontSize: 12,
                fontWeight: .w600,
                color: colors.text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
