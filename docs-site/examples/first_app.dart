import 'package:natively/natively.dart';

void main() {
  runApp(const NativeApp(home: CounterPage()));
}

class CounterPage extends StatefulWidget {
  const CounterPage({super.key});

  @override
  State<CounterPage> createState() => _CounterPageState();
}

class _CounterPageState extends State<CounterPage> {
  int _count = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppBar(title: Text('My first app')),

      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              Text('Count: $_count'),

              const SizedBox(height: 16),

              TextButton(
                onPressed: () => setState(() => _count += 1),

                child: const Text('Add one'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
