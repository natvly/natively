import 'dart:math' as math;

import 'package:natively/natively.dart';

class GridScreen extends StatelessWidget {
  const GridScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      child: GridView.builder(
        itemCount: 1000,

        padding: const EdgeInsets.symmetric(
          horizontal: 20,
        ).copyWith(top: MediaQuery.viewPaddingOf(context).top + 20),

        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisSpacing: 20,
          mainAxisSpacing: 20,
          crossAxisCount: 3,
        ),

        itemBuilder: (context, index) {
          return Container(
            alignment: .center,
            height: 60,

            decoration: BoxDecoration(
              color: Color(0xFF000000 | math.Random(index).nextInt(0x01000000)),
              borderRadius: const .all(.circular(8)),
            ),

            child: Text('Grid Item #$index'),
          );
        },
      ),
    );
  }
}
