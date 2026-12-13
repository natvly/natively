import 'package:natively/natively.dart';

void main() {
  runApp(const _Counter());
}

/// Stable dimensions let both platforms check native frames independently of
/// the developer starter's current design.
class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const .only(left: 16, top: 55, right: 16),

        child: Column(
          mainAxisSize: .min,
          spacing: 10,

          children: [
            Text('Count: $count'),

            SizedBox(
              width: 200,
              height: 50,

              child: TextButton(
                onPressed: () => setState(() => count++),

                child: const Text('Increment'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
