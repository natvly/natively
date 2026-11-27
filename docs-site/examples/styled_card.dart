import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: StyledCardPage()));
}

class StyledCardPage extends StatefulWidget {
  const StyledCardPage({super.key});

  @override
  State<StyledCardPage> createState() => _StyledCardPageState();
}

class _StyledCardPageState extends State<StyledCardPage> {
  bool _saved = false;

  @override
  Widget build(BuildContext context) {
    const buttonStyle = ButtonStyle(
      foregroundColor: WidgetStateProperty.fromMap({
        WidgetState.disabled: Color(0xffd3dbee),
        WidgetState.any: Color(0xffffffff),
      }),
    );

    return Scaffold(
      appBar: const AppBar(title: Text('Trail card')),

      body: Center(
        child: Transform.rotate(
          angle: 0.04,

          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xff20335d), Color(0xff39416f)],
              ),
              border: Border.all(color: const Color(0xff7885a7)),
              borderRadius: const BorderRadius.all(Radius.circular(14)),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x44000000),
                  blurRadius: 8,
                  offset: Offset(0, 4),
                ),
              ],
            ),

            child: Padding(
              padding: const EdgeInsets.all(20),

              child: TextButtonTheme(
                data: const TextButtonThemeData(style: buttonStyle),

                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 8,

                  children: [
                    const Text(
                      'Ridge trail',
                      style: TextStyle(color: Color(0xffffffff)),
                    ),

                    TextButton(
                      onPressed: _saved
                          ? null
                          : () => setState(() => _saved = true),

                      child: Text(_saved ? 'Saved' : 'Save trail'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
