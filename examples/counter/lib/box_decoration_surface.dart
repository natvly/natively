import 'package:natively/natively.dart';

/// Representative Phase 9 visual acceptance surface exercising Container,
/// BoxDecoration, gradients, borders, shadows, and Transform.
class BoxDecorationAcceptanceSurface extends StatelessWidget {
  const BoxDecorationAcceptanceSurface({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Transform.rotate(
        angle: 0.1,
        child: Container(
          width: 250,
          height: 120,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: const Color(0xFFFFFFFF),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF0000FF), width: 2),
            gradient: const LinearGradient(
              colors: [Color(0xFFFF0000), Color(0xFF00FF00)],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 8,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: const Center(child: Text('Phase 9 BoxDecoration Surface')),
        ),
      ),
    );
  }
}
