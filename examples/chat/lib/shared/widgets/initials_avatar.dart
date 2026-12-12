import 'package:natively/natively.dart';

/// Decorative initials; the adjacent contact name supplies the spoken identity.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 32,

      child: ClipOval(
        child: DecoratedBox(
          decoration: const BoxDecoration(color: Color(0xFF28735D)),

          child: Center(
            child: Text(
              initials,
              semanticsLabel: '',
              style: const TextStyle(fontSize: 12, color: Colors.white),
            ),
          ),
        ),
      ),
    );
  }
}
