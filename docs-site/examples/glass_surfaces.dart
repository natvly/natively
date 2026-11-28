import 'package:natively/natively.dart';

void main() => runApp(const NativeApp(home: _GlassDemo()));

class _GlassDemo extends StatefulWidget {
  const _GlassDemo();

  @override
  State<_GlassDemo> createState() => _GlassDemoState();
}

class _GlassDemoState extends State<_GlassDemo> {
  int _count = 0;
  bool _merge = true;
  bool _shifted = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,

      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: const [
                Color(0xfff8dc5b),
                Color(0xfff8dc5b),
                Color(0xff32469a),
                Color(0xff32469a),
              ],
              stops: _shifted ? const [0, .54, .54, 1] : const [0, .46, .46, 1],
            ),
          ),
        ),

        Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              GlassContainer(
                style: GlassStyle.clear,
                shape: const GlassShape.capsule(),
                tintColor: const Color(0x4471e0bb),
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),

                child: Text('Count: $_count'),
              ),

              const SizedBox(height: 24),

              GlassGroup(
                spacing: _merge ? 50 : 0,

                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 14,

                  children: [
                    GlassContainer(
                      shape: const GlassShape.capsule(),
                      isInteractive: true,
                      padding: const EdgeInsets.all(10),

                      child: TextButton(
                        onPressed: () => setState(() => _count++),

                        child: const Text('Count up'),
                      ),
                    ),

                    GlassContainer(
                      shape: const GlassShape.capsule(),
                      padding: const EdgeInsets.all(10),

                      child: TextButton(
                        onPressed: () => setState(() => _merge = !_merge),

                        child: const Text('Toggle merge'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              FilledButton(
                onPressed: () => setState(() => _shifted = !_shifted),

                child: const Text('Shift backdrop'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
