import 'package:natively_framework/natively_framework.dart';
import 'package:natively_widgets/natively_widgets.dart';

/// The canonical Counter StatefulWidget.
class Counter extends StatefulWidget {
  const Counter({super.key});

  @override
  State<Counter> createState() => CounterState();
}

class CounterState extends State<Counter> {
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
              child: Button(
                title: 'Increment',
                onPressed: () => setState(() => count++),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
