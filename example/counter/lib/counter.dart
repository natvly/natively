import 'package:natively_framework/natively_framework.dart';
import 'package:natively_widgets/natively_widgets.dart';
import 'package:natively_widgets/testing.dart';

/// The canonical Phase 4 Counter StatefulWidget.
class Counter extends StatefulWidget {
  const Counter({super.key});

  @override
  State<Counter> createState() => CounterState();
}

class CounterState extends State<Counter> {
  int count = 0;

  @override
  Widget build(BuildContext context) {
    return Phase4VerticalFixture(
      first: Text('Count: $count'),
      second: Button(
        title: 'Increment $count',
        onPressed: () => setState(() => count++),
      ),
    );
  }
}
