import 'package:natively/natively.dart';

/// Representative Phase 11 acceptance surface exercising SingleChildScrollView,
/// ScrollController, vertical scroll, and native interaction.
class ScrollAcceptanceSurface extends StatefulWidget {
  const ScrollAcceptanceSurface({super.key});

  @override
  State<ScrollAcceptanceSurface> createState() =>
      _ScrollAcceptanceSurfaceState();
}

class _ScrollAcceptanceSurfaceState extends State<ScrollAcceptanceSurface> {
  final ScrollController _controller = ScrollController();
  int _count = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,

      child: SingleChildScrollView(
        controller: _controller,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: Column(
          children: [
            const Text('Scroll Surface Header'),
            const SizedBox(height: 200),
            Text('Tapped: $_count'),
            const SizedBox(height: 20),
            SizedBox(
              width: 200,
              height: 50,
              child: Button(
                title: 'Increment',
                onPressed: () => setState(() => _count++),
              ),
            ),
            const SizedBox(height: 500),
            const Text('Midpoint Content'),
            const SizedBox(height: 500),
            SizedBox(
              width: 200,
              height: 50,
              child: Button(
                title: 'Jump to Top',
                onPressed: () => _controller.jumpTo(0),
              ),
            ),
            const SizedBox(height: 200),
            const Text('Scroll Surface Footer'),
          ],
        ),
      ),
    );
  }
}
