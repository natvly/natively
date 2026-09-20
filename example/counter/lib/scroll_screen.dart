import 'dart:math' as math;

import 'package:natively/natively.dart';

class ScrollScreen extends StatelessWidget {
  const ScrollScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Scrollbar(
            child: ListView.separated(
              itemCount: 1000,

              // itemExtent: 60,
              separatorBuilder: (context, index) => const SizedBox(height: 20),

              itemBuilder: (context, index) {
                return Container(
                  margin: const .symmetric(horizontal: 10, vertical: 2),
                  alignment: .center,
                  height: 60,

                  decoration: BoxDecoration(
                    color: Color(
                      0xFF000000 | math.Random(index).nextInt(0x01000000),
                    ),
                    borderRadius: .all(.circular(8)),
                  ),

                  child: Text('List Item #$index'),
                );
              },
            ),
          ),
        ),

        Container(
          alignment: .center,
          height: 50,
          child: Text(
            'Divider',
            style: TextStyle(fontSize: 20, fontWeight: .bold),
          ),
        ),

        Expanded(
          child: ListView.separated(
            itemCount: 1000,

            // itemExtent: 60,
            separatorBuilder: (context, index) => const SizedBox(height: 20),

            itemBuilder: (context, index) {
              return Container(
                margin: const .symmetric(horizontal: 10, vertical: 2),
                height: 60,

                decoration: BoxDecoration(
                  color: Color(
                    0xFF000000 | math.Random(index).nextInt(0x01000000),
                  ),
                  borderRadius: .all(.circular(8)),
                ),

                child: Center(child: Text('List Item #$index')),
              );
            },
          ),
        ),
      ],
    );
  }
}
