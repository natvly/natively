import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: ConstraintsPage()));
}

class ConstraintsPage extends StatelessWidget {
  const ConstraintsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      appBar: AppBar(title: Text('Constraints')),

      body: Center(
        child: SizedBox(
          width: 80,
          height: 48,

          child: SizedBox(
            width: 100,

            child: DecoratedBox(
              decoration: BoxDecoration(color: Color(0xff2458b3)),
            ),
          ),
        ),
      ),
    );
  }
}
