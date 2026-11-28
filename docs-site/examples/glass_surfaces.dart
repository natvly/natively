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

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,

      children: [
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xfffce4ec), Color(0xff8ad8c5), Color(0xff89a9ff)],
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
            ],
          ),
        ),
      ],
    );
  }
}
