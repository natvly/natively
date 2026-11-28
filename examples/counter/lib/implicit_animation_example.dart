import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: ImplicitAnimationExample()));
}

class ImplicitAnimationExample extends StatefulWidget {
  const ImplicitAnimationExample({super.key});

  @override
  State<ImplicitAnimationExample> createState() =>
      _ImplicitAnimationExampleState();
}

class _ImplicitAnimationExampleState extends State<ImplicitAnimationExample> {
  static const _acceptance = bool.fromEnvironment(
    'NATIVELY_IMPLICIT_ACCEPTANCE',
  );

  static const _duration = _acceptance
      ? Duration(seconds: 5)
      : Duration(milliseconds: 900);

  double _width = 64;
  int _hits = 0;
  int _ends = 0;

  @override
  Widget build(BuildContext context) {
    final expanded = _width > 64;

    return Scaffold(
      appBar: const AppBar(title: Text('Implicit animations')),

      body: SafeArea(
        top: false,

        child: Padding(
          padding: const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,

            children: [
              Row(
                children: [
                  AnimatedContainer(
                    width: _width,
                    height: 52,
                    color: expanded
                        ? const Color(0xff43895e)
                        : const Color(0xff486ba8),
                    duration: _duration,
                    onEnd: () => setState(() => _ends++),
                  ),

                  SizedBox(
                    width: 86,
                    height: 52,

                    child: TextButton(
                      onPressed: () => setState(() => _hits++),
                      child: const Text('Moving'),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 16),

              Row(
                children: [
                  TextButton(
                    onPressed: () => setState(() => _width = 240),
                    child: const Text('Grow'),
                  ),

                  TextButton(
                    onPressed: () => setState(() => _width = 128),
                    child: const Text('Retarget'),
                  ),

                  TextButton(
                    onPressed: () => setState(() => _width = 64),
                    child: const Text('Reset'),
                  ),
                ],
              ),

              Text('Hits $_hits'),

              Text('Ends $_ends'),

              if (_acceptance)
                Text(
                  MediaQuery.disableAnimationsOf(context)
                      ? 'System motion reduced'
                      : 'System motion full',
                ),

              const SizedBox(height: 12),

              _CompanionAnimationExample(
                expanded: expanded,
                duration: _duration,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompanionAnimationExample extends StatelessWidget {
  const _CompanionAnimationExample({
    required this.expanded,
    required this.duration,
  });

  final bool expanded;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 200,
      height: 100,

      child: Stack(
        children: [
          AnimatedPositioned(
            top: expanded ? 34 : 8,
            left: expanded ? 80 : 0,
            duration: duration,

            child: AnimatedPadding(
              padding: EdgeInsets.all(expanded ? 12 : 4),
              duration: duration,

              child: Container(
                height: 40,
                width: 96,
                color: const Color(0xffd0dfef),

                child: AnimatedAlign(
                  alignment: expanded
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  duration: duration,

                  child: const Text('Stack'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
